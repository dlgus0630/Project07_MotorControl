------------------------------------------------------------
-- 기능 연결: 재생 제어 → 기존 FFT/NPU 코어 → 기존 모터 안전/PWM
-- upstream 폴더의 연산 회로는 수정하지 않는다.
-- 물리 센서/인코더 대신 저장 입력을 사용하며 PWM 명령은 50%로 고정한다.
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;
USE work.demo_types.ALL;

ENTITY demo_system IS
   GENERIC (
      GAP_CYCLES       : positive := 200000000;
      HEARTBEAT_CYCLES : positive := 10000000
   );
   PORT (
      clk            : IN  std_logic;
      rst            : IN  std_logic;
      arm_switch     : IN  std_logic;
      select_fault   : IN  std_logic;
      single_request : IN  std_logic;
      auto_request   : IN  std_logic;
      monitor        : OUT demo_monitor
   );
END ENTITY;

ARCHITECTURE structural OF demo_system IS
   SIGNAL motor_switches : std_logic_vector(3 DOWNTO 0);
   SIGNAL bram_enable : std_logic;
   SIGNAL bram_write_enable : std_logic_vector(3 DOWNTO 0);
   SIGNAL bram_address : std_logic_vector(9 DOWNTO 0);
   SIGNAL bram_write_data, bram_read_data : std_logic_vector(31 DOWNTO 0);
   SIGNAL sample_read_enable : std_logic;
   SIGNAL heartbeat_count : natural RANGE 0 TO HEARTBEAT_CYCLES - 1;
BEGIN
   motor_switches <= "010" & arm_switch;
   sample_read_enable <= bram_enable WHEN bram_write_enable = "0000" ELSE '0';

   U_SEQUENCE : ENTITY work.demo_sequence(rtl)
      GENERIC MAP (GAP_CYCLES => GAP_CYCLES)
      PORT MAP (
         clk => clk, rst => rst, armed => monitor.armed,
         single_request => single_request, auto_request => auto_request,
         select_fault => select_fault, core_busy => monitor.inference_busy,
         core_done => monitor.inference_done, core_start => monitor.inference_start,
         frame_fault => monitor.frame_fault, sequence_active => monitor.sequence_active,
         sequence_done => monitor.sequence_done, sequence_step => monitor.sequence_step,
         state_code => monitor.sequence_state
      );

   U_RECORDED_INPUT : ENTITY work.replay_memory(rtl)
      PORT MAP (
         clk => clk, rst => rst, frame_fault => monitor.frame_fault,
         read_enable => sample_read_enable, address => bram_address(5 DOWNTO 0),
         read_data => bram_read_data
      );

   U_INFERENCE : ENTITY work.vibration_core(rtl)
      PORT MAP (
         clk => clk, rst => rst, start => monitor.inference_start,
         busy => monitor.inference_busy, done => monitor.inference_done,
         cycles => monitor.total_cycles, npu_cycles => monitor.npu_cycles,
         features => monitor.features, hidden => monitor.hidden,
         logits => monitor.logits, class_id => monitor.class_id,
         bram_en => bram_enable, bram_we => bram_write_enable,
         bram_addr => bram_address, bram_wdata => bram_write_data,
         bram_rdata => bram_read_data
      );

   -- 재생 환경의 heartbeat. 기존 supervisor의 500 ms 감시는 유지한다.
   heartbeat_proc : PROCESS (clk)
   BEGIN
      IF rising_edge(clk) THEN
         monitor.heartbeat <= '0';
         IF rst = '1' THEN
            heartbeat_count <= 0;
         ELSIF heartbeat_count = HEARTBEAT_CYCLES - 1 THEN
            heartbeat_count <= 0;
            monitor.heartbeat <= '1';
         ELSE
            heartbeat_count <= heartbeat_count + 1;
         END IF;
      END IF;
   END PROCESS heartbeat_proc;

   U_MOTOR : ENTITY work.fourier_motor_control(rtl)
      GENERIC MAP (CLK_HZ => 100000000)
      PORT MAP (
         clk => clk, reset_n => NOT rst, stop_button => '0', sw => motor_switches,
         motor_pwm => monitor.pwm, motor_in1 => OPEN, motor_in2 => OPEN,
         motor_armed => monitor.armed, class_valid => monitor.inference_done,
         class_id => monitor.class_id, ps_heartbeat => monitor.heartbeat,
         motor_fault => monitor.fault_latched, motor_warning => monitor.warning,
         motor_derated => monitor.derated, motor_watchdog_fault => monitor.watchdog_fault,
         motor_fault_cause => monitor.fault_cause, motor_fault_consec => monitor.consecutive,
         motor_abnormal_count => OPEN, encoder_a => '0', encoder_b => '0',
         quad_position_wr_en => '0', quad_position_wr_value => (OTHERS => '0'),
         quad_direction => OPEN, quad_position => OPEN, quad_illegal_fault => OPEN,
         quad_illegal_count => OPEN, quad_timeout_fault => OPEN, quad_overflow_fault => OPEN,
         motor_speed_reference => OPEN, motor_measured_speed => OPEN,
         motor_requested_duty => monitor.requested_duty, motor_pid_integral => OPEN,
         motor_watchdog_count => OPEN, kp_gain => std_logic_vector(to_signed(58982, 18)),
         ki_gain => std_logic_vector(to_signed(3932, 18)), anti_windup_enable => '1',
         open_loop_enable => '1', open_loop_duty => std_logic_vector(to_unsigned(2048, 13))
      );
END ARCHITECTURE;

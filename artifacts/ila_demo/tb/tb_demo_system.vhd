------------------------------------------------------------
-- 실측 재생 시연 통합 TB (100 MHz / 실제 PWM 20 kHz)
-- TC1 기본 50% / TC2 정상 프레임의 정수 결과 / TC3 첫 이상 경고
-- TC4 두 번째 이상 25% / TC5 세 번째 이상 래치 LOW
-- TC6 정상 판정 후에도 latch 유지 / TC7 OFF→ON 재arm
-- TC8 연산 도중 reset 및 SW0 ON 상태의 자동 재arm 방지
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;
USE std.env.ALL;
USE work.vibration_types.ALL;
USE work.demo_types.ALL;

ENTITY tb_demo_system IS END ENTITY;
ARCHITECTURE sim OF tb_demo_system IS
   CONSTANT CLK_PERIOD : time := 10 ns;
   CONSTANT EXPECTED_FEATURES : signed32_array(0 TO 1) := load32("expected_features.mem", 2);
   CONSTANT EXPECTED_HIDDEN : signed32_array(0 TO 1) := load32("expected_hidden.mem", 2);
   CONSTANT EXPECTED_LOGITS : signed32_array(0 TO 1) := load32("expected_logits.mem", 2);
   SIGNAL clk : std_logic := '0';
   SIGNAL rst : std_logic := '1';
   SIGNAL arm_switch, select_fault, single_request, auto_request : std_logic := '0';
   SIGNAL status : demo_monitor;
   SIGNAL completed_frames : natural := 0;
BEGIN
   clk <= NOT clk AFTER CLK_PERIOD / 2;
   U_DUT : ENTITY work.demo_system(structural)
      GENERIC MAP (GAP_CYCLES => 20000, HEARTBEAT_CYCLES => 10000)
      PORT MAP (
         clk => clk, rst => rst, arm_switch => arm_switch, select_fault => select_fault,
         single_request => single_request, auto_request => auto_request, monitor => status
      );

   -- 모든 완료 프레임을 독립 Python 정수 기준값과 비교한다.
   result_check_proc : PROCESS (clk)
      VARIABLE frame_index : natural RANGE 0 TO 1;
   BEGIN
      IF rising_edge(clk) THEN
         IF rst = '0' AND status.inference_done = '1' THEN
            frame_index := 0;
            IF status.frame_fault = '1' THEN
               frame_index := 1;
            END IF;
            ASSERT status.features = std_logic_vector(EXPECTED_FEATURES(frame_index))
               REPORT "FFT feature mismatch" SEVERITY FAILURE;
            ASSERT status.hidden = std_logic_vector(EXPECTED_HIDDEN(frame_index))
               REPORT "NPU hidden mismatch" SEVERITY FAILURE;
            ASSERT status.logits = std_logic_vector(EXPECTED_LOGITS(frame_index)(15 DOWNTO 0))
               REPORT "NPU logits mismatch" SEVERITY FAILURE;
            ASSERT status.class_id = status.frame_fault REPORT "Class mismatch" SEVERITY FAILURE;
            ASSERT unsigned(status.npu_cycles) = 18 REPORT "NPU must take 18 cycles" SEVERITY FAILURE;
            ASSERT unsigned(status.total_cycles) = 833 REPORT "Core must take 833 cycles" SEVERITY FAILURE;
            completed_frames <= completed_frames + 1;
            REPORT "RESULT frame=" & integer'IMAGE(frame_index) &
               " features=" & to_hstring(status.features) &
               " hidden=" & to_hstring(status.hidden) &
               " logits=" & to_hstring(status.logits) &
               " npu_cycles=" & integer'IMAGE(to_integer(unsigned(status.npu_cycles)));
         END IF;
      END IF;
   END PROCESS result_check_proc;

   stim_proc : PROCESS
      PROCEDURE check_pwm(CONSTANT high_clocks : natural) IS
         VARIABLE observed_high : natural := 0;
      BEGIN
         WAIT UNTIL rising_edge(status.pwm) FOR 100 us;
         ASSERT status.pwm = '1' REPORT "PWM rise timeout" SEVERITY FAILURE;
         FOR sample IN 1 TO 5000 LOOP
            WAIT UNTIL falling_edge(clk);
            IF status.pwm = '1' THEN
               observed_high := observed_high + 1;
            END IF;
         END LOOP;
         ASSERT observed_high = high_clocks REPORT "PWM width mismatch" SEVERITY FAILURE;
      END PROCEDURE;
   BEGIN
      WAIT FOR 1 us;
      WAIT UNTIL falling_edge(clk);
      rst <= '0';
      WAIT FOR 2 us;
      ASSERT status.armed = '0' AND status.pwm = '0' REPORT "TC1 initial state" SEVERITY FAILURE;
      arm_switch <= '1';
      WAIT UNTIL status.armed = '1' FOR 10 us;
      ASSERT status.armed = '1' REPORT "TC1 arm timeout" SEVERITY FAILURE;
      check_pwm(2500);

      -- TC2~TC5: 정상 한 번, 같은 실측 이상 프레임 세 번을 실제 계산한다.
      WAIT UNTIL falling_edge(clk);
      auto_request <= '1';
      WAIT UNTIL falling_edge(clk);
      auto_request <= '0';
      WAIT UNTIL status.inference_done = '1' FOR 20 us;
      ASSERT status.inference_done = '1' AND status.class_id = '0' REPORT "TC2 normal result" SEVERITY FAILURE;
      check_pwm(2500);

      WAIT UNTIL status.warning = '1' FOR 500 us;
      ASSERT status.warning = '1' AND status.derated = '0' AND unsigned(status.consecutive) = 1
         REPORT "TC3 first abnormal warning" SEVERITY FAILURE;
      check_pwm(2500);

      WAIT UNTIL status.derated = '1' FOR 500 us;
      ASSERT status.derated = '1' AND unsigned(status.consecutive) = 2
         REPORT "TC4 second abnormal derate" SEVERITY FAILURE;
      WAIT FOR 60 us;
      ASSERT unsigned(status.requested_duty) = 1024 REPORT "TC4 duty clamp" SEVERITY FAILURE;
      check_pwm(1250);

      WAIT UNTIL status.fault_latched = '1' FOR 500 us;
      WAIT UNTIL falling_edge(clk);
      ASSERT status.fault_latched = '1' AND status.fault_cause = "01" AND status.armed = '0'
         REPORT "TC5 classifier latch" SEVERITY FAILURE;
      FOR sample IN 1 TO 10000 LOOP
         WAIT UNTIL falling_edge(clk);
         ASSERT status.pwm = '0' REPORT "TC5 PWM must remain LOW" SEVERITY FAILURE;
      END LOOP;
      ASSERT completed_frames = 4 REPORT "TC5 auto sequence frame count" SEVERITY FAILURE;

      -- TC6: 정상 프레임을 다시 계산해도 정지 latch는 유지한다.
      select_fault <= '0';
      single_request <= '1';
      WAIT UNTIL falling_edge(clk);
      single_request <= '0';
      WAIT UNTIL status.inference_done = '1' FOR 20 us;
      WAIT FOR 1 us;
      ASSERT status.class_id = '0' AND status.fault_latched = '1' AND status.pwm = '0'
         REPORT "TC6 normal classification must not clear latch" SEVERITY FAILURE;

      -- TC7: OFF/ON으로 해제·재arm한다.
      arm_switch <= '0';
      WAIT FOR 2 us;
      ASSERT status.fault_latched = '0' AND status.armed = '0' REPORT "TC7 clear" SEVERITY FAILURE;
      arm_switch <= '1';
      WAIT FOR 2 us;
      ASSERT status.armed = '1' REPORT "TC7 rearm" SEVERITY FAILURE;
      check_pwm(2500);

      -- TC8: 계산 중 reset. ON으로 남은 스위치만으로 재시작하지 않는다.
      single_request <= '1';
      WAIT UNTIL falling_edge(clk);
      single_request <= '0';
      WAIT FOR 200 ns;
      ASSERT status.inference_busy = '1' REPORT "TC8 no active inference" SEVERITY FAILURE;
      rst <= '1';
      WAIT FOR 1 us;
      rst <= '0';
      WAIT FOR 20 us;
      ASSERT status.inference_busy = '0' AND status.armed = '0' AND status.pwm = '0'
         REPORT "TC8 reset/rearm contract" SEVERITY FAILURE;

      REPORT "TEST PASS tb_demo_system: measured integer results, 833/18 cycles, 20kHz 50/25/LOW, latch, rearm, reset";
      stop;
      WAIT;
   END PROCESS stim_proc;

   timeout_proc : PROCESS
   BEGIN
      WAIT FOR 3 ms;
      ASSERT false REPORT "Demo test timeout" SEVERITY FAILURE;
   END PROCESS;
END ARCHITECTURE;

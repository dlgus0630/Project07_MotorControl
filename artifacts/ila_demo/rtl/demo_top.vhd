------------------------------------------------------------
-- 보드 최상위: 100 MHz / BTNC reset / BTNU 1회 / BTNR 자동
-- SW0 OFF→ON arm, SW1 0=정상 입력, 1=이상 입력
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;
USE work.demo_types.ALL;

ENTITY demo_top IS
   GENERIC (
      ENABLE_ILA : boolean := true;
      INPUT_STABLE_CYCLES : positive := 500000
   );
   PORT (
      clk   : IN  std_logic;
      btnC  : IN  std_logic;
      btnU  : IN  std_logic;
      btnR  : IN  std_logic;
      sw    : IN  std_logic_vector(1 DOWNTO 0);
      led   : OUT std_logic_vector(15 DOWNTO 0);
      pwm_out : OUT std_logic
   );
END ENTITY;

ARCHITECTURE structural OF demo_top IS
   SIGNAL power_count : unsigned(9 DOWNTO 0) := (OTHERS => '0');
   SIGNAL power_ready : std_logic := '0';
   SIGNAL rst : std_logic;
   SIGNAL arm_level, fault_level : std_logic;
   SIGNAL single_pulse, auto_pulse : std_logic;
   SIGNAL status : demo_monitor;
BEGIN
   power_on_proc : PROCESS (clk)
   BEGIN
      IF rising_edge(clk) THEN
         IF power_count = 1023 THEN
            power_ready <= '1';
         ELSE
            power_count <= power_count + 1;
         END IF;
      END IF;
   END PROCESS power_on_proc;

   U_RESET : ENTITY work.reset_sync(rtl)
      PORT MAP (clk => clk, async_reset => btnC OR NOT power_ready, sync_reset => rst);

   U_ARM_SWITCH : ENTITY work.debounced_input(rtl)
      -- reset 중에는 ON으로 취급해 가상의 OFF→ON 이벤트를 만들지 않는다.
      GENERIC MAP (STABLE_CYCLES => INPUT_STABLE_CYCLES, RESET_LEVEL => '1')
      PORT MAP (clk => clk, rst => rst, async_input => sw(0), level => arm_level, rise_pulse => OPEN);
   U_FRAME_SWITCH : ENTITY work.debounced_input(rtl)
      GENERIC MAP (STABLE_CYCLES => INPUT_STABLE_CYCLES)
      PORT MAP (clk => clk, rst => rst, async_input => sw(1), level => fault_level, rise_pulse => OPEN);
   U_SINGLE_BUTTON : ENTITY work.debounced_input(rtl)
      GENERIC MAP (STABLE_CYCLES => INPUT_STABLE_CYCLES)
      PORT MAP (clk => clk, rst => rst, async_input => btnU, level => OPEN, rise_pulse => single_pulse);
   U_AUTO_BUTTON : ENTITY work.debounced_input(rtl)
      GENERIC MAP (STABLE_CYCLES => INPUT_STABLE_CYCLES)
      PORT MAP (clk => clk, rst => rst, async_input => btnR, level => OPEN, rise_pulse => auto_pulse);

   U_SYSTEM : ENTITY work.demo_system(structural)
      PORT MAP (
         clk => clk, rst => rst, arm_switch => arm_level, select_fault => fault_level,
         single_request => single_pulse, auto_request => auto_pulse, monitor => status
      );

   U_DEBUG : ENTITY work.demo_debug(structural)
      GENERIC MAP (ENABLE_ILA => ENABLE_ILA)
      PORT MAP (clk => clk, monitor => status);

   -- 느린 상태는 LED로, 정확한 PWM 폭과 계산 시점은 ILA로 확인한다.
   led(0) <= status.armed;
   led(1) <= status.warning;
   led(2) <= status.derated;
   led(3) <= status.fault_latched;
   led(4) <= status.class_id;
   led(5) <= status.inference_busy;
   led(6) <= status.sequence_active;
   led(7) <= status.sequence_done;
   led(10 DOWNTO 8) <= status.sequence_step;
   led(11) <= status.frame_fault;
   led(12) <= status.watchdog_fault;
   led(13) <= fault_level;
   led(14) <= status.pwm;
   led(15) <= NOT rst;
   pwm_out <= status.pwm;
END ARCHITECTURE;

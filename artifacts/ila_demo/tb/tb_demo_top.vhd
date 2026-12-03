------------------------------------------------------------
-- 실제 핀 연결 TB: 전원 투입/리셋 시 SW0 ON이면 arm 금지
-- debounce를 통과한 물리 OFF→ON 뒤에만 arm됨을 확인한다.
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE std.env.ALL;
ENTITY tb_demo_top IS END ENTITY;
ARCHITECTURE sim OF tb_demo_top IS
   SIGNAL clk : std_logic := '0';
   SIGNAL reset_button : std_logic := '0';
   SIGNAL switches : std_logic_vector(1 DOWNTO 0) := "01";
   SIGNAL leds : std_logic_vector(15 DOWNTO 0);
   SIGNAL pwm : std_logic;
BEGIN
   clk <= NOT clk AFTER 5 ns;
   U_DUT : ENTITY work.demo_top(structural)
      GENERIC MAP (ENABLE_ILA => false, INPUT_STABLE_CYCLES => 4)
      PORT MAP (clk => clk, btnC => reset_button, btnU => '0', btnR => '0',
                sw => switches, led => leds, pwm_out => pwm);
   stim_proc : PROCESS
   BEGIN
      WAIT FOR 20 us;
      ASSERT leds(15) = '1' AND leds(0) = '0' AND pwm = '0'
         REPORT "Power-up with SW0 ON must not arm" SEVERITY FAILURE;
      switches(0) <= '0';
      WAIT FOR 1 us;
      switches(0) <= '1';
      WAIT FOR 1 us;
      ASSERT leds(0) = '1' REPORT "Physical OFF/ON must arm" SEVERITY FAILURE;
      reset_button <= '1';
      WAIT FOR 1 us;
      reset_button <= '0';
      WAIT FOR 2 us;
      ASSERT leds(0) = '0' AND pwm = '0'
         REPORT "Reset with SW0 ON must not rearm" SEVERITY FAILURE;
      switches(0) <= '0';
      WAIT FOR 1 us;
      switches(0) <= '1';
      WAIT FOR 1 us;
      ASSERT leds(0) = '1' REPORT "Physical rearm after reset failed" SEVERITY FAILURE;
      REPORT "TEST PASS tb_demo_top: real input reset path preserves explicit OFF/ON arm";
      stop;
      WAIT;
   END PROCESS;
END ARCHITECTURE;

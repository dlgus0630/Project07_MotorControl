------------------------------------------------------------
-- 버튼 입력 TB: 짧은 잡음 거부, 한 번 누름당 펄스 1개, 재누름
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE std.env.ALL;
ENTITY tb_debounced_input IS END ENTITY;
ARCHITECTURE sim OF tb_debounced_input IS
   SIGNAL clk : std_logic := '0';
   SIGNAL rst : std_logic := '1';
   SIGNAL raw_input, level, pulse : std_logic := '0';
   SIGNAL pulse_count : natural := 0;
BEGIN
   clk <= NOT clk AFTER 5 ns;
   U_DUT : ENTITY work.debounced_input(rtl)
      GENERIC MAP (STABLE_CYCLES => 4)
      PORT MAP (clk => clk, rst => rst, async_input => raw_input, level => level, rise_pulse => pulse);
   count_proc : PROCESS (clk)
   BEGIN
      IF rising_edge(clk) AND pulse = '1' THEN
         pulse_count <= pulse_count + 1;
      END IF;
   END PROCESS;
   stim_proc : PROCESS
   BEGIN
      WAIT FOR 30 ns;
      rst <= '0';
      raw_input <= '1';
      WAIT FOR 10 ns;
      raw_input <= '0';
      WAIT FOR 100 ns;
      ASSERT level = '0' AND pulse_count = 0 REPORT "Noise accepted" SEVERITY FAILURE;
      raw_input <= '1';
      WAIT FOR 300 ns;
      ASSERT level = '1' AND pulse_count = 1 REPORT "Held button repeated" SEVERITY FAILURE;
      raw_input <= '0';
      WAIT FOR 100 ns;
      ASSERT level = '0' REPORT "Release not detected" SEVERITY FAILURE;
      raw_input <= '1';
      WAIT FOR 100 ns;
      ASSERT level = '1' AND pulse_count = 2 REPORT "Second press failed" SEVERITY FAILURE;
      REPORT "TEST PASS tb_debounced_input: reject bounce, one pulse, release and repress";
      stop;
      WAIT;
   END PROCESS;
END ARCHITECTURE;

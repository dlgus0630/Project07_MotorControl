------------------------------------------------------------
-- 외부 버튼/스위치: 2단 동기화 → 안정 시간 확인 → 상승 펄스
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;

ENTITY debounced_input IS
   GENERIC (
      STABLE_CYCLES : positive := 500000;
      RESET_LEVEL  : std_logic := '0'
   );
   PORT (
      clk         : IN  std_logic;
      rst         : IN  std_logic;
      async_input : IN  std_logic;
      level       : OUT std_logic;
      rise_pulse  : OUT std_logic
   );
END ENTITY;

ARCHITECTURE rtl OF debounced_input IS
   SIGNAL input_meta, input_sync : std_logic;
   SIGNAL stable_count : natural RANGE 0 TO STABLE_CYCLES - 1;
   ATTRIBUTE ASYNC_REG : string;
   ATTRIBUTE ASYNC_REG OF input_meta, input_sync : SIGNAL IS "TRUE";
BEGIN
   input_sync_proc : PROCESS (clk)
   BEGIN
      IF rising_edge(clk) THEN
         IF rst = '1' THEN
            input_meta <= RESET_LEVEL;
            input_sync <= RESET_LEVEL;
         ELSE
            input_meta <= async_input;
            input_sync <= input_meta;
         END IF;
      END IF;
   END PROCESS input_sync_proc;

   debounce_proc : PROCESS (clk)
   BEGIN
      IF rising_edge(clk) THEN
         rise_pulse <= '0';
         IF rst = '1' THEN
            stable_count <= 0;
            level <= RESET_LEVEL;
         ELSIF input_sync = level THEN
            stable_count <= 0;
         ELSIF stable_count = STABLE_CYCLES - 1 THEN
            stable_count <= 0;
            level <= input_sync;
            rise_pulse <= input_sync;
         ELSE
            stable_count <= stable_count + 1;
         END IF;
      END IF;
   END PROCESS debounce_proc;
END ARCHITECTURE;

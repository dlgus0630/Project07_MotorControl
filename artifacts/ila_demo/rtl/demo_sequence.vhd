------------------------------------------------------------
-- 재생 순서 제어
-- 수동: 버튼 한 번에 선택한 실측 프레임 1회 계산
-- 자동: 정상 → 이상 → 이상 → 이상, 각 결과 사이 2초 대기
-- 정지 latch는 여기서 해제하지 않는다. SW0 OFF/ON 계약을 따른다.
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;

ENTITY demo_sequence IS
   GENERIC (GAP_CYCLES : positive := 200000000);
   PORT (
      clk             : IN  std_logic;
      rst             : IN  std_logic;
      armed           : IN  std_logic;
      single_request  : IN  std_logic;
      auto_request    : IN  std_logic;
      select_fault    : IN  std_logic;
      core_busy       : IN  std_logic;
      core_done       : IN  std_logic;
      core_start      : OUT std_logic;
      frame_fault     : OUT std_logic;
      sequence_active : OUT std_logic;
      sequence_done   : OUT std_logic;
      sequence_step   : OUT std_logic_vector(2 DOWNTO 0);
      state_code      : OUT std_logic_vector(3 DOWNTO 0)
   );
END ENTITY;

ARCHITECTURE rtl OF demo_sequence IS
   TYPE sequence_state IS (IDLE, ISSUE_FRAME, WAIT_RESULT, HOLD_RESULT);
   SIGNAL state : sequence_state;
   SIGNAL automatic : std_logic;
   SIGNAL frame_number : natural RANGE 0 TO 3;
   SIGNAL gap_count : natural RANGE 0 TO GAP_CYCLES - 1;
BEGIN
   core_start <= '1' WHEN state = ISSUE_FRAME ELSE '0';
   sequence_active <= automatic;
   sequence_step <= std_logic_vector(to_unsigned(frame_number, 3));
   state_code <= std_logic_vector(to_unsigned(sequence_state'POS(state), 4));

   sequence_control_proc : PROCESS (clk)
   BEGIN
      IF rising_edge(clk) THEN
         IF rst = '1' THEN
            state <= IDLE;
            automatic <= '0';
            frame_number <= 0;
            gap_count <= 0;
            frame_fault <= '0';
            sequence_done <= '0';
         ELSE
            CASE state IS
               WHEN IDLE =>
                  IF core_busy = '0' THEN
                     IF auto_request = '1' AND armed = '1' THEN
                        automatic <= '1';
                        frame_number <= 0;
                        frame_fault <= '0';
                        sequence_done <= '0';
                        state <= ISSUE_FRAME;
                     ELSIF single_request = '1' THEN
                        automatic <= '0';
                        frame_number <= 0;
                        frame_fault <= select_fault;
                        sequence_done <= '0';
                        state <= ISSUE_FRAME;
                     END IF;
                  END IF;

               WHEN ISSUE_FRAME =>
                  state <= WAIT_RESULT;

               WHEN WAIT_RESULT =>
                  IF core_done = '1' THEN
                     IF automatic = '1' AND frame_number < 3 AND armed = '1' THEN
                        gap_count <= 0;
                        state <= HOLD_RESULT;
                     ELSE
                        automatic <= '0';
                        sequence_done <= '1';
                        state <= IDLE;
                     END IF;
                  END IF;

               WHEN HOLD_RESULT =>
                  IF armed = '0' THEN
                     automatic <= '0';
                     state <= IDLE;
                  ELSIF gap_count = GAP_CYCLES - 1 THEN
                     frame_number <= frame_number + 1;
                     frame_fault <= '1';
                     state <= ISSUE_FRAME;
                  ELSE
                     gap_count <= gap_count + 1;
                  END IF;
            END CASE;
         END IF;
      END IF;
   END PROCESS sequence_control_proc;
END ARCHITECTURE;

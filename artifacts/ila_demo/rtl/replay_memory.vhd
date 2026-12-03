------------------------------------------------------------
-- 실측 입력 ROM : 정상 64점 + 이상 64점, 원본 정수값 그대로 저장
-- FFT가 요청한 샘플을 기존 BRAM과 같은 1클럭 지연으로 공급한다.
-- STORE의 결과 write는 외부 앱 대신 코어 출력 포트에서 관측한다.
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE ieee.numeric_std.ALL;
USE work.vibration_types.ALL;

ENTITY replay_memory IS
   PORT (
      clk         : IN  std_logic;
      rst         : IN  std_logic;
      frame_fault : IN  std_logic;
      read_enable : IN  std_logic;
      address     : IN  std_logic_vector(5 DOWNTO 0);
      read_data   : OUT std_logic_vector(31 DOWNTO 0)
   );
END ENTITY;

ARCHITECTURE rtl OF replay_memory IS
   CONSTANT RECORDED_SAMPLES : signed16_array(0 TO 127) := load16("demo_frames.mem", 128);
BEGIN
   sample_read_proc : PROCESS (clk)
      VARIABLE sample_index : natural RANGE 0 TO 127;
   BEGIN
      IF rising_edge(clk) THEN
         IF rst = '1' THEN
            read_data <= (OTHERS => '0');
         ELSIF read_enable = '1' THEN
            sample_index := to_integer(unsigned(address));
            IF frame_fault = '1' THEN
               sample_index := sample_index + 64;
            END IF;
            read_data <= std_logic_vector(resize(RECORDED_SAMPLES(sample_index), 32));
         END IF;
      END IF;
   END PROCESS sample_read_proc;
END ARCHITECTURE;

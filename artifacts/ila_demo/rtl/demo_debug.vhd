------------------------------------------------------------
-- ILA 연결 전용 구조: 기능 회로에 제어 신호를 되돌려 보내지 않는다.
-- PWM: 32비트 × 16384 samples / 추론: 149비트 × 2048 samples
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;
USE work.demo_types.ALL;

ENTITY demo_debug IS
   GENERIC (ENABLE_ILA : boolean := true);
   PORT (clk : IN std_logic; monitor : IN demo_monitor);
END ENTITY;

ARCHITECTURE structural OF demo_debug IS
   COMPONENT ila_wave IS
      PORT (
         clk : IN std_logic;
         probe0, probe1, probe2, probe3, probe4 : IN std_logic_vector(0 DOWNTO 0);
         probe5 : IN std_logic_vector(1 DOWNTO 0);
         probe6 : IN std_logic_vector(7 DOWNTO 0);
         probe7 : IN std_logic_vector(12 DOWNTO 0);
         probe8, probe9, probe10, probe11 : IN std_logic_vector(0 DOWNTO 0)
      );
   END COMPONENT;
   COMPONENT ila_infer IS
      PORT (
         clk : IN std_logic;
         probe0, probe1, probe2, probe3 : IN std_logic_vector(0 DOWNTO 0);
         probe4, probe5 : IN std_logic_vector(31 DOWNTO 0);
         probe6 : IN std_logic_vector(15 DOWNTO 0);
         probe7 : IN std_logic_vector(0 DOWNTO 0);
         probe8, probe9 : IN std_logic_vector(31 DOWNTO 0)
      );
   END COMPONENT;
BEGIN
   GEN_ILA : IF ENABLE_ILA GENERATE
      U_ILA_WAVE : ila_wave
         PORT MAP (
            clk => clk, probe0(0) => monitor.inference_done, probe1(0) => monitor.class_id,
            probe2(0) => monitor.warning, probe3(0) => monitor.derated,
            probe4(0) => monitor.fault_latched, probe5 => monitor.fault_cause,
            probe6 => monitor.consecutive, probe7 => monitor.requested_duty,
            probe8(0) => monitor.armed, probe9(0) => monitor.pwm,
            probe10(0) => monitor.watchdog_fault, probe11(0) => monitor.heartbeat
         );
      U_ILA_INFER : ila_infer
         PORT MAP (
            clk => clk, probe0(0) => monitor.inference_start, probe1(0) => monitor.inference_busy,
            probe2(0) => monitor.inference_done, probe3(0) => monitor.frame_fault,
            probe4 => monitor.features, probe5 => monitor.hidden, probe6 => monitor.logits,
            probe7(0) => monitor.class_id, probe8 => monitor.npu_cycles,
            probe9 => monitor.total_cycles
         );
   END GENERATE;
END ARCHITECTURE;

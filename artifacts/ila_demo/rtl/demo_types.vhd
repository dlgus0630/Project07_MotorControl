------------------------------------------------------------
-- 시연 관측 신호 : 숫자 결과와 실제 운전 상태를 이름으로 묶는다.
------------------------------------------------------------
LIBRARY ieee;
USE ieee.std_logic_1164.ALL;

PACKAGE demo_types IS
   TYPE demo_monitor IS RECORD
      inference_start : std_logic;
      inference_busy  : std_logic;
      inference_done  : std_logic;
      frame_fault     : std_logic;
      features        : std_logic_vector(31 DOWNTO 0);
      hidden          : std_logic_vector(31 DOWNTO 0);
      logits          : std_logic_vector(15 DOWNTO 0);
      class_id        : std_logic;
      npu_cycles      : std_logic_vector(31 DOWNTO 0);
      total_cycles    : std_logic_vector(31 DOWNTO 0);
      warning         : std_logic;
      derated         : std_logic;
      fault_latched   : std_logic;
      fault_cause     : std_logic_vector(1 DOWNTO 0);
      consecutive     : std_logic_vector(7 DOWNTO 0);
      requested_duty  : std_logic_vector(12 DOWNTO 0);
      armed           : std_logic;
      pwm             : std_logic;
      watchdog_fault  : std_logic;
      heartbeat       : std_logic;
      sequence_active : std_logic;
      sequence_done   : std_logic;
      sequence_step   : std_logic_vector(2 DOWNTO 0);
      sequence_state  : std_logic_vector(3 DOWNTO 0);
   END RECORD;
END PACKAGE demo_types;

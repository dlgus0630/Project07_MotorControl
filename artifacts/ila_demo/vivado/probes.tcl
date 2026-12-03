# 번호 / 관측 이름 / 폭. HDL의 demo_debug와 같은 포트 계약이다.
namespace eval demo_probes {
   variable wave {
      {0 class_valid 1} {1 class_id 1} {2 warning 1} {3 derated 1}
      {4 fault_latched 1} {5 fault_cause 2} {6 consecutive 8}
      {7 requested_duty 13} {8 armed 1} {9 pwm 1}
      {10 watchdog_fault 1} {11 heartbeat 1}
   }
   variable infer {
      {0 inference_start 1} {1 inference_busy 1} {2 inference_done 1}
      {3 frame_fault 1} {4 features 32} {5 hidden 32} {6 logits 16}
      {7 class_id 1} {8 npu_cycles 32} {9 total_cycles 32}
   }
}

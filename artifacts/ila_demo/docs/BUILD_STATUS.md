# 빌드 상태

현재 실측 입력 재생 RTL의 XSim 통합 시험·버튼 입력·보드 최상위 입력 시험 세 개를 통과했다.
전체 833클럭·NPU 18클럭, 정수 중간값, PWM 20 kHz·50%·25%·LOW, 래치·재arm·reset을 확인했다.
TB에서는 자동 순서의 표시 대기만 2초에서 200 μs로 줄였다. 100 MHz 클럭과 PWM 주기,
FFT·NPU의 연산 및 처리 클럭은 보드 설정과 같다.

## 실제 구현 완료

Vivado 2024.2에서 XC7A35T-CPG236-1용 합성·배치배선·bitstream 생성을 완료했다.
다음 값은 두 ILA와 debug hub를 포함한 **전체 시연 회로의 routed 보고서**다.

| 항목 | 결과 |
|---|---:|
| 클럭 | 100 MHz / 10 ns |
| Setup WNS / TNS | +0.120 ns / 0.000 ns |
| Hold WHS / THS | +0.057 ns / 0.000 ns |
| LUT | 9,863 / 20,800 (47.42%) |
| FF | 7,347 / 41,600 (17.66%) |
| BRAM tile | 23.5 / 50 (47.00%) |
| DSP | 5 / 90 (5.56%) |
| 배선 | 13,127 routable nets 모두 완료, routing error 0 |
| DRC | Error 0; 보고서의 warning은 원본 그대로 보관 |
| Debug bus skew | 보고된 항목 모두 MET |

- [실행 bitstream](../artifacts/vibration_ila_demo.bit) / [같은 구현의 LTX](../artifacts/vibration_ila_demo.ltx)
- [빌드 manifest·해시](../artifacts/build_manifest.json)
- [자원](../artifacts/utilization.rpt) / [setup·hold](../artifacts/timing.rpt)
- [배선](../artifacts/route_status.rpt) / [DRC](../artifacts/drc.rpt) / [bus skew](../artifacts/bus_skew.rpt)
- [두 ILA의 실제 LTX 포트·UUID 검사](../evidence/implementation_audit.json)
- [현재 소스의 XSim 3개 통과](../evidence/simulation.json)

2026년 12월 5일, 위 bit/LTX를 Basys3에 올려 두 ILA에서 PWM 상태 전이와 FFT·NPU 계산 결과를 확인했습니다. [실제 시연 자료](../README.md#실제-ila-시연-영상) · [캡처와 빌드 지문](../captures/2026-12-05/hardware_demo_verification.json)

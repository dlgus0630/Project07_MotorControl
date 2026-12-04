# 검증 기록

| 자료 | 범위 |
|---|---|
| `simulation.json`, `tb_*_console.log` | 실제 XSim 2024.2 시험 3개 PASS와 소스 지문 |
| `generated_ila_interfaces.json` | 생성된 Native ILA VHDL 포트 폭: 12개/32비트, 10개/149비트 |
| `implementation_audit.json` | 실제 routed LTX의 두 ILA 포트·UUID·100 MHz hub, bus skew, 배선 검사 |
| `build_console.log` | 실제 Vivado 프로젝트 생성·합성·구현·bitstream 로그 |
| `compile.log` | VHDL 실제 컴파일 로그 |

원본 복사 지문은 [upstream_manifest](../data/upstream_manifest.json),
선택한 실측 프레임과 정수 기대값은 [selected_frames](../data/selected_frames.json)에 있습니다.
시뮬레이션에서는 제어 순서 대기 시간만 200 μs로 축약하고 클럭 100 MHz·PWM 20 kHz를 유지했습니다.
보드 최상위 시험은 power-up과 reset 시 물리 SW0이 ON인 경우 arm되지 않는 경로도 검사합니다.

보드 실행 파일과 실제 보고서는 [artifacts](../artifacts/)에 있습니다.
이 기록에는 실제 보드에서 읽은 ILA 캡처가 포함돼 있지 않으며, 실제 캡처는 [captures](../captures/)에 저장합니다.

실행 환경은 Digilent Basys 3 / XC7A35T-CPG236-1입니다.
Project07의 기존 Zybo 계측 원본은 수정하지 않았습니다.

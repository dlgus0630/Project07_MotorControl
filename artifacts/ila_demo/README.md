# Vibration NPU · ILA 시연 프로젝트

기존 실측 프레임을 VHDL FFT·INT8 NPU에서 계산하고, 분류 결과에 따라
PWM이 **50% → 경고 50% → 제한 25% → 래치 LOW**로 바뀌는 과정을 관측합니다.
이 폴더에서 시연 전용 bitstream과 ILA를 실행합니다. 모터 PI 폐루프의 배선·실측 결과는 [MotorControl README](../../README.md)에 있습니다.

## 실제 ILA 시연 영상

2026년 12월 5일, 저장된 MPU-6500 실측 프레임을 Basys3의 ROM에서 재생하고 두 ILA로 내부 신호를 캡처했습니다. 10초 영상은 정상 구간과 BTNR 자동 시연 구간의 Vivado 화면 녹화를 이어 붙였습니다. [10초 시연 영상 (.webm)](captures/2026-12-05/ila_demo_50_25_low.webm)

| 정상 50% | 연속 이상 2회, 25% 제한 | 연속 이상 3회, LOW 정지 |
|---|---|---|
| [![정상 50% PWM ILA 파형](captures/2026-12-05/vivado_normal_50pct.png)](captures/2026-12-05/vivado_normal_50pct.png) | [![25%로 제한된 PWM ILA 파형](captures/2026-12-05/vivado_derated_25pct.png)](captures/2026-12-05/vivado_derated_25pct.png) | [![정지 래치 뒤 PWM LOW가 유지되는 ILA 파형](captures/2026-12-05/vivado_latched_low.png)](captures/2026-12-05/vivado_latched_low.png) |

| 단계 | 실제 ILA 판정 | PWM HIGH | 원본 |
|---|---|---:|---|
| 정상 | `class_id=0`, `armed=1` | 2,500샘플 · 25 µs | [정상 .ila](captures/2026-12-05/normal_50pct.ila) |
| 첫 이상 | `warning=1`, 연속 이상 1회 | 2,500샘플 · 25 µs | [경고 .ila](captures/2026-12-05/warning_50pct.ila) |
| 두 번째 이상 | `derated=1`, 요청 듀티 1024 | 1,250샘플 · 12.5 µs | [제한 .ila](captures/2026-12-05/derated_25pct.ila) |
| 세 번째 이상 | `fault_latched=1`, `armed=0`, `fault_cause=1` | 캡처 16,384샘플 전체 LOW | [정지 .ila](captures/2026-12-05/latched_low.ila) |

PWM의 한 주기는 100 MHz 관측 클럭 기준 **5,000샘플(50 µs, 20 kHz)**입니다. 정상 프레임의 FFT·NPU 추론 캡처에서는 기준 특징·은닉값·logits가 일치했고, **NPU 처리 18클럭**, **전체 추론 코어 카운터 833클럭**을 확인했습니다. [추론 파형](captures/2026-12-05/inference/vivado_inference.png) · [추론 원본 .ila](captures/2026-12-05/inference/capture.ila) · [검증 수치와 파일 지문](captures/2026-12-05/hardware_demo_verification.json)

## 바로 시작

보드에 바로 올릴 수 있는 [bitstream](artifacts/vibration_ila_demo.bit)과 [같은 빌드의 ILA 프로브 파일](artifacts/vibration_ila_demo.ltx)을 제공합니다. 빌드 결과·자원·타이밍은
[빌드 상태](docs/BUILD_STATUS.md), 촬영 순서는 [실행·촬영 가이드](docs/RECORDING_GUIDE.md)를 따릅니다.

1. 보드를 USB 데이터 케이블로 PC에 연결하고 전원을 켭니다.
2. Vivado 2024.2의 Hardware Manager에서 **Open Target → Auto Connect**를 선택합니다.
3. Tcl Console에서 이 README가 있는 `Project07_MotorControl/artifacts/ila_demo` 폴더로 이동한 뒤 실행합니다.

```tcl
source vivado/hardware.tcl
demo_hw::program
```

4. SW0을 OFF에서 ON으로 바꿉니다. LED0이 켜지면 구동 허용 상태입니다.
5. 영상용 연속 관측을 시작하고 오른쪽 버튼 BTNR을 누릅니다.

```tcl
demo_hw::live
```

실제 ILA 데이터를 반복해서 읽어 PWM 화면을 갱신합니다. 정상·경고·제한 상태를 각각 약 2초간 보여주고
마지막에는 LOW 정지를 유지합니다. 관측을 끝낼 때 실행합니다.

```tcl
demo_hw::stop_live
```

재시연은 SW0 OFF → ON으로 래치를 해제·재arm한 뒤 BTNR을 다시 누릅니다.
`live`는 실제 보드 ILA 캡처를 갱신하는 명령이며, 각 원본 `.ila` 프레임을 `captures/`에 저장합니다.

## 조작

| 조작 | 동작 |
|---|---|
| SW0 OFF → ON | 해제·재arm, 기본 PWM 50% |
| SW1 OFF | 수동 실행에 정상 실측 프레임 선택 |
| SW1 ON | 수동 실행에 이상 실측 프레임 선택 |
| BTNU 위쪽 버튼 | 선택한 실측 프레임을 한 번 FFT·NPU 계산 |
| BTNR 오른쪽 버튼 | 정상 1회 → 이상 3회 자동 순서, 결과 사이 약 2초 |
| BTNC 가운데 버튼 | 전체 회로 reset |

BTNR 자동 순서는 SW1과 독립적입니다. 정지 래치는 자동으로 풀리지 않습니다.
BTNU 수동 실행은 정지 후에도 가능하며, 정상 입력을 다시 계산해도 정지 래치가 유지되는 모습을 확인할 수 있습니다.

| LED | 뜻 |
|---|---|
| 0 / 1 / 2 / 3 | armed / warning / derated / fault_latched |
| 4 / 5 | 마지막 class_id / 추론 busy |
| 6 / 7 | 자동 순서 진행 / 실행 완료 |
| 10..8 | 자동 프레임 번호 0..3 |
| 11 / 12 / 13 | 선택된 입력 종류 / watchdog fault / SW1 상태 |
| 14 / 15 | PWM 출력 / reset 해제 |

## 실제 계산 경로

```text
정상·이상 실측 ROM (각 64점)
              ↓ 1클럭 메모리 응답
기존 vibration_core: FFT64 → 4-band feature → INT8 NPU → 결과 저장 순서
              ↓ class_id + inference_done
기존 motor control: 연속 횟수 → 경고·제한·정지 래치 → PWM 20 kHz
              ↓
ILA_WAVE: PWM·안전 32비트, 16,384 samples
ILA_INFER: 입력 종류·계산 결과·처리 클럭 149비트, 2,048 samples
```

`frame_fault`는 입력 ROM 선택입니다. `class_id`는 실제 FFT·NPU 계산 결과입니다.
모터 제어 회로의 요청은 2048/4096=50%로 고정하고 기존 안전 제한을 그대로 적용합니다.
재생 제어기가 100 ms마다 heartbeat를 공급하며 기존 watchdog timeout 500 ms를 유지합니다.

## 입력과 예상 관측값

| 입력 | 원본 위치 | 특징 | 은닉층 | logits | class |
|---|---|---|---|---|---:|
| 정상 | `normal_50_03`, window 1 | 1,1,1,2 | 13,13,17,17 | 43,-47 | 0 |
| 이상 | `fault_ripple_03`, window 0 | 3,1,3,4 | 0,0,0,0 | -61,60 | 1 |

원본 검증 run에서 판정이 확인된 각 한 프레임을 시연 입력으로 선택했습니다.
표본의 raw_x 64개와 모델 계수를 변경하지 않았습니다. 원본 CSV/메타데이터는 `data/source/`,
선택 근거·전체 샘플은 [selected_frames.json](data/selected_frames.json),
기존 코드·계수의 출처와 해시는 [upstream_manifest.json](data/upstream_manifest.json)에 있습니다.

| 신호 | 정상 입력 | 이상 입력 | 읽는 방법 |
|---|---:|---:|---|
| features | `02010101` | `04030103` | 채널0이 하위 8비트 |
| hidden | `11110D0D` | `00000000` | 채널0이 하위 8비트 |
| logits | `D12B` | `3CC3` | 하위 8비트=logit0, 상위 8비트=logit1, 각각 signed |
| npu_cycles | 18 (`0x12`) | 18 (`0x12`) | unsigned 표시 권장 |
| total_cycles | 833 (`0x341`) | 833 (`0x341`) | unsigned 표시 권장 |

원본 실측 이상 조건은 32 Hz 토크 리플 주입 기록입니다.
시연에서는 해당 기록을 재생하며 센서·모터의 새로운 물리 응답은 입력으로 받지 않습니다.

## 코드 구조

| 위치 | 역할 |
|---|---|
| `rtl/demo_top.vhd` | 핀·reset·버튼·LED·기능 모듈 연결 |
| `rtl/debounced_input.vhd` | 입력 동기화와 버튼 bounce 제거 |
| `rtl/demo_sequence.vhd` | 수동/자동 재생 순서와 결과 표시 대기 |
| `rtl/replay_memory.vhd` | 실측 ROM의 1클럭 샘플 공급 |
| `rtl/demo_system.vhd` | 기존 추론·모터 모듈 연결과 heartbeat |
| `rtl/demo_debug.vhd` | 두 ILA의 관측 입력 연결 |
| `rtl/upstream/` | 원본 그대로 복사한 VHDL 15개 |
| `vivado/` | 프로젝트 생성·구현·ILA 트리거·실제 데이터 저장 |
| `tb/` | 정수 결과·PWM·래치·재arm·버튼 검사 |

## 다시 빌드

Python 3.9 이상과 NumPy, Vivado 2024.2를 사용합니다. `VIVADO_BIN`이 설정돼 있으면 그 설치 폴더를 사용하고,
기본 경로는 `/tools/Xilinx/Vivado/2024.2/bin`입니다. 별도 board preset 설치는 필요하지 않습니다.

```bash
python3 tools/demo_flow.py check
python3 tools/demo_flow.py sim
python3 tools/demo_flow.py build
```

현재 소스의 시뮬레이션 통과 지문이 있어야 build를 진행합니다.
setup/hold slack과 DRC 검사를 통과한 뒤 bit/LTX 쌍을 생성합니다.
Vivado 프로젝트는 `build/vivado/vibration_ila_demo.xpr`에 생성됩니다.

## 시험 환경과 캡처 출처

실행 대상은 **Digilent Basys 3, Artix-7 XC7A35T-CPG236-1**, 보드 클럭은 100 MHz입니다.
핀은 [Digilent 공식 XDC](https://github.com/Digilent/digilent-xdc/blob/master/Basys-3-Master.xdc)를 따릅니다.
PWM 논리 출력은 JA1에도 연결합니다. 내부 신호 시연에는 보드·USB 데이터 케이블·PC를 사용합니다.

촬영 화면 제목·설명은 [포트폴리오 캡션](docs/PORTFOLIO_CAPTIONS.md)의 기능 중심 문구를 사용할 수 있습니다.
캡처의 시험 보드·bit/LTX 지문·시각·원본 데이터는 함께 보존합니다.
기존 Project07의 Zybo 계측 사진·CSV와 이번 재생 시연 자료는 각각의 출처를 따릅니다.

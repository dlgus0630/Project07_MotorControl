<div align="center">

# ⚙️ Basys3 FPGA 제어기 : 엔코더 기반 DC 모터 속도 제어 시스템

### Encoder-Based DC Motor Speed Control on an Artix-7 FPGA

<br>

<img src="https://img.shields.io/badge/Board-Basys3-2C3E50?style=for-the-badge&labelColor=4A5568" alt="Basys3" />
<img src="https://img.shields.io/badge/Device-Artix--7_XC7A35T-34495E?style=for-the-badge&labelColor=4A5568" alt="Artix-7 XC7A35T" />
<img src="https://img.shields.io/badge/RTL-Verilog--2001-3D5A80?style=for-the-badge&labelColor=4A5568" alt="Verilog-2001" />
<img src="https://img.shields.io/badge/Tool-Vivado_2024.2-46627F?style=for-the-badge&labelColor=4A5568" alt="Vivado 2024.2" />

<br><br>

<img src="./docs/images/motor_control_cover.png" alt="Basys3, L298N, 엔코더 모터, 전원 공급기와 오실로스코프 구성" width="820" />

</div>

<br>

> 🔗 이 저장소는 **Basys3 기반 FPGA 모터 속도 제어** 프로젝트입니다. 이 제어 구조를 Zynq 기반 진동 분류와 출력 보호에 연동한 후속 프로젝트는 별도 저장소 [**Project07_VibrationNPU**](https://github.com/dlgus0630/Project07_VibrationNPU#readme)에 있습니다.

JGB37-520 DC 기어모터의 속도 피드백을 FPGA에서 처리합니다. Hall 엔코더 C1의 펄스를 속도로 환산하고, 고정소수점 PI 제어기가 **10 ms마다** 계산한 듀티로 **20 kHz PWM**을 구동합니다. 제어와 출력 보호는 Verilog-2001 RTL로 구현했고, PC는 UART로 받은 내부 상태를 기록합니다.

**Basys3 · Artix-7 XC7A35T · 100 MHz · Verilog-2001 · Vivado/XSim 2024.2 · MATLAB/Simulink**

| 확인 항목 | 결과 | 근거 |
|---|---|---|
| 기능 검증 | 1,200개 기준 벡터의 정수 출력 일치, XSim 7개 시험 통과 | [검증 항목](#3-검증-흐름) |
| FPGA 구현 | Setup WNS **+0.116 ns**, Hold WHS **+0.093 ns**, DRC 오류 0건 | [배치배선 결과](#4-타이밍과-자원-사용률) |
| 실물 디버깅 | 속도 추정 모드의 순간 전환을 찾아 RTL 수정, 재측정 9,009프레임에서 재발 0건 | [엔코더 디버깅 사례](#2-엔코더-속도-spike-디버깅) |
| 보드 계측 | 27.32 → 40.97 RPM에서 2% 정착시간 **0.82 ± 0.05 s**, 3회 측정 | [응답 그래프와 원시 CSV](#5-실물-측정-결과) |

<br>

## 0. 목차

1. [RTL 아키텍처](#1-rtl-아키텍처)
2. [엔코더 속도 spike 디버깅](#2-엔코더-속도-spike-디버깅)
3. [검증 흐름](#3-검증-흐름)
4. [타이밍과 자원 사용률](#4-타이밍과-자원-사용률)
5. [실물 측정 결과](#5-실물-측정-결과)
6. [SoC 통합과 ILA 시연](#6-soc-통합과-ila-시연)
7. [재현 방법](#7-재현-방법)

<br>

## 1. RTL 아키텍처

```mermaid
flowchart LR
    REF["SW3–SW1<br/>속도 지령"]
    subgraph FPGA["Basys3 FPGA · 100 MHz"]
        CTRL["pid_fixed<br/>고정소수점 PI FSM"]
        PWM["pwm_period<br/>20 kHz PWM"]
        ENC["encoder_speed_hybrid<br/>동기화 · 속도 추정"]
        SAFE["laplace_basys3_top<br/>arm · reset · stall 감시"]
        UART["telemetry_uart<br/>16-byte 프레임"]
        CTRL -->|"duty"| PWM
        ENC -->|"enc_speed"| CTRL
        ENC -->|"encoder_pulse"| SAFE
        SAFE -->|"enabled"| PWM
        CTRL -->|"pid_done · duty · integral"| UART
    end
    REF -->|"reference"| CTRL
    PWM -->|"motor_pwm · JA1"| DRV["L298N"]
    DRV --> MOTOR["JGB37-520"]
    MOTOR -->|"encoder_a · JA4"| ENC
    UART -->|"uart_tx · 115200 baud"| PC["PC 기록 · MATLAB 분석"]
```

| RTL | 설계 판단 |
|---|---|
| [PI 연산 FSM](laplace/rtl/pid_fixed.v) | `start/busy/done`으로 연산을 제어합니다. 오차 계산, 곱셈, 적분 후보 계산과 출력 제한을 여러 클럭에 나눕니다. 계수는 Q16.16, 속도와 듀티는 Q12를 사용합니다. 포화를 더 키우는 방향의 적분 갱신을 막습니다. |
| [엔코더 추정기](laplace/rtl/encoder_speed_hybrid.v) · [반복 나눗셈기](laplace/rtl/unsigned_divider.v) | C1을 2단 플립플롭으로 동기화합니다. 저속에서는 펄스 간 주기를 32클럭 반복 나눗셈으로 환산하고, 고속에서는 10 ms 구간의 펄스 수를 사용합니다. |
| [PWM](laplace/rtl/pwm_period.v) · [최상위 보호 로직](laplace/rtl/laplace_basys3_top.v) | 듀티는 5,000클럭 PWM 주기의 경계에서 적용합니다. 리셋 또는 구동 허용 해제 시 출력을 즉시 LOW로 내립니다. 외부 구동에서 듀티가 25%를 넘고 펄스가 300 ms간 없으면 stall fault를 래치합니다. |
| [UART 송신](laplace/rtl/telemetry_uart.v) · [PC 수집](tools/capture_telemetry.py) | `pid_done` 시점의 지령·속도·듀티·적분값·상태를 기록합니다. 16바이트 프레임의 순번과 XOR checksum을 검사해 누락과 손상 여부를 추적합니다. |

실물 시험의 PI 게인은 `Kp=0.9`, `Ki=6/s`, `Kd=0`입니다. 출력축 15회전을 두 차례에 걸쳐 계측한 결과 C1은 **988.4 상승 에지/회전**이었고, 이를 10 ms 기준으로 환산해 `ENCODER_COUNTS_FULL_SCALE=18`을 적용했습니다. [고정소수점 설계 계약](DESIGN.md) · [엔코더 보정 기록](docs/HARDWARE_TEST_RESULTS.md#encoder-환산)

<br>

## 2. 엔코더 속도 spike 디버깅

| 단계 | 확인한 내용 |
|---|---|
| 관측 | 40.9 RPM 부근에서 UART의 `measured_q12`가 10.61 s, 16.70 s, 22.16 s에 **한 샘플만 1820(약 48.55 RPM)**으로 상승했습니다. [수정 전 hybrid 원시 CSV](artifacts/experiments/hybrid_step_trial_01.csv) |
| 원인 | 40.97 RPM에서 10 ms당 평균 펄스 수는 약 6.75개입니다. 한 구간에서 8개를 세는 순간 기존 기준값에 도달해 펄스 수 방식으로 전환했습니다. 이때 출력되는 RTL 계산값이 `(8 × 932068) >> 12 = 1820`입니다. |
| RTL 수정 | 14개 이상에서 카운트 방식으로 진입하고, 10개 이하에서 펄스 간 주기 방식으로 복귀합니다. 11~13개에서는 직전 모드를 유지하도록 히스테리시스를 추가했습니다. [수정 RTL](laplace/rtl/encoder_speed_hybrid.v) |
| 회귀·보드 재검증 | 카운트가 흔들리는 입력을 testbench에 추가해 400 Q12를 넘는 샘플 간 급변과 모드 상태를 검사했습니다. 수정 후 보드에서 계단 응답을 3회 반복했고, 9,009프레임에서 같은 spike와 sequence 누락, stall fault는 모두 0건이었습니다. [회귀 시험](laplace/tb/tb_encoder_hybrid.v) · [재측정 CSV](artifacts/experiments/) |

[수정 커밋과 재검증 기록](https://github.com/dlgus0630/Project07_MotorControl/commit/977ef1eff4df6e2b1b145ea8e89b5b381b0432cc)

<br>

## 3. 검증 흐름

**MATLAB 정수 모델·Simulink → XSim self-checking testbench → Vivado 배치배선 → 보드 계측**

MATLAB과 RTL은 공통 기준 벡터를 사용해 1,200개 샘플의 듀티, 속도, 적분값, 미분 상태를 정수 단위로 비교합니다. Simulink에서는 속도와 듀티를 대조합니다. [MATLAB 검증 코드](RUN_MATLAB_CHECKS.m) · [기준 CSV](data/pid_reference.csv) · [저장된 Simulink 모델](artifacts/laplace_pid_closed_loop.slx)

| XSim 시험 | 자동 판정 조건 |
|---|---|
| [제어 루프](laplace/tb/tb_pid_loop.v) | 1,200샘플에서 RTL과 기준값 일치, 지령·부하 변경과 리셋 |
| [PI 경계값](laplace/tb/tb_pid_limits.v) | 0%·100% 포화, 적분 갱신 차단, 미분 상태 갱신 |
| [PWM·펄스 정규화](laplace/tb/tb_pwm_encoder.v) | 0%·50%·100% HIGH 길이, enable 해제 시 즉시 차단, 9/18펄스의 0.5 pu 환산 |
| [하이브리드 추정](laplace/tb/tb_encoder_hybrid.v) | 저속 주기 환산, 펄스 timeout 후 0, 펄스 수 변동 시 급변 감시 |
| [UART](laplace/tb/tb_uart_telemetry.v) | 수신 stop bit, 프레임 필드, XOR checksum |
| [최상위 제어](laplace/tb/tb_laplace_top.v) · [외부 구동](laplace/tb/tb_laplace_motor.v) | 내부 plant의 물리 출력 차단, reset 후 명시적 arm, encoder stall 차단 및 fault 래치 |

기록된 최종 회귀에서 **7개 시험 전체 통과**. Tcl은 각 로그의 `TEST PASS`를 확인하며, 실패나 타임아웃이 있으면 검증 단계에서 종료합니다. [회귀 실행 Tcl](vivado/run_simulations.tcl)

<br>

## 4. 타이밍과 자원 사용률

하이브리드 추정기와 UART를 포함한 **PI 폐루프 bitstream**의 100 MHz 배치배선 결과입니다.

| 지표 | 결과 | 지표 | 결과 |
|---|---:|---|---:|
| Setup WNS / TNS | +0.116 / 0.000 ns | LUT | 741 / 20,800 (3.56%) |
| Hold WHS / THS | +0.093 / 0.000 ns | FF | 791 / 41,600 (1.90%) |
| DRC | 오류 0건 | DSP / BRAM 타일 | 4 / 90 (4.44%) · 0 / 50 |

히스테리시스 수정 직후 기본 배치배선에서 setup WNS가 **−0.015 ns**였습니다. `phys_opt_design`과 `route_design`을 `AggressiveExplore`로 다시 실행해 setup·hold 위반을 해소했습니다. 최종 setup 최악 경로는 PI 적분 후보 연산의 DSP 출력에서 `candidate_reg[17]`까지입니다. [재최적화 Tcl](artifacts/postroute_hybrid_fix_timing.tcl) · [타이밍](artifacts/laplace_pi_hybrid_telemetry_timing.rpt) · [자원](artifacts/laplace_pi_hybrid_telemetry_utilization.rpt) · [DRC](artifacts/laplace_pi_hybrid_telemetry_drc.rpt) · [최종 bitstream](artifacts/laplace_pi_hybrid_telemetry.bit)

<br>

## 5. 실물 측정 결과

### 27.32 → 40.97 RPM 계단 응답

![UART 계측 1회차. 목표 속도와 엔코더 속도, 100 ms 이동평균](artifacts/experiments/hybrid_fixed_step_trial_01_response.png)

UART로 받은 **엔코더 환산 속도**에 100 ms 이동평균을 적용해 응답 지표를 계산했습니다. 아래 값은 각 조건에서 3회 시험한 평균 ± 표준편차입니다. [1회차 원시 CSV](artifacts/experiments/hybrid_fixed_step_trial_01.csv) · [MATLAB 지표 계산](matlab/ANALYZE_TELEMETRY.m)

| 지표 | 펄스 수만 사용 | 하이브리드 추정기 + 히스테리시스 |
|---|---:|---:|
| 상승시간 (10~90%) | 0.327 ± 0.015 s | 0.307 ± 0.006 s |
| 오버슈트 | 7.87 ± 2.51% | 6.59 ± 0.64% |
| **2% 정착시간** | **8.40 ± 3.25 s** | **0.82 ± 0.05 s** |
| 정상상태 속도 | 40.736 ± 0.003 RPM | 40.767 ± 0.028 RPM |
| 정상상태 오차 | −0.581 ± 0.007% | −0.506 ± 0.068% |

[펄스 수 방식 집계](artifacts/experiments/baseline_step_summary.csv) · [수정 후 집계](artifacts/experiments/hybrid_fixed_trials_summary.csv)

### 출력축 속도 교차 확인

| 목표 속도 | C1 주파수로 환산 | 출력축 5회전 직접 계측 | 목표 대비 축 속도 오차 |
|---:|---:|---:|---:|
| 13.66 RPM | 221.2 Hz → 13.43 RPM | 22.40 s → 13.39 RPM | −1.94% |
| 27.32 RPM | 446.4 Hz → 27.10 RPM | 11.10 s → 27.03 RPM | −1.06% |

개방 루프에서는 JA1에서 20 kHz·약 25% PWM을 계측했고, L298N의 ENA 전달과 C1 피드백 입력을 확인했습니다. [보드 계측 기록](docs/HARDWARE_TEST_RESULTS.md) · [UART 실험 절차](docs/TELEMETRY_EXPERIMENT.md)

<br>

## 6. SoC 통합과 ILA 시연

| 프로젝트 | 확인할 내용 |
|---|---|
| [Project07_VibrationNPU](https://github.com/dlgus0630/Project07_VibrationNPU#readme) | 모터 제어 RTL을 확장한 Zybo Z7-20 통합 프로젝트. Zynq PS에서 센서를 읽고, AXI4-Lite와 듀얼 포트 BRAM으로 PL의 VHDL FFT·INT8 NPU 및 안전 제어와 연동합니다. |
| [진동 분류·PWM ILA 시연](artifacts/ila_demo/README.md#실제-ila-시연-영상) | 64점 실측 프레임을 재생하는 독립 VHDL 프로젝트입니다. **정상 50% → 첫 이상 경고 → 연속 2회 25% → 연속 3회 LOW**를 실제 ILA에서 확인했습니다. [10초 시연 영상](artifacts/ila_demo/captures/2026-12-05/ila_demo_50_25_low.webm) · [빌드 보고서](artifacts/ila_demo/docs/BUILD_STATUS.md) · [실행·촬영 가이드](artifacts/ila_demo/docs/RECORDING_GUIDE.md) |

<br>

## 7. 재현 방법

### 7-1. MATLAB/Simulink, XSim, Vivado 실행

MATLAB에서 저장소를 열고 기준 모델을 검증합니다. MATLAB Online을 사용했다면 결과 ZIP의 `reports/`를 로컬 저장소에 풀어 적용합니다.

```matlab
RUN_MATLAB_CHECKS
```

Vivado 2024.2를 사용할 수 있는 환경에서 저장소 루트에서 실행합니다.

```bash
python3 -m pip install -r requirements.txt
python3 tools/offline_check.py
python3 tools/run.py sim
python3 tools/run.py build
```

실물 폐루프 설정은 `closed_loop`와 `laplace_counts_full_scale=18`입니다. RTL 또는 설정을 바꾸면 현재 소스로 MATLAB과 XSim을 다시 검증합니다. 기본 경로에서 타이밍을 충족하지 못한 경우에는 앞의 **타이밍과 자원 사용률** 절에 연결한 재최적화 Tcl을 사용합니다. [폐루프 빌드 설정](vivado/laplace_config.tcl)

### 7-2. 보드 배선, 스위치, open-loop 빌드

| 포트 | 연결 |
|---|---|
| JA1 (J1) · JA2 (L2) · JA3 (J2) | L298N ENA · IN1 · IN2 |
| JA4 (G2) | Hall 엔코더 C1 |
| USB-UART (A18) | FTDI 수신, 115200 baud |
| GND | 보드, 엔코더, 드라이버, 모터 전원 공통 |

`SW0`은 reset 이후 OFF → ON으로 arm합니다. `SW3:SW1`은 속도 지령 또는 open-loop 듀티를 선택하고, `SW4`는 외부 모드에서 C1의 1초 누적 펄스 수를 표시합니다. `BTNC`는 리셋과 출력 차단에 사용합니다.

배선은 보드와 모터 전원을 끈 상태에서 변경합니다. 12 V는 L298N 모터 전원에만 연결하고 오실로스코프 ground clip은 공통 GND에 연결합니다. [모터 배선·전원·계측 절차](docs/HARDWARE.md) · [open-loop bitstream](artifacts/laplace_open_loop.bit) · [내부 테스트 plant bitstream](artifacts/laplace.bit)

```bash
python3 tools/run.py open-loop-sim
python3 tools/run.py open-loop-build
```

<div align="center">

# Basys3 FPGA 엔코더 모터 속도 제어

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

Basys3에서 JGB37-520 DC 기어모터의 속도를 제어했습니다. FPGA가 엔코더 펄스로 속도를 추정하고, 고정소수점 PI 제어기로 계산한 듀티를 20 kHz PWM에 적용합니다.

이 모터 제어 구조를 후속 프로젝트에서 Zynq 기반 FFT·INT8 진동 분류와 출력 보호에 연결했습니다. [Project07_VibrationNPU](https://github.com/dlgus0630/Project07_VibrationNPU#readme)

## 0. 목차

1. [시스템 구성](#1-시스템-구성)
2. [핵심 설계](#2-핵심-설계)
3. [검증 및 실측](#3-검증-및-실측)
4. [소스 및 실행](#4-소스-및-실행)

## 1. 시스템 구성

```mermaid
flowchart LR
    REF["속도 지령"] --> PI["Basys3<br/>100 Hz PI 제어"]
    PI --> PWM["20 kHz PWM"]
    PWM --> MOTOR["L298N · DC 모터"]
    MOTOR -->|Hall 엔코더 C1| ENC["속도 추정"]
    ENC --> PI
    PI -->|UART| PC["PC 계측"]
```

## 2. 핵심 설계

| 기능 | 설계 내용 |
|---|---|
| 엔코더 속도 추정 | 저속에서는 펄스 간 주기를, 고속에서는 10 ms간 펄스 수를 사용합니다. 모드 전환에 히스테리시스를 적용해 속도 튐을 줄였습니다. [추정 RTL](laplace/rtl/encoder_speed_hybrid.v) |
| PI·PWM 제어 | 10 ms마다 고정소수점 PI를 계산합니다. 출력이 포화될 때 포화를 키우는 방향의 적분 갱신을 차단합니다. [PI RTL](laplace/rtl/pid_fixed.v) · [PWM RTL](laplace/rtl/pwm_period.v) |
| 출력 보호·계측 | 듀티 25% 초과로 구동 중 엔코더 펄스가 300 ms간 들어오지 않으면 출력을 차단합니다. UART로 지령, 추정 속도, 듀티와 상태를 기록합니다. [최상위 RTL](laplace/rtl/laplace_basys3_top.v) · [UART RTL](laplace/rtl/telemetry_uart.v) |

## 3. 검증 및 실측

| 확인 항목 | 결과 | 근거 |
|---|---|---|
| 기능 검증 | MATLAB 기준 벡터 **1,200샘플**과 RTL 정수 출력이 일치했고, XSim **7개 시험**을 통과했습니다. | [기준 벡터](data/pid_reference.csv) · [XSim 시험](laplace/tb/) |
| 배치배선 | 100 MHz에서 **Setup WNS +0.116 ns**, **Hold WHS +0.093 ns**를 확인했습니다. | [타이밍](artifacts/laplace_pi_hybrid_telemetry_timing.rpt) · [자원 사용률](artifacts/laplace_pi_hybrid_telemetry_utilization.rpt) |
| 보드 계측 | **27.32 → 40.97 RPM** 계단 응답의 2% 정착시간은 **0.82 ± 0.05 s**였습니다. 3회 측정의 평균 ± 표준편차입니다. | [응답 그래프](artifacts/experiments/hybrid_fixed_step_trial_01_response.png) · [측정 집계](artifacts/experiments/hybrid_fixed_trials_summary.csv) |

## 4. 소스 및 실행

- [RTL과 테스트벤치](laplace/) · [고정소수점 설계](DESIGN.md)
- [MATLAB 검증](RUN_MATLAB_CHECKS.m) · [Simulink 모델](artifacts/laplace_pid_closed_loop.slx) · [Vivado 실행 도구](tools/run.py)
- [보드 배선](docs/HARDWARE.md) · [보드 계측 기록](docs/HARDWARE_TEST_RESULTS.md) · [UART 실험 절차](docs/TELEMETRY_EXPERIMENT.md)
- [독립 ILA 시연](artifacts/ila_demo/README.md)

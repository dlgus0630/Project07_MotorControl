# 실행·캡처·영상 촬영 순서

## 처음 연결

1. 보드 USB PROG 포트를 USB 데이터 케이블로 PC에 연결하고 전원을 켠다.
2. Vivado 2024.2 → Open Hardware Manager → Open Target → Auto Connect.
3. Tcl Console에서 내려받은 `Project07_MotorControl` 저장소의 최상위 폴더로 이동한 뒤 아래 명령을 실행한다.

```tcl
cd artifacts/ila_demo
source vivado/hardware.tcl
demo_hw::program
```

4. SW0 OFF, 가운데 BTNC를 한 번 누른 뒤 SW0 ON. LED15와 LED0을 확인한다.
5. ILA Waveform의 Name 열을 넓히고 Radix를 맞춘다.

| 신호 | 표시 |
|---|---|
| requested_duty, consecutive, npu_cycles, total_cycles | Unsigned Decimal |
| features, hidden, logits | Hexadecimal |
| valid, class, warning, derated, fault, armed, pwm | Binary |

ILA 가로축이 Sample로 표시되면 커서 사이 샘플 수로 읽는다.
**1 sample = 10 ns**, PWM 한 주기는 **5,000 samples**, 정상 HIGH는 **2,500 samples**,
제한 HIGH는 **1,250 samples**다. 각각 50 μs, 25 μs, 12.5 μs에 해당한다.

## 영상: 실제 파형 연속 갱신

```tcl
demo_hw::live
```

실제 보드 ILA를 즉시 트리거해 읽고 화면을 반복 갱신한다. 캡처 사이의 간격은 PC/JTAG 갱신 간격이며,
각 화면 안의 샘플 간격은 보드 클럭 10 ns다. 각 원본은 `captures/<시각>_live/frame_0000.ila` 등에 저장한다.

화면 녹화를 시작한 뒤 오른쪽 BTNR을 누른다.

| 진행 | 보드에서 발생하는 동작 | 영상에서 보여줄 것 |
|---|---|---|
| 시작 | 정상 프레임 계산 | PWM 50%, class=0 |
| 약 2초 뒤 | 첫 이상 프레임 계산 | warning=1, PWM 50% 유지 |
| 약 4초 뒤 | 두 번째 이상 프레임 계산 | derated=1, PWM 25% |
| 약 6초 뒤 | 세 번째 이상 프레임 계산 | fault=1, armed=0, PWM LOW |

각 전환 시각에는 FFT·NPU 처리 시간이 더해진다. 자동 순서는 마지막 상태에서 멈춘다.
LOW 상태를 충분히 보여준 후 다음을 실행하고 녹화를 끝낸다.

```tcl
demo_hw::stop_live
```

영상은 보드 버튼·LED 장면과 Vivado ILA 화면을 함께 담으면 조작과 결과가 연결된다.
새 시연은 SW0 OFF → ON 후 BTNR을 누른다.

## 사진: 세 조건을 정확히 캡처

연속 갱신을 멈춘 뒤 조건별 트리거로 원본 데이터와 사진을 저장한다.
`demo_hw::arm`은 트리거를 준비하고, `demo_hw::save`는 Full 상태의 실제 데이터를 저장한다.

### 1. 정상 50%

SW0 OFF → ON, SW1 OFF 상태에서 실행한다.

```tcl
demo_hw::arm baseline
```

Full이 되면 실행한다.

```tcl
demo_hw::save baseline
```

커서로 한 주기 5,000 samples(50 μs), HIGH 2,500 samples(25 μs)를 보여준다.
`requested_duty=2048`, `armed=1`을 함께 넣는다.

### 2. 제한 25%

SW1 ON, 위쪽 BTNU를 한 번 눌러 warning 상태로 만든다.
이후 트리거를 준비하고 BTNU를 한 번 더 누른다.

```tcl
demo_hw::arm derate
```

Full 뒤 저장한다.

```tcl
demo_hw::save derate
```

`consecutive=2`, `derated=1`, `requested_duty=1024`와 PWM 폭 감소를 함께 보여준다.
요청값 변경 후 다음 PWM 주기 경계에서 폭이 줄어든다.

### 3. 래치 LOW

제한 상태에서 트리거를 준비하고 BTNU를 한 번 더 누른다.

```tcl
demo_hw::arm latch
```

Full 뒤 저장한다.

```tcl
demo_hw::save latch
```

`consecutive=3`, `fault_cause=1`, `fault_latched=1`, `armed=0`과 PWM LOW를 함께 보여준다.
이때 `requested_duty=2048`로 남을 수 있다. 구동 허용이 해제되어 PWM은 LOW로 유지된다.

## 사진: FFT·NPU 실제 계산

```tcl
demo_hw::arm infer
```

SW1 OFF 또는 ON을 고른 뒤 BTNU를 누른다. Full 뒤 저장한다.

```tcl
demo_hw::save infer
```

`inference_start`부터 `inference_done`까지와 feature·hidden·logits·class·처리 클럭을 함께 보여준다.
이 ILA의 busy는 전체 추론 busy이고, `npu_cycles`는 NPU가 실제 기록한 처리 클럭 수다.
packed byte를 풀어 읽는 표는 [README](../README.md)에 있다.

## 파일 보관

각 수동 캡처 폴더에 원본 `.ila`, `.csv`, `.vcd`, `capture_manifest.json`이 생성된다.
화면 PNG와 영상 MP4도 해당 폴더에 저장한다. live 폴더에는 실제 프레임 `.ila`와 갱신 시각 목록이 있다.
화면 캡처에는 신호 이름, 시간축, 상태 값과 커서를 남긴다.

Project07로 옮길 때는 PNG/영상과 해당 원본·manifest를 함께 가져간다.
캡션은 [기능 중심 문구](PORTFOLIO_CAPTIONS.md)를 사용하고 시험 환경은 출처 기록을 유지한다.

# 실제 보드 캡처 저장 위치

Hardware Manager에서 실제 데이터를 읽으면 이 폴더 아래에 캡처별 하위 폴더가 생성됩니다.
수동 캡처는 `.ila`, CSV, VCD, `capture_manifest.json`을 함께 저장합니다.
영상용 live 관측은 매번 읽은 실제 `.ila` 프레임과 시각 목록을 저장합니다.

화면 PNG와 영상(WebM 또는 MP4)은 대응하는 하위 폴더에 넣습니다.
시뮬레이션 WDB는 `build/simulation/`에 별도로 생성됩니다.

2026년 12월 5일 시연의 10초 영상, 상태별 ILA 원본과 캡처는 [시연 결과](../README.md#실제-ila-시연-영상)에서 확인할 수 있습니다.

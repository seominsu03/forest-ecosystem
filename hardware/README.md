# 아두이노로 상단 조작하기

`ForestController/ForestController.ino`를 Arduino IDE에서 열고 Uno 또는 Nano에 업로드합니다. 버튼과 조이스틱 중 하나를 연결하거나 둘 다 연결할 수 있습니다.

| 연결 | 동작 |
|---|---|
| D2 ↔ GND 버튼 | 시작 |
| D3 ↔ GND 버튼 | 일시정지·재개 |
| D4 ↔ GND 버튼 | 초기화 |
| D5 / D6 / D7 ↔ GND 버튼 | 0.5배 / 1배 / 3배 |
| D8 ↔ GND 버튼 | 영상 인식 입력 켜기·끄기 |
| 조이스틱 VRx → A0, SW → D9, VCC → 보드 전압, GND → GND | 좌우로 항목 이동, 누르면 실행 |
| D10 ↔ GND 점퍼 | 조이스틱 사용 시 연결 |

Uno/Nano의 버튼 입력은 내부 풀업을 사용합니다. 버튼만 연결할 때는 D10을 비워 둡니다. 조이스틱은 좌우 이동 사이에 중립으로 돌려놓습니다.

1. Arduino IDE의 시리얼 모니터를 닫습니다.
2. USB로 연결하고 Processing 스케치를 실행합니다.
3. 스케치 창에서 **F8**을 눌러 아두이노 포트를 선택합니다. 포트가 여럿이면 F8로 순환하며, 상단에 현재 포트가 표시됩니다. 마지막 포트 다음에는 연결이 해제됩니다.
4. 버튼이나 조이스틱을 사용합니다. 시작 전 배속처럼 화면에서 비활성화된 항목은 아두이노에서도 적용되지 않습니다.

USB 시리얼은 **115200 baud**에서 한 줄에 명령 문자 하나를 전송합니다. `0`~`6`은 시작, 정지·재개, 초기화, 0.5배, 1배, 3배, 영상 입력 순서입니다. `L`·`R`은 조이스틱 선택 이동, `P`는 선택 실행입니다.

## 손 인식 연결

팀의 손 인식 코드는 별도 `feature/hand-weather` 브랜치에서 작업 중입니다. 이 브랜치의 상단 영상 버튼과 Arduino D8은 공통 입력 스위치를 바꿉니다. 손 인식 결과가 확정된 프레임에 카메라 코드에서 다음처럼 기존 요청을 호출합니다.

```java
submitFromVideo(new SimulationRequest(WeatherType.RAIN));
```

`submitFromVideo`는 영상 입력이 켜진 동안만 날씨·낙뢰 명령을 처리합니다. 주먹을 새로 쥐는 순간을 구현한 경우 같은 함수에 `new SimulationRequest(CommandType.STRIKE_LIGHTNING)`을 한 번 보냅니다. 카메라의 인식 주기와 창 표시를 연결할 때는 `simulationView.controls.videoEnabled`를 읽을 수 있습니다.

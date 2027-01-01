---
title: "GNSS 측위 단계별 정확도와 RTK 구성"
description: "단독 측위, SBAS, DGNSS, RTK, PPP의 측위 원리와 제조사·공공기관이 공개한 정확도, 도심 주행 시험에서 나온 RTK 가용률, 단계별 장비와 NTRIP 구성, 기록에서 측위 상태를 확인하는 방법."
date: 2026-12-26 19:21:00 +0900
categories: [센서, GNSS·IMU]
tags: [gnss, rtk, sbas, kass, dgnss, ppp, ntrip, rtcm, nmea, gnss-ins]
series: sensor
series_order: 8
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: GNSS 측위 단계별 정확도와 필요한 장비, 기록에서 측위 상태를 확인하는 방법을 설명한다.
> - **대상**: GNSS로 차량 위치를 기록하거나 RTK 장비를 구성하는 사람
> - **다루는 내용**
>   1. **측위 단계 선택**: 상황별 권장과 이유, 단계별 차이
>   2. **측위 원리**: 단계마다 없앨 수 있는 오차
>   3. **공개된 정확도**: 제조사 사양과 실제 주행 시험의 차이
>   4. **보정 데이터 수신**: SBAS, PPP, RTK의 보정을 받는 구성
>   5. **기록 확인**: NMEA 기록에서 측위 상태를 가려내는 방법
> - **기준 자료**: u-blox, OxTS, SBG Systems의 공개 사양, GPS·Galileo·KASS의 공식 문서, Humphreys 등의 도심 주행 시험
{: .prompt-summary }

같은 수신기라도 보정 데이터와 수신 환경에 따라 위치 오차가 m 단위에서 cm 단위까지 달라진다. 위치 값만 기록하면 그 순간의 정확도가 어느 수준이었는지 나중에 알 수 없다.

## 1. 측위 단계 선택

**차로를 구분하거나 다른 센서의 기준값으로 쓸 위치라면 RTK를 쓰고, 기준국을 구하기 어려우면 PPP를 쓴다. 1 m 안팎의 오차를 허용하면 SBAS로 충분하다.** SBAS의 공개 사양은 CEP 0.6~2.0 m다. 그보다 정확한 위치에는 carrier phase를 쓰는 RTK나 PPP가 필요하다.

SBAS는 정지궤도 위성이 방송하는 보정을, RTK는 가까운 기준국의 관측값을, PPP는 정밀 궤도와 clock 정보를 받아 오차를 줄인다. PPK는 저장한 관측값을 주행 뒤에 푸는 후처리 방식이다.

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| --- | :---: | --- |
| 1 m 안팎의 오차를 허용한다 | SBAS | 보정용 통신이 필요 없다 |
| 차로를 구분하거나 다른 센서의 기준값으로 쓴다 | RTK나 PPP | SBAS의 오차는 1 m 안팎이다 |
| 시험을 짧게 여러 번 나눠서 한다 | RTK | 수렴 시간이 짧다 |
| 기준국을 구하기 어렵다 | PPP | 기준국이 필요 없다. 수렴 시간을 확보한다 |
| 도심처럼 GNSS가 끊기는 구간이 있다 | GNSS/INS 결합 | IMU가 끊긴 구간을 이어 간다 |
| 실시간 위치가 필요 없는 기준 궤적을 만든다 | 원시 관측값을 저장해 PPK | 단절 뒤의 데이터까지 써서 오차가 작다 |

_표 1. 상황에 따른 측위 방식. RTK의 기준국을 고르는 기준은 4.3에 있다._

### 1.2 RTK만으로 부족한 경우

- 도심에서는 RTK 해가 자주 끊긴다. 오스틴 도심 시험에서 상용 RTK 수신기가 해를 낸 비율은 61%였다(3.3). INS 결합이나 후처리로 빈 구간을 메운다.
- 단절이 길면 INS를 결합해도 실시간 위치가 m 단위로 벌어진다(3.4). 실시간 위치가 필요 없다면 PPK가 낫다.
- 기준국을 구하기 어려우면 PPP를 쓴다. 수렴에 20~30분이 걸리는 서비스도 있어(4.2) 시험을 짧게 나눠서 할 때는 불리하다.

### 1.3 단계별 차이

| 단계 | 쓰는 측정값 | 보정 데이터 | 공개 사양의 정확도 | 수신기와 안테나 | 통신 |
| :---: | :---: | :---: | :---: | --- | :---: |
| 단독 측위(SPS) | Pseudorange | 없음 | 1.5~3.0 m CEP | 일반 수신기 | 없음 |
| SBAS | Pseudorange | 정지궤도 위성이 방송 | 0.6~2.0 m CEP | SBAS를 켠 수신기. 한국에서는 남쪽 하늘이 보여야 함 | 없음 |
| DGNSS | Pseudorange | 가까운 기준국의 보정값 | 0.4~0.5 m CEP | DGNSS를 지원하는 수신기 | 기준국 보정을 받을 통신 |
| RTK | Carrier phase | 기준국의 관측값(RTCM 3) | 0.01 m + 1 ppm CEP, L1만 쓰면 0.2 m 1σ | RTK를 지원하는 다중 주파수 수신기와 안테나 | 기준국 무선 모뎀, 또는 NTRIP용 인터넷 |
| PPP | Carrier phase | 정밀 궤도·clock | 0.1 m CEP | PPP 보정을 지원하는 다중 주파수 수신기 | L-band나 E6 수신, 또는 인터넷 |

_표 2. GNSS 측위 단계의 차이. 정확도는 3.1의 제조사 사양에서 뽑은 값이고 하늘이 트인 곳처럼 수신 조건이 좋을 때다. CEP는 측정값의 50%가 들어오는 원의 반지름이다._

어느 단계든 IMU를 결합해 GNSS/INS로 쓸 수 있다. 보정 데이터와 통신은 그대로이고, 정지 상태의 heading이 필요하면 안테나를 2개 단다. 안테나 수를 정하는 기준은 [GNSS/INS의 single antenna와 dual antenna 선택]({% post_url 2026-12-26-sensor-12-gnss-dual-antenna %})에서 다룬다.

## 2. 측위 원리

### 2.1 Pseudorange와 carrier phase

수신기는 위성 신호의 송신 시각과 수신 시각의 차이로 거리를 측정한다. 이 거리에는 수신기 clock 오차가 섞여 있어 pseudorange라고 부른다.

$$
\begin{aligned}
\rho = r &+ c\,(\delta t_r - \delta t^s) \\
&+ I + T + M + \varepsilon
\end{aligned}
$$

$$r$$은 실제 거리, $$\delta t_r$$과 $$\delta t^s$$는 수신기와 위성의 clock 오차, $$I$$와 $$T$$는 전리층과 대류권 지연, $$M$$은 multipath, $$\varepsilon$$은 수신기 noise다. 미지수가 위치 셋과 $$\delta t_r$$이므로 위성이 4기 이상 필요하다. 위치를 풀면 정확한 시각도 함께 나오기 때문에 GNSS는 시각 기준으로도 쓰인다.

같은 위성 신호의 carrier phase는 mm 단위로 측정할 수 있다. 대신 위성까지 들어가는 파장의 개수에 해당하는 정수 $$N$$(integer ambiguity)을 모른다. 다음 식의 $$\Phi$$는 위상을 거리로 바꾼 값이다.

$$
\begin{aligned}
\Phi = r &+ c\,(\delta t_r - \delta t^s) - I + T \\
&+ M_\Phi + \lambda N + \varepsilon_\Phi
\end{aligned}
$$

GPS L1의 파장 $$\lambda$$는 약 19 cm다. 측위 단계는 이 두 식의 오차를 어떻게 없애는지로 나뉜다.

### 2.2 단계별로 줄어드는 오차

| 단계 | 줄어드는 오차 |
| :---: | --- |
| 단독 측위(SPS) | 없음. L1·L2를 함께 받으면 전리층 지연을 계산 |
| SBAS | 위성 궤도·clock, 전리층 |
| DGNSS | 위성 궤도·clock, 대기 지연 |
| RTK float | DGNSS와 같음. $$N$$은 실수로 추정 |
| RTK fixed | DGNSS와 같음. $$N$$을 정수로 확정 |
| PPP | 위성 궤도·clock. 지역 대기 보정을 더하면 PPP-RTK |

_표 3. 측위 단계별로 줄어드는 오차._

RTK는 두 수신기와 두 위성의 측정을 이중으로 차분해 clock 오차를 제거한다. 두 수신기가 가까우면 대기 지연도 거의 같아 함께 사라진다. 남은 $$N$$을 정수로 확정하면 fixed가 된다. Multipath는 안테나마다 달라서 어느 단계에서도 보정으로 없어지지 않는다.

## 3. 공개된 정확도

### 3.1 제조사 사양

제조사 사양은 하늘이 트인 곳처럼 수신 조건이 좋을 때의 값이다. CEP, 1σ, 95%는 서로 다른 통계 기준이다. 두 수평축의 오차가 크기가 같은 정규분포이면 95% 반지름은 CEP의 2.08배, 한 축의 1σ는 CEP의 0.85배다. SBAS의 CEP 1.0 m는 95% 기준으로 약 2.1 m다.

| 단계 | u-blox ZED-F9P (다중 주파수) | OxTS RT2500 (L1) | OxTS RT2002 v2 (L1·L2) |
| :---: | :---: | :---: | :---: |
| SPS | 1.5 m CEP | 3.0 m CEP | 1.5 m CEP |
| SBAS | 1.0 m CEP | 2.0 m CEP | 0.6 m CEP |
| DGNSS | – | 0.5 m CEP | 0.4 m CEP |
| PPP | – | – | 0.1 m CEP |
| PPP-RTK | 0.06 m CEP 미만(SPARTN) | – | – |
| RTK | 0.01 m + 1 ppm CEP | – | 0.2 m 1σ(L1), 0.01 m 1σ(L1·L2) |

_표 4. 제조사 사양의 수평 정확도. 출처: ZED-F9P-04B 데이터시트 Table 3, 4. SPS와 SBAS는 24시간 정지, RTK는 기준국 거리 1 km와 접지판이 좋은 patch 안테나 조건이다. OxTS 값은 RT User Manual(190204) Table 5._

1 ppm은 기준국에서 10 km 떨어질 때마다 1 cm가 더해진다는 뜻이다. u-blox는 이 식을 20 km까지로 제한한다.

### 3.2 공공 서비스

공공 서비스가 제시하는 값은 다음과 같다.

| 서비스 | 수평 정확도 | 조건 |
| :---: | :---: | --- |
| GPS SPS 성능 표준 | 8 m 이하(95%) | 전 세계 평균. 전리층 보정 잔차, 수신기 noise, multipath는 제외 |
| KASS(한국 SBAS) | 약 1.28 m(95%) | 2026년 3월 성능 분석값. 수직은 약 2.15 m |
| Galileo HAS(PPP) | 15 cm 이하(68%) | Galileo+GPS, 정지, 하늘이 트인 곳. 초기 서비스의 typical 값 |

_표 5. 공공 서비스의 수평 정확도. 출처: GPS SPS Performance Standard 5판 Table 3.8-3과 2.4.5, ICAO APAC GBAS/SBAS ITF/8 IP07, Galileo HAS SDD 1.0 Table 13._

### 3.3 도심에서의 RTK

사양표의 1 cm는 fixed 상태일 때의 값이다. 도심에서는 fixed가 유지되는 비율과 틀린 정수로 확정되는 비율을 함께 본다. Humphreys 등은 미국 오스틴 도심을 포함해 약 2시간 주행하며 같은 구간에서 네 방식을 비교했다. INS나 다른 센서의 도움은 받지 않았다.

| 방식 | 해를 낸 비율 | 틀린 정수로 확정한 비율 | 수평 오차 95% |
| --- | :---: | :---: | :---: |
| 상용 RTK 수신기(Septentrio AsteRx3) | 61% | 0.8% | 8.6 cm |
| 도심용으로 만든 RTK | 77% | 0.7% | 7.5 cm |
| PPP(CSRS-PPP, 후처리) | 74% | – | 154 cm |
| 정밀 궤도와 WAAS 전리층 모델을 쓴 pseudorange 측위 | 100% | – | 275 cm |

_표 6. 오스틴 도심 주행 시험의 측위 방식 비교. 출처: Humphreys et al., Table II. 상용 RTK의 기준국은 시험 경로에서 5.4 km 이내에 있었다._

상용 RTK 수신기는 39%의 시간에 해를 내지 못했다. 도심 기록을 기준값으로 쓰려면 INS 결합이나 후처리로 이 구간을 메워야 한다.

#### 보정 지연과 기준국 거리의 영향

같은 논문은 조건을 하나씩 바꿔 틀린 확정의 비율을 비교했다. 3차원 위치가 기준 궤적에서 30 cm 넘게 벗어나면 틀린 확정으로 셌다.

| 조건 | 해를 낸 비율 | 틀린 정수로 확정한 비율 |
| :---: | :---: | :---: |
| 기준 구성(기준국 4 km 이내) | 87.2% | 2.4% |
| 보정 데이터가 1초 늦음 | 87.0% | 5.0% |
| 기준국 거리 15 km | 86.6% | 7.7% |

_표 7. 보정 지연과 기준국 거리의 영향. 출처: 같은 논문 Table I. 도심용 RTK의 결과이며, 표 6보다 확정 기준이 느슨한 구성이다._

보정이 늦거나 기준국이 멀면 해가 나오는 비율은 거의 그대로인데 틀린 해가 두세 배로 는다. Fixed 비율에는 이 변화가 나타나지 않으므로 보정 나이와 기준국 거리를 상태와 함께 기록한다.

### 3.4 GNSS 단절 구간

IMU와 결합하면 GNSS가 끊긴 구간을 이어 갈 수 있다. SBG Systems가 자사 INS 하나에 대해 공개한 육상 주행 사양은 다음과 같다. Odometer를 함께 쓴 값이다.

| GNSS 단절 시간 | 단독 측위 | RTK | PPK(후처리) |
| :---: | :---: | :---: | :---: |
| 없음 | 1.2 m | 0.01 m + 0.5 ppm | 0.01 m + 0.5 ppm |
| 10초 | 1.5 m | 0.15 m | 0.03 m |
| 60초 | 4 m | 3 m | 0.4 m |

_표 8. GNSS 단절 시간에 따른 수평 위치 정확도. 출처: SBG Systems, Pulse-40v2 Land 사양(2026-12-26에 확인)._

실시간 RTK는 60초가 끊기면 m 단위로 벌어진다. 후처리는 단절 뒤의 데이터까지 쓰므로 오차가 훨씬 작다. 실시간 위치가 필요 없는 기준 궤적이라면 원시 관측값을 저장해 두고 PPK로 푸는 편이 낫다. 단절 중에 오차를 키우는 IMU의 bias 변화는 [IMU 캘리브레이션 방법과 절차]({% post_url 2026-12-26-sensor-07-imu %})에서 다룬다.

## 4. 보정 데이터 수신

### 4.1 SBAS

KASS는 2023년 7월 26일에 일반용 신호를, 12월 28일에 항공용 서비스를 시작했다. 위성 번호(PRN)는 134와 142이고, 142를 쓰는 두 번째 위성은 2026년 2월 19일에 운용을 시작했다. 펌웨어가 오래된 수신기에서 SBAS가 잡히지 않으면 두 번호가 추적 목록에 있는지 본다. OxTS의 NCOM처럼 SBAS 전체를 `WAAS`로 표시하는 장비도 있다.

### 4.2 PPP

PPP는 기준국이 필요 없는 대신 수렴 시간이 든다. 일본의 MADOCA-PPP는 20~30분의 사전 관측이 필요하다고 안내한다. Galileo HAS가 정식 서비스에서 목표로 하는 수렴 시간은 300초, 지역 대기 보정을 더하는 유럽은 100초다. 3.1에 든 ZED-F9P의 RTK 수렴 시간 사양은 네 위성 시스템을 모두 쓸 때 10초 미만이다. 시험을 짧게 여러 번 나눠서 한다면 RTK가 편하고, 기준국을 구하기 어려운 지역이라면 PPP를 검토한다.

### 4.3 RTK

```mermaid
flowchart LR
    B[기준국] -->|RTCM 3| C[NTRIP caster]
    C -->|인터넷| N[NTRIP client]
    N -->|serial, Ethernet| R[차량 수신기]
    R -.GGA 위치.-> N
    N -.VRS, FKP.-> C
```
_그림 1. NTRIP으로 RTK 보정을 받는 구성. 점선은 차량 위치를 보내는 방향이다._

기준국은 직접 세우거나 네트워크 서비스를 쓴다.

| 항목 | 직접 세운 기준국 | 네트워크 RTK(NTRIP) |
| :---: | :---: | :---: |
| 추가 장비 | 수신기, 안테나, 무선 모뎀 | 인터넷 단말, NTRIP client |
| 쓸 수 있는 범위 | 무선 도달 거리 | 이동통신이 되는 서비스 지역 |
| 절대 좌표 | 기준국 좌표를 정한 만큼 정확 | 서비스의 기준점 좌표계 |
| 맞는 경우 | 통신이 나쁜 시험장, 차량 간 상대 위치 | 일반 도로, 넓은 지역 |

_표 9. RTK 기준국의 구성._

국내에서는 국토지리정보원이 네트워크 RTK 보정정보를 NTRIP으로 제공한다. 회원가입을 한 뒤 caster 주소와 포트, mountpoint, 계정을 client에 넣는다.

| 방식 | 내려받는 보정 | 용도 |
| :---: | --- | :---: |
| VRS | 차량 가까이에 만든 가상 기준국의 관측값 | 측량 |
| FKP | 기준국 망으로 계산한 면 보정 파라미터 | 측량 |
| SSR | 오차 요인별 보정값 | 드론, 차량 |

_표 10. 국토지리정보원의 실시간 보정 서비스. 용도는 서비스 안내의 구분을 따랐다._

VRS와 FKP는 client가 GGA 문장으로 차량 위치를 보내야 한다. SSR은 이 방식을 지원하는 수신기에서만 쓸 수 있다. GNSS 데이터 통합센터는 국토지리정보원을 비롯한 8개 기관의 상시관측소 데이터를 관측소별 mountpoint로 제공한다. 이 경우 시험 장소에서 가까운 관측소를 직접 고른다.

#### Fixed가 되지 않을 때

Client는 정상으로 보이는데 fixed가 되지 않으면 client와 수신기 사이의 전송 속도를 확인한다. 8N1 serial은 1바이트에 10비트를 쓰므로 초당 `baud / 10`바이트까지만 보낼 수 있다. Client가 1초에 받는 바이트 수를 측정해 이 값과 비교한다. 위성 시스템과 주파수가 늘면 보정 데이터도 커진다. 전송 속도가 모자라면 보정이 쌓이면서 보정 나이가 계속 늘어난다.

## 5. 기록 확인

### 5.1 측위 상태 필드

NMEA GGA 문장에 필요한 값이 들어 있다.

| GGA 필드 | 내용 |
| :---: | :---: |
| 6 | 품질. 0 무효, 1 단독, 2 차분(DGNSS, SBAS), 4 RTK fixed, 5 RTK float, 6 추측 항법 |
| 7 | 사용한 위성 수 |
| 13 | 보정 나이[s] |
| 14 | 기준국 ID |

_표 11. GGA에서 측위 상태를 나타내는 필드._

품질 번호만으로 측위 방식을 구분하지 못하는 장비도 있다. Trimble 수신기는 PPP 방식인 RTX의 해도 4로 출력한다.

제조사 고유 출력의 번호는 이 순서와 다르다. OxTS의 position mode는 4가 DGNSS, 5가 RTK float, 6이 RTK fixed, 7이 SBAS다. 숫자가 크다고 더 정확한 상태가 아니므로 장비마다 단계 이름으로 바꿔 저장한다.

### 5.2 상태별 비율 계산

GGA 문장의 checksum을 확인하고 품질, 위성 수, 보정 나이, 기준국 ID를 뽑은 뒤 상태별 비율을 센다. Checksum은 `$`와 `*` 사이 글자를 모두 XOR한 값이다. 입력의 앞 네 문장은 NovAtel, gpsd, DFRobot 문서에 실린 예문이고, 마지막 문장은 오류를 확인하려고 gpsd 예문의 위성 수를 12에서 13으로 바꾼 것이다.

```python
from __future__ import annotations

from collections import Counter

STATES = ("invalid", "single", "differential", "PPS", "RTK fixed", "RTK float",
          "dead reckoning", "manual", "simulation")
LINES = (
    "$GPGGA,202530.00,5109.0262,N,11401.8407,W,5,40,0.5,1097.36,M,-17.00,M,18,TSTR*61",
    "$GPGGA,134658.00,5106.9792,N,11402.3003,W,2,09,1.0,1048.47,M,-16.27,M,08,AAAA*60",
    "$GNGGA,001043.00,4404.14036,N,12118.85961,W,1,12,0.98,1113.0,M,-21.3,M*47",
    "$GNGGA,063924.000,3037.643956,N,10348.010829,E,5,34,0.46,507.909,M,-32.181,M,1.0,3335*76",
    "$GNGGA,001043.00,4404.14036,N,12118.85961,W,1,13,0.98,1113.0,M,-21.3,M*47",
)


def parse_gga(line: str) -> list[str] | None:
    """필드 0~14를 돌려준다. checksum이나 형식이 틀리면 None."""
    body, _, given = line.strip().removeprefix("$").partition("*")
    checksum = 0
    for char in body:
        checksum ^= ord(char)
    fields = body.split(",")
    if f"{checksum:02X}" != given or not 13 <= len(fields) <= 15:
        return None
    if fields[6] not in tuple("012345678"):
        return None
    return fields + [""] * (15 - len(fields))  # 보정이 없으면 끝 필드를 생략하는 장비가 있다


counts: Counter[int] = Counter()
errors = 0
for text in LINES:
    if text[3:6] != "GGA":
        continue
    gga = parse_gga(text)
    if gga is None:
        errors += 1
        continue
    state = int(gga[6])
    counts[state] += 1
    print(f"{STATES[state]}: sats={gga[7]} age={gga[13] or '-'} station={gga[14] or '-'}")

print(f"valid={sum(counts.values())} errors={errors}")
for state, count in sorted(counts.items()):
    print(f"{STATES[state]}: {100.0 * count / sum(counts.values()):.1f}%")
```

```cpp
#include <array>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <optional>
#include <string>
#include <string_view>

namespace {

using float64_t = double;
static_assert(std::numeric_limits<float64_t>::is_iec559 && (sizeof(float64_t) == 8U),
              "float64_t must be 64-bit");

using Fields = std::array<std::string_view, 15U>;

constexpr std::array<std::string_view, 9U> kStates{
    "invalid", "single", "differential", "PPS", "RTK fixed", "RTK float",
    "dead reckoning", "manual", "simulation"};
constexpr std::string_view kQualityDigits{"012345678"};
constexpr std::string_view kHexDigits{"0123456789ABCDEF"};

constexpr std::array<std::string_view, 5U> kLines{
    "$GPGGA,202530.00,5109.0262,N,11401.8407,W,5,40,0.5,1097.36,M,-17.00,M,18,TSTR*61",
    "$GPGGA,134658.00,5106.9792,N,11402.3003,W,2,09,1.0,1048.47,M,-16.27,M,08,AAAA*60",
    "$GNGGA,001043.00,4404.14036,N,12118.85961,W,1,12,0.98,1113.0,M,-21.3,M*47",
    "$GNGGA,063924.000,3037.643956,N,10348.010829,E,5,34,0.46,507.909,M,-32.181,M,1.0,3335*76",
    "$GNGGA,001043.00,4404.14036,N,12118.85961,W,1,13,0.98,1113.0,M,-21.3,M*47"};

[[nodiscard]] bool checksum_matches(std::string_view body, std::string_view given) {
  std::size_t checksum{0U};
  for (const char symbol : body) {
    checksum ^= static_cast<std::size_t>(std::char_traits<char>::to_int_type(symbol));
  }
  const std::size_t high{(checksum / 16U) % 16U};
  const std::size_t low{checksum % 16U};
  return (given.size() == 2U) && (given[0] == kHexDigits[high]) && (given[1] == kHexDigits[low]);
}

// 필드 0~14를 돌려준다. checksum이나 형식이 틀리면 빈 값.
[[nodiscard]] std::optional<Fields> parse_gga(std::string_view line) {
  const std::size_t star{line.find('*')};
  if ((star == std::string_view::npos) || (line.front() != '$')) {
    return std::nullopt;
  }
  std::string_view rest{line.substr(1U, star - 1U)};
  if (!checksum_matches(rest, line.substr(star + 1U))) {
    return std::nullopt;
  }
  Fields fields{};
  std::size_t count{0U};
  bool more{true};
  while (more && (count < fields.size())) {
    const std::size_t comma{rest.find(',')};
    fields[count] = rest.substr(0U, comma);
    ++count;
    more = (comma != std::string_view::npos);
    if (more) {
      rest = rest.substr(comma + 1U);
    }
  }
  const bool quality_ok{(fields[6].size() == 1U) &&
                        (kQualityDigits.find(fields[6]) != std::string_view::npos)};
  if (more || (count < 13U) || (!quality_ok)) {
    return std::nullopt;
  }
  return fields;
}

[[nodiscard]] std::string_view or_dash(std::string_view text) {
  return text.empty() ? std::string_view{"-"} : text;
}

void report() {
  std::array<std::uint32_t, kStates.size()> counts{};
  std::uint32_t valid{0U};
  std::uint32_t errors{0U};
  for (const std::string_view line : kLines) {
    if (line.find("GGA") == 3U) {
      const std::optional<Fields> gga{parse_gga(line)};
      if (gga.has_value()) {
        const Fields& fields{gga.value()};
        const std::size_t state{kQualityDigits.find(fields[6])};
        ++counts[state];
        ++valid;
        std::cout << kStates[state] << ": sats=" << fields[7] << " age=" << or_dash(fields[13])
                  << " station=" << or_dash(fields[14]) << '\n';
      } else {
        ++errors;
      }
    }
  }

  std::cout << "valid=" << valid << " errors=" << errors << '\n';
  std::cout << std::fixed << std::setprecision(1);
  for (std::size_t state{0U}; state < counts.size(); ++state) {
    if (counts[state] > 0U) {
      const float64_t percent{(100.0 * static_cast<float64_t>(counts[state])) /
                              static_cast<float64_t>(valid)};
      std::cout << kStates[state] << ": " << percent << "%\n";
    }
  }
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    report();
  } catch (...) {
    status = 1;
  }
  return status;
}
```

```text
RTK float: sats=40 age=18 station=TSTR
differential: sats=09 age=08 station=AAAA
single: sats=12 age=- station=-
RTK float: sats=34 age=1.0 station=3335
valid=4 errors=1
single: 25.0%
differential: 25.0%
RTK float: 50.0%
```

비율은 예문 네 개를 센 값이며 수신기의 성능과 관계없다. 기록 파일에 쓸 때는 `LINES`를 파일의 각 줄로 바꾼다. 비율의 분모는 checksum이 맞는 GGA의 수이므로, 출력이 끊긴 구간은 필드 1의 UTC 시각 간격으로 따로 확인한다.

### 5.3 틀린 fixed 구분

Fixed 구간만 골랐더라도 틀린 정수로 확정된 해가 섞일 수 있다. 다음 두 가지로 확인한다.

- 이웃한 두 위치의 차이를 속도 출력으로 계산한 이동량과 비교한다. 해가 바뀌는 순간에 도약이 나타난다.
- 같은 지점을 시간을 두고 다시 지나간다. 위성 배치가 바뀌었는데도 위치가 cm 안에서 반복되면 맞는 해일 가능성이 높다.

### 5.4 좌표 기준

위치를 다른 자료와 비교할 때는 좌표 기준도 맞춘다. GGA의 고도는 평균해수면 기준이고 geoid 높이를 따로 준다. WGS 84 타원체고와 섞으면 geoid 높이만큼 어긋나는데, 국내에서는 수십 m다. RTK 결과의 좌표계는 기준국 좌표의 좌표계를 따른다. 국토지리정보원의 위성기준점 좌표는 ITRF2000 기준이다.

## 정리

- SBAS의 오차는 CEP로 1 m 안팎이다. cm급 위치에는 carrier phase를 쓰는 RTK와 기준국 데이터가 필요하다.
- 오스틴 도심 시험에서 상용 수신기의 RTK는 95% 오차 8.6 cm를 냈지만 해를 낸 시간은 61%였다.
- 보정이 1초 늦거나 기준국이 15 km 떨어지면 해를 낸 비율은 그대로인 채 틀린 해가 두세 배로 늘었다.
- 위치와 함께 품질, 위성 수, 보정 나이, 기준국 ID를 기록하고, 도약과 반복 통과로 틀린 fixed를 걸러낸다.

## 참고 자료

- u-blox, ZED-F9P-04B Data sheet, UBX-21044850 R05. <https://content.u-blox.com/sites/default/files/ZED-F9P-04B_DataSheet_UBX-21044850.pdf>
- OxTS, RT User Manual, Revision 190204. <https://www.oxts.com/software/navsuite/documentation/manuals/RTv2_manual.pdf>
- SBG Systems, "INS performance specs - Pulse-40v2 - Land." <https://support.sbg-systems.com/x/xATuC>
- T. E. Humphreys, M. J. Murrian, L. Narula, "Deep urban unaided precise Global Navigation Satellite System vehicle positioning," 2020. <https://arxiv.org/abs/1906.09539>
- U.S. Department of Defense, GPS Standard Positioning Service Performance Standard, 5th ed., 2020. <https://www.navcen.uscg.gov/sites/default/files/pdf/gps/geninfo/2020SPSPerformanceStandardFINAL.pdf>
- European Union, Galileo High Accuracy Service Service Definition Document, Issue 1.0, 2023. <https://www.gsc-europa.eu/sites/default/files/sites/all/files/Galileo-HAS-SDD_v1.0.pdf>
- ICAO APAC GBAS/SBAS ITF/8 IP07, "Korean SBAS (KASS) Operations using 2nd GEO Satellite," 2026. <https://www.icao.int/sites/default/files/APAC/Meetings/2026/GBAS-SBAS%20ITF%208/WPs%20IPs%20Presentations/IP07%20AI4%20KOREAN%20SBAS%20KASS%20Operations%20using%202nd%20GEO%20satellite.pdf>
- ICAO APAC GBAS/SBAS ITF/7 IP06, "Korean SBAS (KASS) Operations and 2nd GEO Satellite Launch," 2025. <https://www.icao.int/sites/default/files/APAC/Meetings/2025/2025%20GBASSBAS%20ITF7/4-Information%20Papers/A4-IP06-Korean-SBAS-KASS-Operations-and-2nd-GEO-satellite-Launch.pdf>
- 일본 내각부, "MADOCA-PPP." <https://qzss.go.jp/en/overview/services/sv13_madoca.html>
- 국토지리정보원, "위성기준점 서비스." <https://map.ngii.go.kr/ms/mesrInfo/gnss/vrsUserView.do>
- GNSS 데이터 통합센터, "실시간 데이터(RTCM)." <https://www.gnssdata.or.kr/rtcm/getRtcmView.do>
- OxTS, NCOM Manual. <https://www.oxts.com/software/navsuite/documentation/manuals/NCOM_man.pdf>
- NovAtel, "GPGGA." <https://docs.novatel.com/OEM7/Content/Logs/GPGGA.htm>
- Trimble, "NMEA-0183 message: GGA." <https://help.fieldsystems.trimble.com/r750/nmea0183-messages-gga.htm>
- DFRobot, "KIT0198 Getting Started." <https://wiki.dfrobot.com/kit0198-us/docs/24732>
- gpsd 프로젝트, "NMEA Revealed." <https://gpsd.gitlab.io/gpsd/NMEA.html>

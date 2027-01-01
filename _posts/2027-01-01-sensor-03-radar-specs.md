---
title: "레이더의 측정 원리와 스펙 보는 법"
description: "FMCW 레이더의 측정 원리, RCS와 Doppler ambiguity 같은 주요 파라미터, clutter와 tracking을 설명하고, 제조사별 차량용 레이더의 스펙을 비교하여 읽는 방법을 정리한다."
date: 2027-01-01 09:00:00 +0900
categories: [센서, 레이더]
group: 구조와 선정
tags: [radar, fmcw, doppler, mimo, rcs, doppler-ambiguity, clutter, tracking, angular-resolution, datasheet]
series: sensor
series_order: 3
math: true
---

> **이 글의 내용**
>
> - **목적**: 레이더가 거리, 속도, 각도를 측정하는 원리와 잘 검출하는 물체의 조건, 데이터시트의 스펙으로 성능을 판단하는 방법을 설명한다.
> - **대상**: 차량용 레이더를 처음 다루거나 선정하는 엔지니어와 대학원생
> - **다루는 내용**
>   1. **레이더 스펙을 이해해야 하는 이유**: ADAS에서의 역할, 스펙과 데이터 문제의 관계, 해상도와 정확도의 차이
>   2. **거리 측정**: Chirp와 beat frequency, 거리 해상도, 최대 거리
>   3. **속도 측정**: 시선 속도, Doppler ambiguity, 속도 해상도
>   4. **각도 측정**: 안테나 배열, 각도 해상도와 FoV, MIMO
>   5. **물체 검출과 tracking**: RCS와 재질, clutter와 glint, 이동 물체와 정지 물체, 필터
>   6. **주요 파라미터와 해상도·최대값의 관계**: 파라미터 요약, 설정에 따른 득과 실, 용도별 chirp 설정의 비교
>   7. **제조사별 제품과 스펙 보는 법**: 제품 비교, 데이터시트를 읽는 순서와 실제 예, 계산 코드
> - **기준 자료**: Texas Instruments SWRA553A와 SWRA554A, ARS 408-21 데이터시트, 제조사의 제품 페이지
{: .prompt-summary }

## 1. 레이더 스펙을 이해해야 하는 이유

### 1.1 배경과 중요성

ADAS의 ACC(adaptive cruise control)는 앞차와의 거리를 유지하고, AEB(autonomous emergency braking)는 충돌 위험이 있으면 제동한다. 두 기능은 앞차까지의 거리와 상대속도를 알아야 동작한다. 레이더는 전파를 내보내고 반사된 신호를 분석하여 두 값을 직접 측정한다. 그래서 레이더는 ACC와 AEB에서 다른 차량을 감지하는 주요 센서로 쓰인다. Bosch도 전방 레이더의 용도로 ACC와 차량, 보행자, 자전거에 대한 AEB를 제시한다.

레이더가 모든 물체를 똑같이 잘 검출하는 것은 아니다. 금속으로 된 차량은 전파를 강하게 반사하지만, 사람이나 금속이 아닌 물체는 반사가 약하다. 정지한 물체는 움직이는 물체보다 주변 배경과 구분하기 어렵다. 이 특성을 모르면 차량을 기준으로 적힌 성능을 보행자나 정지 차량에도 기대하게 된다.

레이더의 데이터는 카메라 영상처럼 눈으로 보고 품질을 판단하기 어렵다. 나란히 달리는 두 차량이 점 하나로 나오더라도, 그 점만 보고는 차량이 한 대인지 두 대인지 알 수 없다. 이 현상이 고장인지 레이더의 한계인지는 스펙을 계산해야 구분할 수 있다.

데이터시트를 읽을 때도 주의할 점이 있다. 먼 곳을 보는 설정과 가까운 곳을 자세히 보는 설정을 나누어 사용하는 레이더가 있다. 데이터시트의 최대 거리와 가장 좋은 해상도가 서로 다른 설정의 값이면, 두 성능을 동시에 얻을 수 없다.

### 1.2 데이터의 증상과 관련 스펙

다음 표는 레이더 데이터에서 볼 수 있는 증상과 확인할 스펙을 연결한 것이다. 표에 나오는 용어는 오른쪽에 적은 절에서 설명한다.

| 증상 | 가능한 원인 | 확인할 스펙 | 설명 |
| --- | :---: | :---: | :---: |
| 앞뒤로 가까운 두 물체가 하나로 나옴 | 주파수가 변하는 폭이 좁음 | 거리 해상도 | 2.2절 |
| 보행자가 표기된 최대 거리보다 가까이 와야 나옴 | 보행자의 약한 반사 | 최대 거리의 기준 물체 | 5.1절 |
| 가로질러 가는 차량이 정지한 물체로 나옴 | 시선 방향의 속도만 측정 | – | 3.1절 |
| 접근하는 차량이 멀어지는 것으로 나옴 | 측정할 수 있는 속도 초과 | 속도 범위 | 3.2절 |
| 나란히 달리는 두 차량이 하나로 나옴 | 짧은 안테나 배열 | 각도 해상도 | 4.2절 |
| 차량이나 보행자가 없는 곳에 점이 나옴 | 주변 구조물의 반사, 회로의 잡음 | 검출 기준 | 5.2절 |
| 앞차의 위치가 좌우로 흔들림 | 반사 중심의 이동 | 각도 정확도 | 5.2절 |
| 정지한 차량이 늦게 나오거나 빠짐 | 배경과 같은 속도 | 각도 해상도, 높이 측정 | 5.3절 |

_표 1. 레이더 데이터의 증상과 관련 스펙._

### 1.3 해상도, 정확도, 최대값의 차이

레이더의 스펙은 거리, 속도, 각도마다 해상도, 정확도, 최대값으로 나뉜다.

- **해상도(resolution)**: 두 물체를 따로 구분할 수 있는 최소 간격이다. 거리 해상도가 0.5 m이면, 같은 방향에서 같은 속도로 움직이는 두 물체가 0.5 m보다 가까울 때 하나로 나올 수 있다.
- **정확도(accuracy)**: 물체 하나를 측정한 값과 실제 값의 차이다. 물체가 하나뿐이고 반사 신호가 충분히 강하면 해상도보다 훨씬 작은 오차로 위치를 구할 수 있다.
- **최대값**: 올바르게 측정할 수 있는 범위의 한계다. 최대 거리, 최대 속도, FoV(field of view, 시야각)가 여기에 해당한다.

정확도가 좋다고 해상도까지 좋은 것은 아니다. 정확도가 0.1°인 레이더도 각도 해상도가 1.6°이면 1° 떨어진 두 차량을 구분하지 못할 수 있다.

**레이더의 스펙은 같은 측정 설정에서 나온 해상도, 정확도, 최대값끼리 묶어서 읽는다.** 6장에서 설명하듯이 해상도를 높이는 설정은 최대값을 낮추는 경우가 많기 때문이다.

## 2. 거리 측정

### 2.1 Chirp와 beat frequency

전파가 물체까지 갔다가 돌아오는 시간을 알면 거리를 구할 수 있다. 100 m 떨어진 물체에서 전파가 돌아오는 데 걸리는 시간은 0.67 µs다. FMCW(frequency-modulated continuous wave) 레이더는 이 짧은 시간을 직접 측정하지 않고 주파수의 차이로 바꾸어 측정한다.

FMCW 레이더는 주파수가 일정한 기울기로 올라가는 신호를 반복하여 내보낸다. 이 신호 하나를 chirp라고 한다. 반사된 chirp는 왕복 시간만큼 늦게 도착하고, 그동안 송신 주파수는 더 올라가 있다. 따라서 송신 신호와 수신 신호 사이에 주파수 차이가 생긴다. 이 차이를 beat frequency(비트 주파수)라고 한다.

![송신 chirp와 수신 chirp의 주파수 차이](/assets/img/sensor-03-radar-specs/chirp-beat.svg){: width="760" }
_그림 1. Chirp와 beat frequency. 왕복 시간은 잘 보이도록 실제보다 길게 그렸다. Bandwidth는 2.2절, 반복 주기는 3.2절에서 설명한다._

물체가 멀수록 왕복 시간이 길어져 beat frequency가 높아진다. 거리 $$R$$에 있는 물체의 왕복 시간 $$\tau$$와 beat frequency $$f_b$$는 다음과 같다.

$$
\tau = \frac{2R}{c}, \qquad f_b = S\,\tau = \frac{2SR}{c}
$$

$$c$$는 빛의 속도이고, $$S$$는 chirp의 주파수가 1초에 올라가는 양, 즉 기울기다. 물체가 여러 개이면 서로 다른 beat frequency가 섞인다. 레이더는 신호를 주파수별로 나누는 계산인 FFT(fast Fourier transform)로 각 물체의 거리를 구한다.

### 2.2 거리 해상도

거리 해상도는 chirp의 주파수가 변하는 폭인 bandwidth(대역폭) $$B$$가 정한다.

$$
\Delta R = \frac{c}{2B}
$$

두 물체의 거리가 비슷하면 beat frequency도 비슷하다. 가까운 두 주파수를 구분하려면 신호를 오래 관측하거나 두 주파수의 차이를 키워야 한다. Chirp를 길게 하면 관측 시간이 늘고, 기울기를 높이면 주파수 차이가 커진다. 두 방법 모두 bandwidth를 넓히므로, bandwidth가 넓을수록 가까운 두 물체를 구분할 수 있다. Bandwidth가 300 MHz이면 거리 해상도는 0.50 m, 1,500 MHz이면 0.10 m다.

다음 그림은 bandwidth가 300 MHz인 레이더로 두 물체를 측정하는 상황을 계산한 것이다. 두 신호가 합쳐지는 모양은 위상에 따라서도 달라진다. 위상은 반복되는 파동이 한 주기 가운데 어느 위치에 있는지를 나타내는 각도이며, 한 주기가 360°다.

![두 물체의 간격에 따른 거리 신호의 모양](/assets/img/sensor-03-radar-specs/range-resolution.svg){: width="860" }
_그림 2. 두 물체의 간격과 거리 신호. 세로 점선은 물체의 실제 위치다. 반사 세기가 같고 관측 구간의 중간에서 위상이 90° 다른 두 물체를 가정한 모의 조건의 계산값이며 실측이 아니다._

이 조건에서 간격이 해상도의 절반이면 봉우리가 하나로 합쳐지고, 두 배이면 뚜렷하게 나뉜다. 간격이 해상도와 같을 때는 겨우 나뉘며, 두 신호의 위상에 따라 합쳐질 수도 있다. 따라서 해상도는 항상 구분된다고 보장하는 간격이 아니라 구분할 수 있는 한계로 해석한다.

식의 $$B$$에는 chirp 전체가 아니라 신호를 기록한 구간의 bandwidth를 넣는다. 그림 2에서 큰 봉우리 옆에 보이는 작은 봉우리는 약한 물체를 가릴 수 있다. 이를 줄이기 위해 기록한 신호의 양 끝을 약하게 하는 window 처리를 적용하면 큰 봉우리가 넓어진다. 그래서 실제 해상도는 식의 값보다 나빠질 수 있다.

### 2.3 최대 거리

최대 거리를 제한하는 조건은 두 가지다.

첫째는 기록할 수 있는 주파수의 한계다. 먼 물체일수록 beat frequency가 높으므로, 레이더가 처리할 수 있는 최대 beat frequency $$f_{b,\max}$$가 거리의 한계를 정한다.

$$
R_{\max} = \frac{c\,f_{b,\max}}{2S}
$$

둘째는 반사 신호의 세기다. 수신한 신호가 회로의 noise(잡음)보다 충분히 강하지 않으면 물체를 검출할 수 없다. 이 한계는 물체의 크기와 재질에 따라 달라지므로 5.1절에서 설명한다. 실제 최대 거리는 두 한계 가운데 짧은 쪽이다.

## 3. 속도 측정

### 3.1 시선 속도

레이더는 연속한 chirp를 비교하여 속도를 측정한다. 물체가 움직이면 chirp마다 거리가 조금씩 달라진다. 이 변화는 beat frequency로 구분하기에는 너무 작지만, 수신 신호의 위상에는 뚜렷하게 나타난다. 77 GHz 전파의 파장은 3.9 mm다. 물체가 1 mm 움직이면 전파의 왕복 거리는 2 mm 달라지므로 위상이 약 185° 변한다.

이 방법으로 측정하는 값은 물체의 실제 속도가 아니라 레이더에 가까워지거나 멀어지는 방향의 성분이다. 이 성분을 시선 속도(radial velocity)라고 한다.

![차량의 진행 방향에 따른 시선 속도](/assets/img/sensor-03-radar-specs/radial-velocity.svg){: width="760" }
_그림 3. 실제 속도와 시선 속도. 자차는 정지해 있고 세 차량의 속력은 같다고 가정했다. 마주 오는 차량은 두 속도가 같다._

레이더가 측정하는 속도는 레이더에 대한 상대속도다. 차량이 50 km/h로 직진하면 바로 앞의 정지한 물체는 50 km/h로 접근하는 것으로 측정된다. 물체가 정지해 있는지 판단하려면 차량의 속도를 보정해야 한다.

자차가 정지해 있으면, 앞을 가로지르는 차량은 빠르게 달려도 시선 속도가 0에 가깝다. 자차가 달리면 이 차량은 같은 방향에 있는 정지 물체와 비슷한 속도로 측정된다. 따라서 교차로에서 속도만으로 움직이는 물체를 고르면 이 차량을 정지한 물체로 잘못 판단할 수 있다. 가로 방향의 속도는 여러 시점의 위치를 비교하거나 다른 센서를 함께 사용하여 구한다.

### 3.2 최대 속도와 Doppler ambiguity

위상은 한 바퀴를 돌면 같은 값으로 돌아온다. Chirp 사이에 위상이 180°보다 많이 변하면 레이더는 물체가 접근하는지 멀어지는지 구분할 수 없다. 위상이 180° 변하는 것은 왕복 거리가 파장의 절반, 즉 물체의 거리가 파장의 1/4만큼 달라질 때다. 연속한 두 chirp 사이에 이만큼 움직이는 속도가 최대 속도 $$v_{\max}$$다.

$$
v_{\max} = \frac{\lambda}{4T_r}
$$

$$\lambda$$는 전파의 파장이고, $$T_r$$은 chirp가 시작된 뒤 다음 chirp가 시작될 때까지의 시간인 chirp 반복 주기다. Chirp를 자주 보낼수록 위상이 적게 변하므로 더 빠른 물체를 측정할 수 있다.

최대 속도를 넘은 물체도 검출되지만 속도가 잘못 나온다. 예를 들어 최대 속도가 90 km/h인 설정에서 100 km/h로 접근하는 물체는 80 km/h로 멀어지는 것으로 측정된다. 측정값이 $$2v_{\max}$$인 180 km/h만큼 옮겨지기 때문이다. 이 현상을 Doppler ambiguity(속도 모호성)라고 한다. Doppler는 물체의 움직임 때문에 반사된 전파의 주파수와 위상이 달라지는 현상을 가리킨다.

실제 제품은 추가 처리로 이 한계를 넓힐 수 있다. 그러므로 데이터시트의 속도 범위는 $$v_{\max}$$보다 넓을 수 있다.

### 3.3 속도 해상도

속도 해상도는 같은 거리와 방향에 있는 두 물체를 속도로 구분할 수 있는 최소 차이다. Chirp $$N_c$$개를 사용하면 속도 해상도는 다음과 같다.

$$
\Delta v = \frac{\lambda}{2N_cT_r}
$$

분모의 $$N_cT_r$$은 속도를 구하기 위해 신호를 관측한 시간이다. 오래 관측할수록 작은 속도 차이를 구분할 수 있다. 예를 들어 보행자가 주차된 차량 옆에서 레이더 쪽으로 걸어오면, 두 물체의 거리와 방향이 비슷해도 속도가 달라 따로 검출할 수 있다.

관측 시간을 늘리는 데에도 한계가 있다. 관측하는 동안 물체가 거리 해상도보다 많이 움직이면 신호가 여러 거리로 번진다. 측정 주기도 길어져 새로운 데이터가 늦게 나온다.

## 4. 각도 측정

### 4.1 안테나 사이의 위상차

레이더는 간격을 두고 배치한 여러 수신 안테나로 물체의 방향을 구한다. 물체가 정면에 있으면 반사된 전파가 모든 안테나에 동시에 도착한다. 물체가 옆에 있으면 안테나마다 전파가 이동한 거리가 달라져 위상에 차이가 생긴다. 이웃한 두 안테나의 이동 거리 차이는 안테나 간격 $$d$$와 물체의 방향 $$\theta$$로 정해지며, 그 값은 $$d\sin\theta$$다.

간격이 $$d$$인 두 안테나의 위상차 $$\Delta\phi$$와 물체의 방향 $$\theta$$의 관계는 다음과 같다. $$\theta$$는 레이더의 정면을 0°로 한 각도다.

$$
\Delta\phi = \frac{2\pi d\sin\theta}{\lambda}
$$

안테나를 좌우로 배치하면 좌우 방향의 각도인 방위각(azimuth)을, 위아래로 배치하면 고도각(elevation)을 구할 수 있다. 위아래로 배치한 안테나가 없는 레이더는 물체의 높이를 구분하지 못한다.

### 4.2 각도 해상도와 FoV

각도 해상도 $$\Delta\theta$$는 안테나 배열 전체의 길이가 정한다. 안테나 $$N_a$$개를 간격 $$d$$로 배치하면 다음과 같다. 결과의 단위는 rad다.

$$
\Delta\theta \approx \frac{\lambda}{N_a\,d\cos\theta}
$$

배열이 길수록 해상도가 좋아지고, 물체가 정면에서 벗어날수록 나빠진다. 60° 방향에서는 구분할 수 있는 최소 각도가 정면의 두 배로 커진다. 안테나 간격을 파장의 절반으로 두면 안테나 4개의 정면 해상도는 약 29°, 8개는 약 14°다.

각도 해상도가 같아도 구분할 수 있는 실제 간격은 거리에 비례하여 커진다. 거리 $$R$$에서 구분할 수 있는 횡방향 간격은 약 $$R\,\Delta\theta$$다. 이때 $$\Delta\theta$$의 단위는 rad다.

![거리에 따라 구분할 수 있는 횡방향 간격](/assets/img/sensor-03-radar-specs/lateral-separation.svg){: width="760" }
_그림 4. 거리와 각도 해상도에 따른 횡방향 간격. 식으로 계산한 값이며 차로 폭은 3.5 m로 가정했다._

각도 해상도가 1.6°이면 횡방향 간격은 125 m에서 차로 폭인 3.5 m에 도달한다. 이보다 먼 곳에서 나란히 달리는 두 차량은 거리와 속도까지 비슷하면 하나로 나올 수 있다. 레이더가 250 m까지 검출하더라도 250 m에서 차로를 구분할 수 있다는 뜻은 아니다.

안테나 간격 $$d$$를 넓히면 안테나를 늘리지 않고도 배열이 길어진다. 대신 방향을 혼동 없이 구할 수 있는 범위가 줄어든다. 간격이 넓으면 같은 방향에서도 위상차가 커지고, 위상차가 180°를 넘으면 3.2절의 속도와 마찬가지로 다른 방향과 구분할 수 없기 때문이다. 이 범위는 정면을 기준으로 좌우 $$\theta_{\max}$$까지다.

$$
\theta_{\max} = \arcsin\frac{\lambda}{2d}
$$

간격이 파장의 절반이면 이론적으로 ±90°까지 구할 수 있지만, 간격이 파장과 같으면 ±30°로 줄어든다. 그래서 먼 곳을 보는 설정은 좁은 FoV와 좋은 각도 해상도를 사용하고, 가까운 곳을 보는 설정은 넓은 FoV를 사용하는 경우가 많다. 데이터시트의 FoV에는 안테나가 옆 방향으로 전파를 약하게 보내는 영향도 들어 있다.

### 4.3 MIMO와 가상 안테나

수신 안테나를 늘리면 안테나마다 신호를 처리하는 회로도 늘어난다. MIMO(multiple-input multiple-output)는 송신 안테나도 여러 개 사용하여 적은 수의 안테나로 긴 배열의 효과를 얻는 방법이다.

송신 안테나의 위치가 달라지면 전파가 이동하는 거리도 달라진다. 이 차이는 수신 안테나를 옮긴 것과 같은 효과를 낸다. 그래서 송신 안테나와 수신 안테나의 위치를 더한 자리에 안테나가 있는 것처럼 계산할 수 있으며, 이를 가상 안테나(virtual antenna)라고 한다. 4.2절의 식에서 $$N_a$$에 가상 안테나의 수를 넣으면 MIMO의 각도 해상도를 구할 수 있다. 간격이 파장의 절반일 때 정면 해상도는 수신 안테나 4개만 사용하면 약 29°, 가상 안테나 12개를 만들면 약 9.5°다.

![송신 안테나와 수신 안테나로 만든 가상 안테나](/assets/img/sensor-03-radar-specs/mimo-virtual-array.svg){: width="760" }
_그림 5. 송신 안테나 3개와 수신 안테나 4개로 만든 가상 안테나 12개. 가상 안테나의 색은 사용한 송신 안테나를 나타낸다._

레이더는 수신한 신호가 어느 송신 안테나에서 나왔는지 구분해야 한다. 간단한 방법은 송신 안테나를 차례로 사용하는 TDM(time-division multiplexing)이다. 이 방법을 사용하면 같은 송신 안테나가 다시 신호를 보낼 때까지의 시간이 송신 안테나의 수만큼 길어진다. 송신 안테나가 2개이면 3.2절의 $$T_r$$이 두 배가 되어 최대 속도가 절반으로 줄어든다. 이처럼 MIMO 방식에 따라 각도 해상도를 얻는 대신 최대 속도가 낮아질 수 있다.

## 5. 물체 검출과 tracking

### 5.1 RCS와 물체의 재질

물체가 전파를 레이더 쪽으로 되돌려 보내는 정도를 RCS(radar cross section, 레이더 반사 면적)라고 한다. RCS는 물체의 크기, 모양, 재질, 바라보는 방향에 따라 달라진다. 단위는 m²이고, 1 m²를 기준으로 한 데시벨 값인 dBsm으로도 적는다. 1 m²는 0 dBsm, 10 m²는 10 dBsm, 0.1 m²는 −10 dBsm이다.

수신한 신호의 세기와 noise의 비율을 SNR(signal-to-noise ratio, 신호 대 잡음비)이라고 한다. SNR은 RCS $$\sigma$$에 비례하고 거리의 네제곱에 반비례한다. 송신 출력이 크거나 관측 시간이 길어도 SNR이 높아진다. 검출에 필요한 SNR이 같다면 검출할 수 있는 거리 $$R_{det}$$는 RCS의 네제곱근에 비례한다.

$$
R_{det} \propto \sigma^{1/4}
$$

금속은 전파를 거의 모두 반사하고, 차량에는 전파를 강하게 되돌려 보내는 금속 표면과 모서리가 많다. 금속이 아닌 물체는 전파의 일부를 통과시키거나 흡수한다. Texas Instruments의 문서에 실린 유전율로 계산하면, 전파가 표면에 수직으로 닿을 때 한 면에서 반사하는 전력은 polycarbonate가 약 7 %, 유리가 약 17 %다. 이 비율은 재질만 비교하기 위한 계산값이고 문서의 표에는 유전율을 측정한 주파수가 적혀 있지 않다. 실제 반사는 두께와 모양에 따라서도 달라진다.

사람의 몸도 전파를 반사하지만 차량보다 크기가 작아 RCS가 작다. KIT의 박사학위 논문은 무반향실에서 키 170 cm인 사람 한 명을 5.7 m 거리에 두고 측정했다. RCS는 방향에 따라 −16.6~0 dBsm이었다. 10 dBsm인 물체를 250 m에서 검출하는 레이더를 가정하면, 이 사람에게서 같은 SNR을 얻는 거리는 RCS가 가장 작은 방향에서 약 54 m, 가장 큰 방향에서 약 141 m다. 이 거리는 모의 조건의 계산값이며 실측이 아니다.

차량의 사용 설명서에도 재질에 따른 한계가 적혀 있다. 전방 레이더에 반사되지 않는 재질은 기능이 정상적으로 동작하지 않을 수 있는 조건에 포함된다. Hyundai의 충돌방지 보조 설명서는 그러한 재질로 만든 자전거를, Kia의 smart cruise control 설명서는 그러한 재질로 된 앞차를 예로 든다. **최대 거리는 어떤 물체를 기준으로 정한 값인지 함께 확인하고, 사람과 금속이 아닌 물체는 카메라나 LiDAR를 함께 사용하여 검출한다.**

### 5.2 Noise, clutter, glint

레이더의 측정값에는 원인이 다른 세 가지 오차가 섞인다.

- **Noise**: 수신 회로에서 생기는 불규칙한 신호다. 반사가 약한 물체는 noise에 묻히고, 순간적으로 큰 noise는 물체로 잘못 검출될 수 있다.
- **Clutter**: 노면, guardrail, 표지판, 나무처럼 찾으려는 대상이 아닌 물체에서 돌아온 반사다. 실제 반사이므로 신호가 강해도 잘못된 검출이 될 수 있다. 벽이나 guardrail에 여러 번 반사된 신호는 물체가 없는 위치에 점을 만들기도 하며, 이를 multipath ghost라고 한다.
- **Glint**: 한 물체에서 반사가 일어나는 중심이 옮겨 다니는 현상이다. 차량의 여러 부분에서 돌아온 신호는 위상에 따라 서로 강해지거나 약해진다. 방향이 조금만 바뀌어도 이 위상 관계가 달라져 측정한 반사 중심이 이동한다. 그래서 앞차가 똑바로 달려도 측정한 위치가 좌우로 흔들린다.

레이더는 주변의 noise와 clutter보다 일정한 비율 이상 강한 신호만 물체로 검출한다. 이 방법을 CFAR(constant false alarm rate)라고 한다. 검출 기준을 낮추면 보행자를 더 잘 찾지만 잘못된 검출도 늘어난다. 기준을 높이면 반대가 된다. 금속이 많은 공사 구간이나 guardrail 근처에서는 반사가 많아 오검출과 누락이 생길 수 있다.

### 5.3 이동 물체와 정지 물체

레이더에서는 정지한 물체보다 움직이는 물체를 검출하기 쉽다. 그 이유는 시선 속도에 있다. 차량이 속도 $$v_{ego}$$로 직진하면, 진행 방향에서 $$\theta$$만큼 벗어난 정지 물체는 모두 다음 속도로 접근하는 것으로 측정된다.

$$
v_r = v_{ego}\cos\theta
$$

전방 레이더처럼 정면이 진행 방향과 같으면 이 각도는 4.1절의 $$\theta$$와 같다. 노면, guardrail, 표지판, 정지한 차량이 모두 이 관계를 따른다. 다음 그림은 60 km/h로 달리는 차량의 레이더가 측정할 거리와 속도를 계산한 것이다.

![이동 차량과 정지 차량의 거리와 속도](/assets/img/sensor-03-radar-specs/moving-stationary.svg){: width="760" }
_그림 6. 거리와 시선 속도로 나타낸 이동 차량과 정지 차량. 자차의 속도 60 km/h, 앞차의 속도 40 km/h와 물체의 배치를 가정한 모의 조건의 계산값이며 실측이 아니다._

움직이는 앞차는 배경과 속도가 달라 따로 떨어져 나온다. 정지 차량은 배경의 clutter와 거리와 속도가 모두 비슷하여 각도로만 구분해야 한다. 각도 해상도가 낮거나 높이를 측정하지 못하면 차로 위의 정지 차량과 길가의 표지판, 도로 위의 육교를 구분하기 어렵다.

정지 배경을 지우는 신호 처리도 이 속도 관계를 이용한다. 이 처리는 움직이는 물체를 뚜렷하게 하지만 정지한 차량의 신호까지 지울 수 있다. 레이더가 정지 물체를 검출하지 못하는 것은 아니며, 높이를 측정하고 각도 해상도가 좋은 레이더일수록 배경과 구분하기 쉽다.

ACC를 사용할 때도 정지 차량에 주의해야 한다. Hyundai와 Kia의 설명서는 smart cruise control이 감지하지 못할 수 있는 대상에 정지한 차량을 포함한다. Hyundai의 이 기능은 카메라와 레이더를 함께 사용하고 설명서는 원인을 구분하지 않으므로, 이 항목은 레이더만의 한계가 아니라 기능 전체의 한계로 읽는다.

움직이는 물체라도 3.1절의 차량처럼 정면을 가로지르면 정지 배경과 시선 속도가 같아져 구분하기 어렵다.

### 5.4 필터를 이용한 tracking

한 번의 측정에는 잘못된 검출, 누락, 위치의 흔들림이 섞여 있다. 그래서 레이더를 사용하는 시스템은 여러 시점의 측정을 이어 물체의 위치와 속도를 추정한다. 이 처리를 tracking이라고 하며, 보통 필터를 사용하여 구현한다. 필터는 이전 상태로 현재 위치를 예측하고, 새 측정값으로 예측을 보정한다.

| 단계 | 작업 | 이유 |
| :---: | --- | :---: |
| 1. 예측 | 이전 위치와 속도로 현재 상태 계산 | 측정이 빠진 시점의 보완 |
| 2. 연결 | 예측 위치와 가까운 측정을 같은 물체에 배정 | 다른 물체와 clutter의 분리 |
| 3. 보정 | 예측과 측정의 불확실성에 따라 상태 수정 | Noise와 glint의 영향 감소 |
| 4. 관리 | 여러 번 이어진 물체의 등록, 사라진 물체의 삭제 | 한두 번 나온 오검출의 제거 |

_표 2. 필터를 이용한 tracking의 절차._

2단계에서 배정할 측정이 없으면 보정을 건너뛰고 1단계의 예측만 사용한다. 이 상태가 계속되면 4단계에서 물체를 삭제한다.

기본이 되는 방법은 Kalman filter다. Kalman filter는 예측과 측정의 불확실성을 비교하여 둘을 합친다. 레이더가 측정하는 거리, 각도, 시선 속도는 직교 좌표의 위치와 속도에 대해 nonlinear하다. 이때는 nonlinear한 식을 다루는 EKF(extended Kalman filter)나 UKF(unscented Kalman filter)를 사용하거나, 측정을 직교 좌표로 바꾼 뒤 Kalman filter를 적용한다. 예측 위치 근처에 측정이 여러 개일 때는 가능성이 높은 연결 여러 개를 남겨 두고 이후 측정으로 판단하는 MHT(multiple hypothesis tracking)를 사용할 수 있다. AUMOVIO는 ARS640의 기능으로 MHT를 제시한다.

다음 그림은 직교 좌표로 바꾼 횡방향 위치에 Kalman filter를 적용한 계산이다.

![불규칙한 오차가 있는 측정과 필터의 추정](/assets/img/sensor-03-radar-specs/tracking-filter.svg){: width="760" }
_그림 7. 앞차의 횡방향 위치를 측정한 값과 Kalman filter의 추정값. 측정 주기는 72 ms이고, 측정 오차는 시점마다 독립이며 표준편차가 0.5 m라고 가정한 모의 조건의 계산값이며 실측이 아니다._

2초 이후의 RMSE(평균 제곱근 오차)는 측정값이 0.45 m, 추정값이 0.20 m다. 대신 차로를 바꾸는 6~8초 구간에서는 추정값이 실제 위치보다 늦게 따라간다. 필터가 측정보다 예측을 더 신뢰하도록 설정하면 위치가 더 매끄러워지지만 이 지연이 커진다. Glint처럼 오차가 여러 시점에 걸쳐 이어지면 필터를 적용해도 일부가 남을 수 있다.

해상도가 높은 레이더는 차량 한 대에서 여러 점을 검출한다. 측정이 물체마다 하나라고 가정하는 기본 Kalman filter는 이 데이터에 그대로 적용할 수 없으므로, 점을 먼저 묶거나 물체의 크기까지 추정하는 방법을 사용한다.

## 6. 주요 파라미터와 해상도·최대값의 관계

### 6.1 주요 파라미터

다음 표는 앞에서 설명한 파라미터를 한곳에 모은 것이다. "정하는 요소"는 그 값을 바꾸는 설계나 환경의 조건이다.

| 구분 | 파라미터 | 뜻 | 정하는 요소 | 설명 |
| :---: | :---: | :---: | :---: | :---: |
| 거리 | 거리 해상도 | 앞뒤 두 물체를 구분하는 최소 간격 | Bandwidth | 2.2절 |
| | 최대 거리 | 물체를 검출할 수 있는 한계 | Chirp 기울기, 최대 beat frequency, SNR | 2.3절, 5.1절 |
| 속도 | 최대 속도 | Doppler ambiguity가 없는 속도의 한계 | Chirp 반복 주기 | 3.2절 |
| | 속도 해상도 | 두 물체를 구분하는 최소 속도 차이 | 관측 시간 | 3.3절 |
| 각도 | 각도 해상도 | 나란한 두 물체를 구분하는 최소 각도 | 안테나 배열의 길이 | 4.2절 |
| | FoV | 측정할 수 있는 방향의 범위 | 안테나 간격, 안테나의 방향 특성 | 4.2절 |
| | 가상 안테나 수 | 송신과 수신 안테나를 조합한 수 | MIMO 구성 | 4.3절 |
| 검출 | RCS | 물체가 전파를 되돌려 보내는 정도 | 물체의 크기, 모양, 재질, 방향 | 5.1절 |
| | SNR | 신호와 noise의 비율 | RCS, 거리, 송신 출력, 관측 시간 | 5.1절 |

_표 3. 레이더의 주요 파라미터._

### 6.2 설정에 따른 득과 실

앞에서 설명한 식을 모으면 하나의 성능을 높일 때 무엇이 나빠지는지 알 수 있다. 다음 표는 다른 조건이 같을 때의 관계다.

| 높이려는 성능 | 필요한 변경 | 나빠지는 성능 |
| :---: | :---: | :---: |
| 거리 해상도 | 같은 시간에 더 넓은 bandwidth 사용 | 최대 거리 |
| 최대 속도 | Chirp 길이 단축 | 거리 해상도 또는 최대 거리 |
| | Chirp 수를 유지하고 반복 주기 단축 | 속도 해상도 |
| 속도 해상도 | 관측 시간 연장 | 측정 주기, 빠른 물체의 거리 번짐 |
| 각도 해상도 | 송신 안테나 추가(TDM) | 최대 속도 |
| | 안테나 간격 확대 | FoV |

_표 4. 레이더의 성능 사이의 관계._

첫 행의 이유는 chirp의 기울기다. 같은 시간에 더 넓은 bandwidth를 사용하면 기울기 $$S$$가 커진다. 그러면 같은 거리의 beat frequency가 높아져 더 가까운 거리에서 $$f_{b,\max}$$에 도달한다.

최대 속도를 높이려면 반복 주기를 줄여야 하며, 그 방법의 하나가 chirp를 짧게 하는 것이다. 이때 기울기를 유지하면 bandwidth가 좁아져 거리 해상도가 나빠지고, bandwidth를 유지하면 기울기가 커져 최대 거리가 짧아진다. Chirp 수가 그대로이면 관측 시간도 짧아져 속도 해상도가 나빠진다.

### 6.3 용도별 chirp 설정의 예

Texas Instruments의 문서 SWRA553A는 77 GHz 레이더의 용도별 설정 예를 제시한다. LRR, MRR, SRR, USRR은 각각 장거리, 중거리, 단거리, 초단거리용 설정이다. 다음 표의 반복 주기는 문서의 chirp 길이와 chirp 사이의 시간을 더한 값이다.

| 구분 | 항목 | LRR | MRR | SRR | USRR |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 설정 | Bandwidth(MHz) | 300 | 540 | 750 | 1,500 |
| | 기울기(MHz/µs) | 10 | 12 | 15 | 30 |
| | 반복 주기(µs) | 38 | 55 | 62 | 100 |
| | Chirp 수 | 256 | 128 | 128 | 128 |
| | 최대 beat frequency(MHz) | 15 | 10 | 4.5 | 4.5 |
| 성능 | 거리 해상도(m) | 0.50 | 0.28 | 0.20 | 0.1 |
| | 최대 거리(m) | 225 | 125 | 45 | 22.5 |
| | 최대 속도(km/h) | 92.28 | 63.75 | 56.56 | 35.3 |
| | 속도 해상도(km/h) | 0.72 | 1.00 | 0.88 | 0.55 |

_표 5. 용도별 chirp 설정의 예. 반복 주기는 문서의 두 값을 더한 것이고, 속도 해상도는 77 GHz를 3.3절의 식에 넣어 계산한 값이다. 나머지는 SWRA553A Table 1의 값이다._

표의 최대 거리는 2.3절의 두 한계 가운데 최대 beat frequency가 정하는 값이다. 반사가 약한 물체는 이보다 가까운 거리에서만 검출될 수 있다.

LRR 설정은 225 m까지 측정하는 대신 거리 해상도가 0.50 m다. USRR 설정은 0.1 m를 구분하지만 22.5 m까지만 측정한다. 네 설정 가운데 "최대 225 m, 해상도 0.1 m"를 동시에 만족하는 것은 없다.

최대 속도도 함께 확인해야 한다. 두 차량이 각각 100 km/h로 마주 오면 접근 속도는 200 km/h다. 이 값은 네 설정의 최대 속도를 모두 넘으므로 Doppler ambiguity를 해결하는 처리가 필요하다.

## 7. 제조사별 제품과 스펙 보는 법

### 7.1 제조사별 제품

차량용 레이더는 장착 위치와 용도에 따라 전방 레이더와 코너 레이더로 나뉜다. 전방 레이더는 먼 앞차를 감지하여 ACC와 AEB에 사용하고, 코너 레이더는 차량의 모서리에서 넓은 범위를 감지하여 사각지대 경고 등에 사용한다. 장착 위치와 관계없이 거리, 속도, 방위각과 함께 고도각까지 측정하는 레이더를 4D 레이더라고 한다. 4D 레이더 가운데 안테나 채널을 크게 늘려 각도 해상도를 높인 제품을 imaging radar라고 한다.

다음 표는 제조사가 공개한 값을 모은 것이다. "–"는 확인한 자료에 값이 없는 항목이다.

| 구분 | 제조사 | 제품 | 최대 거리(m) | 거리의 기준 물체 | 방위각 FoV | 방위각 해상도 |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 전방 | Bosch | Front radar | 300 / 391 | – | ±60° | – |
| | | Front radar premium | 302 | – | ±60° | 1.0° |
| | AUMOVIO(옛 Continental) | ARS640 | 300 | – | ±60° | – |
| | Aptiv | FLR7 | 290 | 모터사이클 | ±60° | 2° |
| | ZF | Imaging Radar | 350 | – | 120°(전체) | – |
| | Mobileye | Imaging Radar BSR | 315 | 보행자, 모터사이클, 자전거 | – | 0.5° 미만 |
| | HL Klemove | 4D 이미징 레이더 | 300 | – | ±60° | 1.5° 이하 |
| | | 장거리 레이더 | 250 | – | ±10°(원거리), ±40°(근거리) | 3° |
| 코너 | AUMOVIO | SRR600 | 200 | – | ±81° | – |
| | Aptiv | SRR7 | 160 | 모터사이클 | ±75° | 6° |
| | | SRR7+ | 200 | 모터사이클 | ±75° | 3° |
| | HL Klemove | 코너 레이더(표준) | 100 | – | ±75° | 10° |
| | | 코너 레이더(고성능) | 200 이상 | – | ±85° | 3° 이하 |

_표 6. 제조사별 차량용 레이더. Bosch의 값은 2021년(Front radar premium)과 2023년(Front radar)의 제품 자료, ZF의 값은 2022년 보도 자료, Mobileye의 값은 2025년 보도 자료에서 가져왔다. 나머지는 2026년 12월부터 2027년 1월 사이에 확인한 제조사 페이지의 값이다._

최대 거리의 기준 물체가 다르거나 적혀 있지 않으므로 표의 숫자만으로 순위를 정하지 않는다. 제조사에 같은 RCS와 같은 모드의 값을 요청하여 비교한다. Bosch의 Front radar 자료도 300 m와 391 m를 함께 적었지만 두 값의 조건은 밝히지 않았다.

표의 전방 제품은 최대 거리가 250 m 이상이고, 코너 제품은 최대 거리가 짧은 대신 FoV가 더 넓다. ZF의 120°는 전체 각도이므로 ±60°로 적은 제품과 비교할 때 표기를 맞춘다. ZF와 Mobileye가 공개한 채널 수는 각각 192개와 1,500개 이상이다. ZF는 기존 레이더의 채널 수를 일반적으로 12개로 설명한다.

### 7.2 데이터시트를 읽는 순서

다음 순서로 읽으면 한 설정에서 나온 값끼리 묶고, 필요한 성능과 비교하기 쉽다.

| 단계 | 확인할 항목 | 계산하거나 판단할 내용 |
| :---: | :---: | --- |
| 1. 측정 모드 | 원거리, 근거리 모드의 구분 | 각 값이 어느 모드에 속하는지 |
| 2. 범위 | 최대 거리와 기준 물체, FoV | 필요한 거리와 방향의 포함 여부 |
| 3. 구분 | 거리, 속도, 각도 해상도 | 필요한 거리에서 구분할 수 있는 횡방향 간격 |
| 4. 속도 | 속도 범위, 부호의 정의 | 예상하는 최대 접근 속도의 포함 여부 |
| 5. 정확도 | 측정 조건, tracking 적용 여부 | 허용하는 위치 오차와의 비교 |
| 6. 높이 | 고도각의 해상도와 정확도 | 육교와 차량의 구분 가능 여부 |
| 7. 출력 | 측정 주기, 출력 데이터, 인터페이스 | 주기 사이의 이동 거리, 수신 장치의 유무 |

_표 7. 데이터시트를 읽는 순서._

2단계에서 필요한 거리나 방향이 빠지면 다른 모드나 레이더를 찾아 1단계부터 다시 확인한다. 3단계의 횡방향 간격이 너무 넓으면 각도 해상도가 더 좋은 레이더를 찾거나 카메라, LiDAR를 함께 사용하는 방법을 검토한다.

### 7.3 데이터시트 읽기의 예

다음 표는 77 GHz 레이더인 ARS 408-21의 공개 데이터시트를 앞의 순서로 읽은 결과다. 특정 제품을 권장하는 것이 아니라 읽는 방법을 보이기 위한 예다. 이 레이더는 한 주기에 원거리와 근거리를 모두 측정한다.

| 항목 | 원거리 모드 | 근거리 모드 |
| :---: | :---: | :---: |
| 거리 범위 | 0.20~250 m | 0.20~70 m 또는 100 m(0~±45°), 0.20~20 m(±60°) |
| 방위각 FoV | ±9° | ±60° |
| 거리 해상도 | 최대 1.79 m | 0.39 m |
| 거리 정확도 | ±0.40 m | ±0.10 m |
| 방위각 해상도 | 1.6° | 3.2°(0°), 4.5°(±45°), 12.3°(±60°) |
| 방위각 정확도 | ±0.1° | ±0.3°(0°), ±1°(±45°), ±5°(±60°) |
| 속도 해상도 | 0.37 km/h | 0.43 km/h |
| 고도각 FoV | 14° | 20° |

_표 8. ARS 408-21의 모드별 스펙. 데이터시트의 값이며, 거리와 방위각의 해상도와 정확도는 점 표적을 tracking 없이 측정한 조건이다._

이 표에서 다음 내용을 판단할 수 있다.

- **250 m와 0.39 m는 다른 모드의 값이다.** 원거리 모드의 거리 해상도는 최대 1.79 m다.
- **먼 거리에서는 차로 구분이 어렵다.** 원거리 모드의 각도 해상도 1.6°는 150 m에서 4.2 m에 해당하여 차로 폭보다 넓다. 물체가 하나일 때의 위치 오차는 훨씬 작다. 정확도 0.1°는 150 m에서 0.26 m다.
- **근거리 모드의 가장자리는 성능이 낮다.** 방위각 60°에서는 측정 거리가 20 m로 줄고, 각도 해상도는 정면의 약 4배인 12.3°가 된다. 근거리 FoV 전체에서 정면과 같은 성능을 기대하면 안 된다.
- **고도각은 FoV만 적혀 있다.** 해상도와 정확도가 없으므로, 물체의 높이를 측정하는 레이더로 판단하지 않는다.
- **속도 범위는 −400~+200 km/h다.** 데이터시트는 음수를 멀어지는 물체, 양수를 접근하는 물체로 적었다. 이 정의에 따르면 각각 100 km/h로 마주 오는 차량이 접근 속도의 한계에 해당한다. 부호는 잘못 해석하기 쉬우므로 인터페이스 문서에서 다시 확인한다.
- **측정 주기는 약 72 ms다.** 이 시간에 60 km/h로 달리는 차량은 1.2 m 이동한다. 72 ms는 1초에 약 14번에 해당하지만, 같은 문서의 본문에는 1초에 17번으로 적혀 있다. 이처럼 문서 안의 값이 서로 다르면 제조사에 문의한다.

2장과 3장의 식을 사용하면 데이터시트의 값을 내는 데 필요한 조건도 역산할 수 있다. 중심 주파수가 76.5 GHz일 때, 거리 해상도 0.39 m를 얻으려면 bandwidth가 적어도 384 MHz여야 한다. 속도 해상도 0.37 km/h와 0.43 km/h에 필요한 관측 시간은 각각 19.1 ms, 16.4 ms다. 두 시간을 더해도 72 ms보다 짧으므로, 두 모드를 한 주기에 측정한다는 설명과 모순되지 않는다.

### 7.4 오해하기 쉬운 표기

- **안테나 채널 수**: 채널 수가 많아도 모두 같은 모드에서 사용하지 않을 수 있다. ARS 408-21은 24채널로 표기되어 있지만 원거리와 근거리에 12채널씩 사용한다. 안테나의 간격도 제품마다 다르므로 채널 수만으로 각도 해상도를 비교하지 않는다.
- **Beam width와 각도 해상도**: Beam width는 전파의 세기가 최대값의 절반이 되는 두 방향 사이의 각도다. ARS 408-21의 원거리 beam width는 2.2°이고 각도 해상도는 1.6°다. 제품을 비교할 때는 같은 항목끼리 비교한다.
- **FFT 해상도**: 연구 자료에는 FFT 결과의 눈금 간격이 해상도로 적혀 있는 경우가 있다. 공개 데이터셋 CARRADA의 논문은 bandwidth를 4 GHz, "FFT range resolution"을 0.20 m로 적었다. 2.2절의 식에 4 GHz를 넣으면 0.037 m이므로 두 값이 맞지 않는다. 0.20 m는 최대 거리 50 m를 chirp당 샘플 수 256으로 나눈 값과 같다.
- **조건이 붙은 최대 거리**: ARS 408-21의 데이터시트에는 최대 1,200 m까지 측정하는 특수 소프트웨어가 소개되어 있다. 이 값은 RCS가 크고 시야가 트인 경우에 해당한다. 일반 차량이나 보행자의 검출 거리로 사용하지 않는다.
- **Tracking을 적용한 정확도**: 5.4절의 tracking을 적용한 값은 한 번 측정한 값보다 오차가 작을 수 있으므로, 조건이 다른 두 정확도를 비교하지 않는다.

데이터시트의 값은 점 표적이나 정해진 조건에서 얻은 것이다. 후보를 줄인 뒤에는 실제로 검출할 차량과 보행자를 필요한 거리와 방향에 두고 측정하여 비교한다.

### 7.5 스펙 계산 코드

다음 코드는 표 5의 성능과 7.3절의 계산값을 구한다. 앞의 네 줄은 chirp 설정에서 성능을 구하고, 나머지는 데이터시트의 해상도에서 횡방향 간격과 필요한 조건을 구한다.

**Python**

```python
import math

C = 299_792_458.0


def range_resolution_m(bandwidth_hz: float) -> float:
    return C / (2.0 * bandwidth_hz)


def max_range_m(beat_hz: float, slope_hz_per_s: float) -> float:
    return C * beat_hz / (2.0 * slope_hz_per_s)


def max_velocity_mps(carrier_hz: float, period_s: float) -> float:
    return C / carrier_hz / (4.0 * period_s)


def velocity_resolution_mps(carrier_hz: float, observation_s: float) -> float:
    return C / carrier_hz / (2.0 * observation_s)


def cross_range_m(distance_m: float, angle_deg: float) -> float:
    return distance_m * math.radians(angle_deg)


if __name__ == "__main__":
    # 이름, bandwidth[MHz], 기울기[MHz/us], 반복 주기[us], chirp 수, 최대 beat frequency[MHz]
    configs = [
        ("LRR", 300.0, 10.0, 38.0, 256.0, 15.0),
        ("MRR", 540.0, 12.0, 55.0, 128.0, 10.0),
        ("SRR", 750.0, 15.0, 62.0, 128.0, 4.5),
        ("USRR", 1500.0, 30.0, 100.0, 128.0, 4.5),
    ]
    for name, band, slope, period, chirps, beat in configs:
        dr = range_resolution_m(band * 1e6)
        r_max = max_range_m(beat * 1e6, slope * 1e12)
        v_max = max_velocity_mps(77e9, period * 1e-6) * 3.6
        dv = velocity_resolution_mps(77e9, chirps * period * 1e-6) * 3.6
        print(f"{name}: dR {dr:.2f} m, Rmax {r_max:.1f} m, vmax {v_max:.1f} km/h, dv {dv:.2f} km/h")

    print(f"cross-range at 150 m, 1.6 deg: {cross_range_m(150.0, 1.6):.2f} m")
    print(f"cross-range at 150 m, 0.1 deg: {cross_range_m(150.0, 0.1):.2f} m")
    print(f"bandwidth for 0.39 m: {C / (2.0 * 0.39) / 1e6:.0f} MHz")
    for dv_kmh in (0.37, 0.43):
        t_obs = C / 76.5e9 / (2.0 * dv_kmh / 3.6)
        print(f"observation time for {dv_kmh:.2f} km/h: {t_obs * 1e3:.1f} ms")
```

**C++17**

{% raw %}
```cpp
#include <array>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <string_view>

namespace radar {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t pi{3.14159265358979323846};
constexpr float64_t light_speed{299792458.0};

struct ChirpConfig {
  std::string_view name;
  float64_t bandwidth_mhz;
  float64_t slope_mhz_per_us;
  float64_t period_us;
  float64_t chirps;
  float64_t beat_mhz;
};

[[nodiscard]] constexpr float64_t range_resolution_m(const float64_t bandwidth_hz) noexcept {
  return light_speed / (2.0 * bandwidth_hz);
}

[[nodiscard]] constexpr float64_t max_range_m(const float64_t beat_hz,
                                              const float64_t slope_hz_per_s) noexcept {
  return (light_speed * beat_hz) / (2.0 * slope_hz_per_s);
}

[[nodiscard]] constexpr float64_t max_velocity_mps(const float64_t carrier_hz,
                                                   const float64_t period_s) noexcept {
  return (light_speed / carrier_hz) / (4.0 * period_s);
}

[[nodiscard]] constexpr float64_t velocity_resolution_mps(const float64_t carrier_hz,
                                                          const float64_t observation_s) noexcept {
  return (light_speed / carrier_hz) / (2.0 * observation_s);
}

[[nodiscard]] constexpr float64_t cross_range_m(const float64_t distance_m,
                                                const float64_t angle_deg) noexcept {
  return (distance_m * angle_deg * pi) / 180.0;
}

inline void print_config(const ChirpConfig& cfg) {
  constexpr float64_t carrier{77.0e9};
  const float64_t period_s{cfg.period_us * 1.0e-6};
  const float64_t r_max{max_range_m(cfg.beat_mhz * 1.0e6, cfg.slope_mhz_per_us * 1.0e12)};
  const float64_t v_max{max_velocity_mps(carrier, period_s) * 3.6};
  const float64_t dv{velocity_resolution_mps(carrier, cfg.chirps * period_s) * 3.6};
  std::cout << std::fixed << std::setprecision(2) << cfg.name << ": dR "
            << range_resolution_m(cfg.bandwidth_mhz * 1.0e6) << " m, Rmax "
            << std::setprecision(1) << r_max << " m, vmax " << v_max << " km/h, dv "
            << std::setprecision(2) << dv << " km/h\n";
}

inline void print_report() {
  constexpr std::array<ChirpConfig, 4U> configs{{
      {"LRR", 300.0, 10.0, 38.0, 256.0, 15.0},
      {"MRR", 540.0, 12.0, 55.0, 128.0, 10.0},
      {"SRR", 750.0, 15.0, 62.0, 128.0, 4.5},
      {"USRR", 1500.0, 30.0, 100.0, 128.0, 4.5},
  }};
  for (const ChirpConfig& cfg : configs) {
    print_config(cfg);
  }
  std::cout << "cross-range at 150 m, 1.6 deg: " << cross_range_m(150.0, 1.6) << " m\n";
  std::cout << "cross-range at 150 m, 0.1 deg: " << cross_range_m(150.0, 0.1) << " m\n";
  std::cout << std::setprecision(0)
            << "bandwidth for 0.39 m: " << (light_speed / (2.0 * 0.39)) / 1.0e6 << " MHz\n";
  constexpr std::array<float64_t, 2U> resolutions_kmh{0.37, 0.43};
  for (const float64_t dv_kmh : resolutions_kmh) {
    const float64_t t_obs{(light_speed / 76.5e9) / ((2.0 * dv_kmh) / 3.6)};
    std::cout << std::setprecision(2) << "observation time for " << dv_kmh
              << " km/h: " << std::setprecision(1) << t_obs * 1.0e3 << " ms\n";
  }
}

}  // namespace radar

int main() {
  std::int32_t status{0};
  try {
    radar::print_report();
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

두 프로그램의 출력은 같다.

```text
LRR: dR 0.50 m, Rmax 224.8 m, vmax 92.2 km/h, dv 0.72 km/h
MRR: dR 0.28 m, Rmax 124.9 m, vmax 63.7 km/h, dv 1.00 km/h
SRR: dR 0.20 m, Rmax 45.0 m, vmax 56.5 km/h, dv 0.88 km/h
USRR: dR 0.10 m, Rmax 22.5 m, vmax 35.0 km/h, dv 0.55 km/h
cross-range at 150 m, 1.6 deg: 4.19 m
cross-range at 150 m, 0.1 deg: 0.26 m
bandwidth for 0.39 m: 384 MHz
observation time for 0.37 km/h: 19.1 ms
observation time for 0.43 km/h: 16.4 ms
```

계산한 최대 거리와 최대 속도는 표 5의 문서 값과 소수점 아래에서 조금 다르다. 차이가 가장 큰 값은 USRR의 최대 속도이며, 문서의 값이 0.3 km/h 크다.

## 정리

- 거리 해상도는 bandwidth, 속도 해상도는 관측 시간, 각도 해상도는 안테나 배열의 길이가 정한다.
- 해상도는 두 물체를 구분하는 능력이고, 정확도는 물체 하나를 측정할 때의 오차다. 두 값은 같은 모드의 값끼리 묶어서 읽는다.
- 각도 해상도는 횡방향 간격으로 바꾸어 판단한다. 1.6°는 125 m에서 차로 폭 3.5 m에 해당한다.
- 레이더는 시선 방향의 상대속도만 측정한다. 앞을 가로지르는 차량은 정지한 물체와 비슷한 속도로 나온다.
- 금속으로 된 차량은 RCS가 커서 잘 검출되지만, 사람과 금속이 아닌 물체는 검출 거리가 짧다. 최대 거리의 기준 물체를 함께 확인한다.
- 정지한 물체는 배경의 clutter와 속도가 같아 이동 물체보다 구분하기 어렵다. Clutter와 glint의 영향은 필터를 이용한 tracking으로 줄인다.

## 참고 자료

- V. Dham, "Programming Chirp Parameters in TI Radar Devices," Texas Instruments SWRA553A, 2020. <https://www.ti.com/lit/an/swra553a/swra553a.pdf>
- S. Rao, "MIMO Radar," Texas Instruments SWRA554A, 2018. <https://www.ti.com/lit/an/swra554a/swra554a.pdf>
- C. Iovescu, S. Rao, "The fundamentals of millimeter wave radar sensors," Texas Instruments SPYY005A, 2020. <https://www.ti.com/lit/wp/spyy005a/spyy005a.pdf>
- AUMOVIO Engineering Solutions, "ARS 408-21 long range radar sensor 77 GHz," 데이터시트, 2025. <https://engineering-solutions.aumovio.com/wp-content/uploads/2025/10/121118_FS_ARS-408-21_EN_HS.pdf>
- A. Ouaknine et al., "CARRADA Dataset: Camera and Automotive Radar with Range-Angle-Doppler Annotations," 2020. <https://arxiv.org/abs/2005.01456>
- C. Kumar, H. U. R. Mohammed, G. Peake, "mmWave Radar Radome Design Guide," Texas Instruments SWRA705, 2021. <https://www.ti.com/lit/an/swra705/swra705.pdf>
- S. Abadpour, "Modeling Backscattering Behavior of Vulnerable Road Users Based on High-Resolution Radar Measurements," 박사학위 논문, KIT, 2023. <https://publikationen.bibliothek.kit.edu/1000160786>
- C. Fischer et al., "Detection of Pedestrians in Road Environments with Mutual Interference," 2013. <https://mwt-www.e-technik.uni-ulm.de/public/papers/2013/PID2735353_Fischer.pdf>
- X. Gao, S. Roy, L. Zhang, "Static Background Removal in Vehicular Radar: Filtering in Azimuth-Elevation-Doppler Domain," 2024. <https://arxiv.org/abs/2307.01444>
- A. Scheel, K. Dietmayer, "Tracking Multiple Vehicles Using a Variational Radar Model," 2019. <https://arxiv.org/abs/1711.03799>
- E. B. Champagne, "Radar system for reducing angle tracking errors," US Patent 4,524,359, 1985. <https://patents.google.com/patent/US4524359A/en>
- Hyundai, "SCC Malfunction and Limitations," 사용 설명서. <https://ownersmanual.hyundai.com/full_webhelp/LX3/2026/en_US/id10b9fa231d7.html>
- Hyundai, "Forward Collision-Avoidance Assist Malfunction and Limitations," 사용 설명서. <https://ownersmanual.hyundai.com/full_webhelp/NX4/2025/en_US/id29ee34df952.html>
- Kia, "Limitations of Smart Cruise Control," 사용 설명서. <https://ownersmanual.kia.com/full_webhelp/CV1/2027/en_GB/topics/t00661.html>
- Bosch, "Front radar," 제품 자료(웹 보관본), 2023. <https://web.archive.org/web/20250320120756/https://www.bosch-mobility.com/media/global/solutions/passenger-cars-and-light-commercial-vehicles/driver-assistance-systems/multi-camera-system/front-radar-plus/front-radar_product_onepager_en.pdf>
- Bosch, "Front radar premium," 제품 자료(웹 보관본), 2021. <https://web.archive.org/web/20250320103958/https://www.bosch-mobility.com/media/global/solutions/passenger-cars-and-light-commercial-vehicles/driver-assistance-systems/multi-camera-system/front-radar-plus/onepager_front-radar_en-premium.pdf>
- AUMOVIO, "ARS640," 제품 페이지. <https://www.aumovio.com/en/solutions/driver-assistance/automated-assisted-driving/radar-technology/ars640.html>
- AUMOVIO, "SRR600," 제품 페이지. <https://www.aumovio.com/en/solutions/driver-assistance/automated-assisted-driving/radar-technology/srr600.html>
- Aptiv, "Gen 7 Radar Family," 제품 페이지. <https://www.aptiv.com/en/solutions/intelligent-perception/radars/gen-7-radar-family>
- ZF, "ZF launches 4D Imaging Radar with SAIC in China," 보도 자료, 2022. <https://press.zf.com/press/en/releases/release_48960.html>
- Mobileye, "Mobileye Imaging Radar chosen by global automaker for eyes-off driving," 보도 자료, 2025. <https://www.mobileye.com/news/mobileye-imaging-radar-chosen-by-global-automaker-for-eyes-off-driving/>
- HL Klemove, "전방 레이더," 제품 페이지. <https://www.hlklemove.com/business/AD-solution/radar/front.do>
- HL Klemove, "코너 레이더," 제품 페이지. <https://www.hlklemove.com/business/AD-solution/radar/corner.do>

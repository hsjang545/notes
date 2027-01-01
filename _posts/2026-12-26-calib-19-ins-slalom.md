---
title: "슬라럼 주행을 이용한 차량 INS 캘리브레이션"
description: "차량에 장착한 INS(GNSS+IMU)의 heading, bias, lever arm, 장착 yaw를 슬라럼, 가감속, 좌우 회전 주행으로 구하는 방법. 슬라럼의 원리, 주행별 비교, 절차, 공개 주행 기록에 적용한 예, 검증 방법, Python·C++ 코드."
date: 2026-12-26 22:20:00 +0900
categories: [센서, 센서 퓨전]
tags: [calibration, ins, gnss, imu, slalom, lever-arm, heading, observability, vehicle]
series: calib
series_order: 19
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: 차량에 장착한 INS를 주행으로 캘리브레이션하는 방법과 절차를 설명한다.
> - **대상**: 차량에 GNSS/INS를 장착하고 시험을 준비하는 사람
> - **다루는 내용**
>   1. **주행 캘리브레이션**: 필요한 이유, 구하는 값, 권장 주행
>   2. **원리**: 슬라럼으로 heading과 lever arm을 구할 수 있는 이유와 한계
>   3. **주행 방법의 비교**: 주행별 계산 결과, 장단점, 제조사의 권장
>   4. **절차**: 단계별 작업과 확인 사항
>   5. **적용 예**: 공개된 차량 주행 기록에서 확인한 결과
>   6. **계산 코드**: Python과 C++
>   7. **검증**: 결과를 확인하는 방법과 흔한 오류
> - **기준 자료**: OxTS, NovAtel, SBG Systems의 공개 문서, i2Nav의 공개 GNSS/IMU 데이터
{: .prompt-summary }

## 1. 주행 캘리브레이션

### 1.1 필요한 이유

INS(inertial navigation system)는 IMU가 측정한 각속도와 가속도를 적분하여 차량의 위치, 속도, 자세를 계산하는 장치다. 적분만 하면 오차가 계속 커지므로, 차량용 제품은 GNSS의 위치와 속도로 오차를 보정한다. 이 글에서 INS는 IMU와 GNSS를 결합한 장치를 가리킨다.

INS가 정확하게 동작하려면 차량의 방향, IMU의 오차, GNSS 안테나까지의 거리를 알아야 한다. 그런데 장착한 직후에는 이 값들을 정확히 알 수 없다. IMU의 오차는 전원을 켤 때마다 달라지고, 거리와 각도에는 측정 오차가 있다. 정지한 차량에서는 이러한 오차가 측정값에 드러나지 않는 경우가 많다. 그래서 정해진 방식으로 차량을 주행하여 값을 구한다.

### 1.2 구하는 값

구하는 값은 전원을 켤 때마다 달라지는 값과, 장착 상태가 같으면 변하지 않는 값으로 나뉜다.

| 구하는 시점 | 값 | 의미 |
| --- | :---: | --- |
| 전원을 켤 때마다 | Heading | 북쪽을 기준으로 한 IMU의 방향 |
| | Bias | 움직이지 않을 때도 출력되는 각속도와 가속도 |
| 장착한 뒤 한 번 | Lever arm | IMU에서 GNSS 안테나까지의 거리와 방향 |
| | 장착 yaw | IMU의 전방 축과 차량의 전방 사이의 각도 |
| | Time offset | IMU와 GNSS의 시각 차이 |

_표 1. 주행으로 구하는 값. 저장한 값은 장비를 다시 장착하면 새로 구한다._

전원을 켤 때마다 구하는 값은 INS 내부의 필터가 주행 중에 스스로 추정한다. 필터는 IMU로 예측한 위치와 GNSS가 측정한 위치를 비교하여 값을 조금씩 수정한다. 추정값이 더 이상 크게 변하지 않는 상태가 되는 것을 **수렴**이라고 한다. 한 번 구하여 저장하는 값은 필터가 추정한 결과를 사용자가 확인한 뒤 설정에 입력한다.

이 글에서는 **슬라럼**(slalom), 즉 일렬로 놓은 콘 사이를 좌우로 번갈아 통과하는 주행을 중심으로 설명한다. 그림 1은 위에서 본 슬라럼의 모습이다. 차량은 첫 번째 콘의 왼쪽, 두 번째 콘의 오른쪽, 세 번째 콘의 왼쪽을 차례로 지난다.

![위에서 본 슬라럼 주행](/assets/img/calib-19-ins-slalom/slalom-top-view.svg){: width="760" }
_그림 1. 위에서 본 슬라럼 주행의 개념도. 좌우 폭은 실제보다 넓게 나타냈다._

Bias의 자세한 의미는 [IMU 캘리브레이션 방법과 절차]({% post_url 2026-12-26-sensor-07-imu %})에서, RTK와 안테나 두 개가 필요한 경우는 [IMU와 GNSS·카메라·LiDAR의 캘리브레이션 방법과 절차]({% post_url 2026-12-26-calib-18-imu-sensors %})에서 다룬다.

### 1.3 권장 주행

**정지, 직진 가감속, 슬라럼, 큰 좌우 회전을 차례로 수행한다. 슬라럼만으로는 필요한 값을 모두 구할 수 없다.**

| 순서 | 주행 | 구하는 값 |
| :---: | :---: | --- |
| 1 | 정지 | 각속도의 bias, 차량의 기울기 |
| 2 | 직진 가감속 | Heading, time offset, 장착 yaw |
| 3 | 슬라럼 | Heading, lever arm의 좌우 성분 |
| 4 | 큰 좌우 회전 또는 8자 | 가속도의 bias, lever arm의 전후와 좌우 성분 |

_표 2. 권장하는 주행 순서와 구하는 값. 장착 yaw는 가감속 사이의 직진 구간에서 구한다._

슬라럼의 장점은 폭이 좁은 장소에서도 차량의 움직임을 자주 바꿀 수 있다는 점이다. 한계는 다음 세 가지다.

- 속도가 일정하면 lever arm의 전후 성분과 time offset을 구분할 수 없다.
- 차량의 방향이 조금만 바뀌므로 bias에 대한 정보가 적다.
- Lever arm의 높이는 구할 수 없다. 이 성분은 다른 주행으로도 구하기 어려우므로 직접 측정한다.

8자로 주행할 넓은 장소가 있으면 슬라럼을 생략하고 가감속과 8자만 수행해도 된다.

## 2. 슬라럼의 원리

### 2.1 관측성

어떤 값이 틀렸을 때 GNSS와의 차이로 드러나면 그 값을 추정할 수 있다. 이러한 성질을 **관측성**(observability)이라고 한다. 값이 틀려도 차이가 생기지 않거나, 두 값의 오차가 같은 모양의 차이를 만들면 필터는 값을 정할 수 없다. 따라서 캘리브레이션 주행의 목적은 각 값의 오차가 서로 다른 모양으로 드러나게 하는 것이다.

### 2.2 슬라럼의 움직임

슬라럼의 경로는 사인 곡선으로 나타낼 수 있다. 차량의 속도가 $$v$$로 일정하면 yaw rate $$r$$과 횡가속도 $$a_y$$의 최댓값은 다음과 같다.

$$
\begin{aligned}
r_{\max}&=A\left(\frac{2\pi}{\lambda}\right)^2v\\[1ex]
a_{y,\max}&=A\left(\frac{2\pi}{\lambda}\right)^2v^2
\end{aligned}
$$

$$A$$는 직선에서 옆으로 벗어난 최대 거리다. $$\lambda$$는 좌우로 한 번씩 움직이는 동안 전진한 거리이며, 콘 간격의 두 배다. Yaw rate는 차량이 회전하는 속도이고, 횡가속도는 차량의 옆 방향 가속도다.

![슬라럼의 경로, yaw rate, 횡가속도](/assets/img/calib-19-ins-slalom/slalom-motion.svg){: width="760" }
_그림 2. A 1 m, λ 40 m, 속도 10 m/s인 슬라럼의 움직임. 위의 식으로 계산했으며, 오른쪽이 양수다._

그림 2에서 횡가속도는 콘을 지날 때 가장 크고, 콘과 콘의 중간에서 방향이 바뀐다. 이 방향의 변화가 캘리브레이션에 필요한 정보를 만든다.

| $$\lambda$$ [m] | 속도 [m/s] | 최대 yaw rate [°/s] | 최대 횡가속도 [m/s²] |
| :---: | :---: | :---: | :---: |
| 40 | 5 | 7.1 | 0.62 |
| | 10 | 14.1 | 2.47 |
| | 15 | 21.2 | 5.55 |
| 30 | 10 | 25.1 | 4.39 |

_표 3. 슬라럼의 조건에 따른 움직임. A는 모두 1 m다. 식에 값을 대입한 계산이며 권장 조건이 아니다._

횡가속도는 속도의 제곱에 비례한다. 속도를 10 m/s에서 15 m/s로 높이면 횡가속도는 2.25배가 된다. 따라서 속도와 콘 간격을 정하기 전에 횡가속도를 먼저 계산한다.

### 2.3 Heading을 구하는 원리

INS는 IMU가 측정한 가속도를 heading에 맞추어 북쪽과 동쪽 성분으로 변환한다. Heading이 $$\delta\psi$$만큼 틀리면 변환한 가속도의 방향도 그만큼 틀린다. 슬라럼에서는 횡가속도의 일부가 전후 방향의 가속도로 잘못 계산된다. 전후 방향의 가속도 오차 $$e_x$$는 다음과 같다.

$$
e_x=b_x-a_y\,\delta\psi
$$

$$b_x$$는 가속도계의 전후 방향 bias다. 주행에 따라 이 식의 의미가 달라진다.

- **일정한 속도로 직진**: $$a_y$$가 0이다. $$\delta\psi$$가 식에서 사라지므로 heading을 구할 수 없다.
- **일정한 속도로 원 선회**: $$a_y$$가 일정하다. $$a_y\,\delta\psi$$도 일정하므로 $$b_x$$와 구분할 수 없다.
- **슬라럼**: $$a_y$$의 방향이 계속 바뀐다. $$b_x$$는 일정하므로, $$a_y$$와 함께 변하는 오차가 heading에 의한 것임을 알 수 있다.

직진 가감속에서도 같은 원리로 heading을 구한다. 이때는 횡가속도 대신 전후 방향의 가속도가 변한다.

### 2.4 Lever arm을 구하는 원리

GNSS는 IMU가 아니라 안테나의 위치를 측정한다. 차량이 직진하는 동안에는 lever arm이 틀려도 위치의 차이가 일정하다. 이 차이는 차량의 위치 자체가 틀린 것과 구분할 수 없다.

차량이 회전하면 안테나가 IMU를 중심으로 움직인다. Lever arm이 틀리면 차이의 방향이 차량과 함께 회전하므로, 그 변화에서 오차를 구할 수 있다. 회전한 각도가 클수록 변화도 크다. 그림 2의 슬라럼에서 차량의 방향은 좌우로 9°씩 바뀐다. 이때 10 cm의 오차는 약 1.6 cm의 위치 변화로 나타난다. 8자에서는 차량이 한 바퀴를 회전하므로 10 cm가 모두 나타난다.

높이 방향의 오차는 차량이 좌우로 회전해도 변하지 않는다. 그래서 lever arm의 높이는 평지 주행으로 구할 수 없다.

### 2.5 일정한 속도의 한계

GNSS의 시각이 IMU보다 $$t_d$$만큼 어긋나면, 그동안 차량이 이동한 거리 $$v\,t_d$$만큼 위치가 틀린다. 이 오차의 방향은 차량의 전후 방향이다. Lever arm의 전후 성분이 $$\delta l_x$$만큼 틀렸을 때의 오차도 같은 방향이므로, GNSS와의 차이에는 두 오차가 합쳐진 $$\delta l_x-v\,t_d$$만 나타난다.

속도가 일정하면 차량이 회전해도 두 값을 구분할 수 없다. 10 m/s에서는 lever arm의 10 cm 오차와 time offset의 10 ms 오차가 거의 같게 보인다. 속도를 바꾸면 $$\delta l_x$$는 그대로이고 $$v\,t_d$$만 변하므로 두 값이 구분된다. 슬라럼에 가감속을 추가하는 이유다.

Lee 등(2005)의 관측성 분석도 같은 내용을 보고했다. 가속도가 변하면 자세의 오차를, 각속도가 변하면 lever arm의 오차를 구할 수 있지만, 일정한 각속도는 lever arm의 추정에 도움이 되지 않는다.

## 3. 주행 방법의 비교

### 3.1 주행별 계산 결과

주행에 따른 차이를 비교하기 위해, 60초 동안 주행했을 때 필터가 예상하는 오차의 크기(표준편차)를 계산했다. 표준편차가 처음 값보다 많이 줄어든 항목은 그 주행으로 구할 수 있는 값이다. **이 표는 실제 주행의 결과가 아니라 모의 조건을 식에 대입한 계산이다.**

| 주행 | Heading [°] | 가속도계 bias, 전후 / 좌우 [mm/s²] | Lever arm, 전후 / 좌우 / 높이 [cm] | Time offset [ms] |
| :---: | :---: | :---: | :---: | :---: |
| 처음 값 | 3.00 | 20.0 / 20.0 | 10.0 / 10.0 / 10.0 | 10.0 |
| 정속 직진 | 3.02 | 19.5 / 19.5 | 10.0 / 10.0 / 10.0 | 10.0 |
| 직진 가감속 | 0.03 | 2.4 / 19.5 | 10.0 / 10.0 / 10.0 | 0.3 |
| 원 선회 | 0.50 | 19.8 / 7.2 | 9.7 / 9.3 / 10.0 | 9.7 |
| 8자 | 0.02 | 0.6 / 0.5 | 5.2 / 0.6 / 10.0 | 5.2 |
| 슬라럼 | 0.09 | 19.4 / 7.5 | 3.2 / 0.6 / 10.0 | 3.0 |
| 가감속, 슬라럼, 좌우 회전 | 0.02 | 0.8 / 0.8 | 0.8 / 0.6 / 10.0 | 0.6 |

_표 4. 60초 주행한 뒤의 표준편차. 모의 조건의 계산값이며 실측이 아니다. 마지막 행은 세 주행을 20초씩 수행한 경우다._

계산에는 다음 조건을 사용했다. 속도는 10 m/s이고, 가감속에서만 6.8~13.2 m/s로 변한다. 최대 가속도는 모든 주행에서 약 2.5 m/s²다. 원의 반지름은 40 m이고, 슬라럼은 그림 2과 같다. GNSS는 안테나 1개이며 위치의 표준편차는 1 cm다. IMU의 noise는 5장에서 사용할 ADIS16465의 권장값이고, 나머지 처음 값은 비교를 위해 가정했다.

- **슬라럼**: Heading과 lever arm의 좌우 성분이 크게 줄었다. 전후 성분 3.2 cm와 time offset 3.0 ms는 함께 남았다. 2.5절에서 설명한 이유 때문이다.
- **원 선회**: 두 바퀴 이상 회전해도 lever arm과 time offset이 거의 줄지 않는다. 회전 방향을 바꾸는 8자와 큰 차이가 있다. Heading은 0.50°에서 더 줄지 않는다. 가속도계 bias의 처음 값 20 mm/s²를 횡가속도 2.5 m/s²로 나눈 각도가 약 0.5°이며, 2.3절에서 설명한 대로 이보다 작은 heading 오차는 bias와 구분되지 않기 때문이다.
- **세 주행의 조합**: 같은 60초를 주행해도 슬라럼만 수행한 경우보다 전후 lever arm, bias, time offset의 표준편차가 훨씬 작다.

### 3.2 장단점

| 주행 | 장점 | 단점 | 필요한 공간 |
| :---: | --- | --- | :---: |
| 직진 가감속 | 직선 도로에서 가능하다 | Lever arm을 구할 수 없다 | 긴 직선 |
| 원 선회 | 주행이 단순하다 | 여러 값을 서로 구분할 수 없다 | 지름 80 m |
| 8자 | 대부분의 값을 한 번에 구한다 | 넓은 공간이 필요하다 | 약 160 m × 80 m |
| 슬라럼 | 좁은 폭에서 가능하다 | Bias에 대한 정보가 적다 | 긴 직선 |

_표 5. 주행별 장단점. 공간은 반지름 40 m로 계산했으며 안전거리는 포함하지 않았다._

### 3.3 제조사의 권장 주행

| 문서 | 처음 heading을 정하는 조건 | 권장하는 주행 |
| :---: | --- | --- |
| OxTS RT 시리즈 | 직진하여 5 m/s에 도달하면 이동 방향을 heading으로 사용한다 | 약 15분. 정지, 출발, 회전, 8자 |
| NovAtel SPAN | 5 m/s 이상으로 직진하면 이동 방향을 heading으로 사용한다 | 최대 3분. 차량에 맞는 움직임 |
| SBG Systems | 안테나 1개는 주행하면서, 2개는 정지 상태에서 정한다 | 1~10분. 8자, 강한 제동, 회전 반지름과 속도의 변화 |

_표 6. 제조사 문서의 권장 주행. 5 m/s는 두 문서의 기본값이다._

세 문서는 공통으로 차량을 움직여 INS를 수렴시키도록 요구한다. SBG는 정해진 경로가 없으며, 방향과 속도를 자주 바꾸면 된다고 설명한다. 긴 직선 주행은 피하라고 권한다. OxTS 매뉴얼에는 정지 후 6분 동안 8자로 주행한 예가 있으며, 첫 번째 8자를 마친 뒤에 거의 정확해졌다고 설명한다. 슬라럼은 이 조건에 맞는 주행의 하나다. 사용하는 장비의 문서에 절차가 있으면 그 절차를 우선한다.

## 4. 주행 절차

```mermaid
flowchart TD
    A["장착, 측정값 입력"] --> B["RTK fix 확인"]
    B --> C["정지"]
    C --> D["직진 가감속"]
    D --> E["슬라럼"]
    E --> F["큰 좌우 회전 또는 8자"]
    F --> G{"추정값이 수렴했는가"}
    G -- "아니오" --> D
    G -- "예" --> H["측정값과 비교하여 저장"]
    H --> I["검증 주행"]
```
_그림 3. INS 주행 캘리브레이션의 순서._

| 단계 | 작업 | 이유 | 확인 사항 |
| :---: | --- | --- | :---: |
| 1. 장착 | IMU와 안테나를 차체에 단단히 고정한다 | 주행 중에 움직이면 lever arm이 변한다 | 흔들림이 없음 |
| 2. 입력 | Lever arm과 장착 각도를 측정하여 입력한다. 측정 오차도 함께 입력한다 | 필터는 입력한 값에서 추정을 시작한다 | 축의 방향과 부호 |
| 3. 장소 | 하늘이 트인 평지에서 RTK fix를 확인한다 | GNSS의 오차가 lever arm의 오차보다 작아야 한다 | Fix 상태가 유지됨 |
| 4. 정지 | 차량을 움직이지 않는다 | 각속도의 bias와 차량의 기울기를 구한다 | 승하차와 조향을 하지 않음 |
| 5. 가감속 | 직진으로 출발한 뒤 가속과 제동을 반복한다 | 처음 heading을 정하고 time offset을 구한다 | 출발할 때 회전하지 않음 |
| 6. 슬라럼 | 콘 사이를 좌우로 번갈아 통과한다 | 횡가속도와 yaw rate의 방향을 바꾼다 | 좌우 횟수가 같음 |
| 7. 좌우 회전 | 양쪽 방향으로 크게 회전한다 | Bias와 lever arm을 구한다 | 한쪽으로만 회전하지 않음 |
| 8. 수렴 확인 | 추정값과 표준편차의 변화를 확인한다 | 수렴하기 전의 값은 정확하지 않다 | 더 주행해도 값이 변하지 않음 |
| 9. 저장 | 측정값과 비교한 뒤 설정에 저장한다 | 다음 주행부터 사용한다 | 높이는 측정값을 유지함 |
| 10. 검증 | 전원을 다시 켜고 다른 경로를 주행한다 | 같은 기록으로는 오류를 찾기 어렵다 | 7장의 항목 |

_표 7. 단계별 작업과 확인 사항._

**RTK fix**는 GNSS 수신기가 위치를 cm 수준으로 계산한 상태를 말한다. 자세한 내용은 [GNSS 측위 단계별 정확도와 RTK 구성]({% post_url 2026-12-26-sensor-08-gnss-rtk %})에서 다룬다.

2단계에서 측정 오차를 실제보다 작게 입력하지 않는다. 필터가 입력한 값을 지나치게 신뢰하여 수정하지 않기 때문이다. OxTS 매뉴얼도 정확도를 실제보다 나쁘게 입력하는 편이 좋게 입력하는 것보다 낫다고 안내한다.

5단계에서 회전하면서 출발하면 이동 방향과 차량의 방향이 달라 처음 heading이 틀린다. OxTS 매뉴얼도 이 경우를 주의 사항으로 설명한다.

6단계는 통제된 장소에서 낮은 속도로 시작한다. 무게중심이 높은 차량은 횡가속도가 크면 전복될 수 있으므로 차량의 한계를 먼저 확인한다.

## 5. 적용 예

### 5.1 회전량에 따른 추정 결과

우한대 i2Nav 그룹이 공개한 차량 주행 기록으로 회전의 효과를 확인했다. ADIS16465 IMU와 RTK 위치를 기록한 27분 길이의 데이터다. **일반 주행 기록이며 슬라럼은 포함되어 있지 않다.**

기록을 60초씩 26개 구간으로 나누고 구간마다 필터를 새로 시작했다. Heading은 3° 틀린 값에서, lever arm은 0에서 시작했다. 60초 뒤의 추정값을 기준값과 비교한 결과는 다음과 같다.

| 60초 동안 회전한 각도 | 구간 수 | Heading 차이 [°] | Heading 표준편차 [°] | Lever arm 차이 [cm] |
| :---: | :---: | :---: | :---: | :---: |
| 11° 이하 | 3 | 0.72 | 0.16 | 15.4 |
| 68~107° | 20 | 0.49 | 0.13 | 3.9 |
| 176~181° | 3 | 0.15 | 0.09 | 2.6 |

_표 8. 회전한 각도에 따른 추정 결과. 차이는 구간별 절댓값의 평균이다. Heading의 기준값은 전체 기록을 한 번에 처리한 결과이고, lever arm의 기준값은 데이터셋 문서의 값이며 수평 거리로 비교했다._

- **회전의 효과**: 많이 회전한 구간일수록 차이가 작다. 거의 직진한 구간에서는 lever arm이 15 cm 틀렸다. 이 값을 저장하면 직접 측정한 값보다 나빠질 수 있다.
- **표준편차의 한계**: Heading의 실제 차이는 필터가 계산한 표준편차의 약 2~5배다. 필터는 모델에 포함되지 않은 오차를 알지 못한다. 그러므로 표준편차가 작다는 이유만으로 추정값을 저장하지 않는다.

### 5.2 회전 구간에서 구한 장착 yaw

장착 yaw는 차량이 직진할 때 IMU에서 본 이동 방향으로 구한다. 이 방법은 차량이 옆으로 미끄러지지 않고 전방으로만 이동한다고 가정한다. 회전할 때는 이 가정이 두 가지 이유로 맞지 않는다.

- **IMU의 위치**: 뒷차축보다 앞에 있는 점은 회전할 때 옆으로도 이동한다.
- **타이어의 slip angle**: 타이어는 옆으로 조금 미끄러지면서 횡력을 만든다. 바퀴의 방향과 실제 이동 방향 사이의 각도가 slip angle이며, 횡가속도가 클수록 커진다.

같은 기록에서 IMU의 전방 축과 이동 방향 사이의 각도를 계산했다.

| 구간 | 각도의 평균 [°] | IMU 위치의 영향을 제외한 평균 [°] |
| :---: | :---: | :---: |
| 직진 | 1.22 | 1.22 |
| 오른쪽 회전 | 1.86 | 1.06 |
| 왼쪽 회전 | 0.34 | 1.46 |

_표 9. 주행 구간에 따른 이동 방향의 각도. 속도 5 m/s 이상에서 yaw rate가 0.5°/s 미만이면 직진, 5°/s를 초과하면 회전으로 구분했다. 데이터셋의 기준 궤적으로 계산했으므로 기준 궤적의 오차도 포함된다._

![횡가속도에 따른 이동 방향의 각도](/assets/img/calib-19-ins-slalom/travel-direction.svg){: width="720" }
_그림 4. 횡가속도에 따른 이동 방향의 각도. 점은 0.5 m/s² 간격의 평균이고 막대는 표준편차다. 표 9와 같은 기록이다._

직진 구간의 1.22°가 장착 yaw에 해당한다. 회전 구간의 값은 이와 0.6~0.9° 다르다. IMU 위치의 영향을 제외해도 약 0.2°의 차이가 남고, 그 방향은 좌회전과 우회전에서 반대다. 타이어의 slip angle에서 예상되는 방향과 일치한다. 이 기록의 횡가속도는 대부분 2 m/s² 이하이므로, 횡가속도가 더 큰 슬라럼에서는 차이가 커질 수 있다.

따라서 **장착 yaw는 슬라럼이 아니라 직진 구간에서 구한다.** INS에 옆 방향 속도를 0으로 가정하는 설정이 있으면, 횡가속도가 큰 슬라럼에서는 그 설정의 영향도 확인한다. Hwang 등(2021)도 이 가정에 의존하는 장착 각도 추정은 고속 주행에서 한계가 있다고 보고했다.

## 6. 계산 코드

다음 코드는 표 4의 표준편차를 계산한다. 표준편차는 주행 경로와 센서의 noise만으로 계산할 수 있으므로 실제 측정값이 필요 없다. 계획한 주행으로 필요한 값을 구할 수 있는지 미리 확인할 때 사용한다.

계산 순서는 다음과 같다. 먼저 상태 19개의 처음 표준편차로 공분산 행렬을 만든다. 공분산 행렬은 각 값의 불확실한 정도와 값 사이의 관계를 나타내는 행렬이다. 그다음 0.02초마다 IMU의 오차가 커지는 정도를 더하고, 0.2초마다 GNSS의 위치로 불확실한 정도를 줄인다.

```python
from __future__ import annotations

from collections.abc import Callable

import numpy as np

Motion = Callable[[float], tuple[float, float, float]]  # 시각 → 속력, 전진 가속도, yaw rate

DT = 0.02  # 계산 간격 [s]
STEPS = 3000  # 60초
GNSS_EVERY = 10  # 5 Hz
GNSS_SIGMA = 0.01  # [m]
GRAVITY = 9.81
SPEED = 10.0  # [m/s]
ACCEL = 2.5  # 가감속과 원 선회의 가속도 [m/s^2]
ACCEL_RATE = 2.0 * np.pi / 8.0  # 가감속 주기 8초
TURN = ACCEL / SPEED  # 원 선회의 yaw rate [rad/s]
CIRCLE = 2.0 * np.pi / TURN  # 한 바퀴에 걸리는 시간 [s]
WAVE = 2.0 * np.pi / 40.0  # 슬라럼 파장 40 m
SWAY = 1.0  # 슬라럼 진폭 [m]
LEVER = np.array([1.0, 0.0, -1.0])  # 전방 1 m, 위쪽 1 m
# 위치, 속도, 자세, gyro bias, 가속도계 bias, lever arm, time offset의 초기 표준편차
SIGMA = np.array(
    [1.0] * 3 + [0.1] * 3 + [np.radians(0.5)] * 2 + [np.radians(3.0)]
    + [np.radians(25.0) / 3600.0] * 3 + [0.02] * 3 + [0.1] * 3 + [0.01]
)
NOISE = np.array([0.0] * 3 + [0.1 / 60.0] * 3 + [np.radians(0.1) / 60.0] * 3 + [0.0] * 10)


def stop(_: float) -> tuple[float, float, float]:
    return 0.0, 0.0, 0.0


def straight(_: float) -> tuple[float, float, float]:
    return SPEED, 0.0, 0.0


def brake(t: float) -> tuple[float, float, float]:
    phase = ACCEL_RATE * t
    return SPEED + ACCEL / ACCEL_RATE * np.sin(phase), ACCEL * np.cos(phase), 0.0


def circle(_: float) -> tuple[float, float, float]:
    return SPEED, 0.0, TURN


def eight(t: float) -> tuple[float, float, float]:
    return SPEED, 0.0, TURN if (t % (2.0 * CIRCLE)) < CIRCLE else -TURN


def slalom(t: float) -> tuple[float, float, float]:
    return SPEED, 0.0, SWAY * WAVE**2 * SPEED * np.cos(WAVE * SPEED * t)


def combined(t: float) -> tuple[float, float, float]:
    if t < 20.0:
        return brake(t)
    if t < 40.0:
        return slalom(t)
    return SPEED, 0.0, TURN if t < 50.0 else -TURN


def skew(v: np.ndarray) -> np.ndarray:
    return np.array([[0.0, -v[2], v[1]], [v[2], 0.0, -v[0]], [-v[1], v[0], 0.0]])


def covariance(motion: Motion) -> np.ndarray:
    """주행이 끝났을 때 각 상태의 표준편차를 구한다."""
    p = np.diag(SIGMA**2)
    q = np.diag(NOISE**2 * DT)
    yaw = 0.0
    for step in range(STEPS):
        speed, accel, rate = motion(step * DT)
        c, s = np.cos(yaw), np.sin(yaw)
        rot = np.array([[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]])
        if step % GNSS_EVERY == 0:
            omega = np.array([0.0, 0.0, rate])
            h = np.zeros((3, 19))
            h[:, 0:3] = np.eye(3)
            h[:, 6:9] = -skew(rot @ LEVER)
            h[:, 15:18] = rot
            h[:, 18] = -rot @ (np.array([speed, 0.0, 0.0]) + np.cross(omega, LEVER))
            gain = p @ h.T @ np.linalg.inv(h @ p @ h.T + GNSS_SIGMA**2 * np.eye(3))
            p = p - gain @ h @ p
        force = np.array([accel, speed * rate, -GRAVITY])  # 가속도계가 측정하는 값
        f = np.eye(19)
        f[0:3, 3:6] = np.eye(3) * DT
        f[3:6, 6:9] = -skew(rot @ force) * DT
        f[3:6, 12:15] = -rot * DT
        f[6:9, 9:12] = -rot * DT
        p = f @ p @ f.T + q
        p = 0.5 * (p + p.T)
        yaw += rate * DT
    return np.sqrt(np.diag(p))


if __name__ == "__main__":
    print("motion    yaw[deg] bgz[deg/h] bax[mm/s2] bay[mm/s2] lx[cm] ly[cm] lz[cm] td[ms]")
    for name, motion in (
        ("stop", stop), ("straight", straight), ("brake", brake), ("circle", circle),
        ("eight", eight), ("slalom", slalom), ("combined", combined),
    ):
        x = covariance(motion)
        print(
            f"{name:9s} {np.degrees(x[8]):8.2f} {np.degrees(x[11]) * 3600.0:10.1f}"
            f" {x[12] * 1e3:10.1f} {x[13] * 1e3:10.1f}"
            f" {x[15] * 1e2:6.1f} {x[16] * 1e2:6.1f} {x[17] * 1e2:6.1f} {x[18] * 1e3:6.1f}"
        )
```

{% raw %}
```cpp
#include <Eigen/Dense>

#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <string_view>

namespace observability {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t kPi{3.14159265358979323846};
constexpr float64_t kRadPerDeg{kPi / 180.0};
constexpr float64_t kDt{0.02};               // 계산 간격 [s]
constexpr std::int32_t kSteps{3000};         // 60초
constexpr std::int32_t kGnssEvery{10};       // 5 Hz
constexpr float64_t kGnssSigma{0.01};        // [m]
constexpr float64_t kGravity{9.81};          // [m/s^2]
constexpr float64_t kSpeed{10.0};            // [m/s]
constexpr float64_t kAccel{2.5};             // 가감속과 원 선회의 가속도 [m/s^2]
constexpr float64_t kAccelRate{2.0 * kPi / 8.0};  // 가감속 주기 8초
constexpr float64_t kTurn{kAccel / kSpeed};       // 원 선회의 yaw rate [rad/s]
constexpr float64_t kCircle{2.0 * kPi / kTurn};   // 한 바퀴에 걸리는 시간 [s]
constexpr float64_t kWave{2.0 * kPi / 40.0};      // 슬라럼 파장 40 m
constexpr float64_t kSway{1.0};                   // 슬라럼 진폭 [m]

struct Motion {
  float64_t speed{0.0};
  float64_t accel{0.0};
  float64_t rate{0.0};
};

using Profile = Motion (*)(float64_t);
using State = Eigen::Matrix<float64_t, 19, 1>;
using Square = Eigen::Matrix<float64_t, 19, 19>;
using Wide = Eigen::Matrix<float64_t, 3, 19>;
using Tall = Eigen::Matrix<float64_t, 19, 3>;

[[nodiscard]] inline Motion stop(const float64_t /*time*/) { return Motion{}; }

[[nodiscard]] inline Motion straight(const float64_t /*time*/) { return Motion{kSpeed, 0.0, 0.0}; }

[[nodiscard]] inline Motion brake(const float64_t time) {
  const float64_t phase{kAccelRate * time};
  return Motion{kSpeed + ((kAccel / kAccelRate) * std::sin(phase)), kAccel * std::cos(phase), 0.0};
}

[[nodiscard]] inline Motion circle(const float64_t /*time*/) { return Motion{kSpeed, 0.0, kTurn}; }

[[nodiscard]] inline Motion eight(const float64_t time) {
  const bool first{std::fmod(time, 2.0 * kCircle) < kCircle};
  return Motion{kSpeed, 0.0, first ? kTurn : -kTurn};
}

[[nodiscard]] inline Motion slalom(const float64_t time) {
  const float64_t peak{kSway * kWave * kWave * kSpeed};
  return Motion{kSpeed, 0.0, peak * std::cos(kWave * kSpeed * time)};
}

[[nodiscard]] inline Motion combined(const float64_t time) {
  Motion motion{kSpeed, 0.0, (time < 50.0) ? kTurn : -kTurn};
  if (time < 20.0) {
    motion = brake(time);
  } else if (time < 40.0) {
    motion = slalom(time);
  } else {
    // 40초 이후는 초기값으로 정한 좌우 선회다.
  }
  return motion;
}

[[nodiscard]] inline Eigen::Matrix3d skew(const Eigen::Vector3d& v) {
  Eigen::Matrix3d out{Eigen::Matrix3d::Zero()};
  out(0, 1) = -v(2);
  out(0, 2) = v(1);
  out(1, 0) = v(2);
  out(1, 2) = -v(0);
  out(2, 0) = -v(1);
  out(2, 1) = v(0);
  return out;
}

// 위치, 속도, 자세, gyro bias, 가속도계 bias, lever arm, time offset의 초기 표준편차
[[nodiscard]] inline State initial_sigma() {
  State sigma{State::Zero()};
  sigma.segment<3>(0) = Eigen::Vector3d::Constant(1.0);
  sigma.segment<3>(3) = Eigen::Vector3d::Constant(0.1);
  sigma.segment<2>(6) = Eigen::Vector2d::Constant(0.5 * kRadPerDeg);
  sigma(8) = 3.0 * kRadPerDeg;
  sigma.segment<3>(9) = Eigen::Vector3d::Constant((25.0 * kRadPerDeg) / 3600.0);
  sigma.segment<3>(12) = Eigen::Vector3d::Constant(0.02);
  sigma.segment<3>(15) = Eigen::Vector3d::Constant(0.1);
  sigma(18) = 0.01;
  return sigma;
}

// 주행이 끝났을 때 각 상태의 표준편차를 구한다.
[[nodiscard]] inline State covariance(const Profile profile) {
  const Eigen::Vector3d lever{1.0, 0.0, -1.0};  // 전방 1 m, 위쪽 1 m
  const Eigen::Matrix3d eye{Eigen::Matrix3d::Identity()};
  State noise{State::Zero()};
  noise.segment<3>(3) = Eigen::Vector3d::Constant(0.1 / 60.0);
  noise.segment<3>(6) = Eigen::Vector3d::Constant((0.1 * kRadPerDeg) / 60.0);
  const Square q{(noise.cwiseAbs2() * kDt).asDiagonal()};
  Square p{initial_sigma().cwiseAbs2().asDiagonal()};
  float64_t yaw{0.0};
  for (std::int32_t step{0}; step < kSteps; ++step) {
    const Motion motion{profile(static_cast<float64_t>(step) * kDt)};
    const Eigen::Matrix3d rot{
        Eigen::AngleAxisd{yaw, Eigen::Vector3d::UnitZ()}.toRotationMatrix()};
    if ((step % kGnssEvery) == 0) {
      const Eigen::Vector3d omega{0.0, 0.0, motion.rate};
      const Eigen::Vector3d velocity{motion.speed, 0.0, 0.0};
      Wide h{Wide::Zero()};
      h.block<3, 3>(0, 0) = eye;
      h.block<3, 3>(0, 6) = -skew(rot * lever);
      h.block<3, 3>(0, 15) = rot;
      h.block<3, 1>(0, 18) = -(rot * (velocity + omega.cross(lever)));
      const Eigen::Matrix3d s{(h * p * h.transpose()) + (kGnssSigma * kGnssSigma * eye)};
      const Tall gain{p * h.transpose() * s.inverse()};
      p -= (gain * h * p).eval();
    }
    // 가속도계가 측정하는 값
    const Eigen::Vector3d force{motion.accel, motion.speed * motion.rate, -kGravity};
    Square f{Square::Identity()};
    f.block<3, 3>(0, 3) = eye * kDt;
    f.block<3, 3>(3, 6) = -skew(rot * force) * kDt;
    f.block<3, 3>(3, 12) = -rot * kDt;
    f.block<3, 3>(6, 9) = -rot * kDt;
    const Square next{(f * p * f.transpose()) + q};
    p = 0.5 * (next + next.transpose());
    yaw += motion.rate * kDt;
  }
  return p.diagonal().cwiseSqrt();
}

struct Case {
  std::string_view name{};
  Profile profile{nullptr};
};

inline void report(const Case& item) {
  const State x{covariance(item.profile)};
  std::cout << std::left << std::setw(9) << item.name << std::right << std::fixed
            << std::setprecision(2) << ' ' << std::setw(8) << (x(8) / kRadPerDeg)
            << std::setprecision(1) << ' ' << std::setw(10) << ((x(11) / kRadPerDeg) * 3600.0)
            << ' ' << std::setw(10) << (x(12) * 1.0e3) << ' ' << std::setw(10) << (x(13) * 1.0e3)
            << ' ' << std::setw(6) << (x(15) * 1.0e2) << ' ' << std::setw(6) << (x(16) * 1.0e2)
            << ' ' << std::setw(6) << (x(17) * 1.0e2) << ' ' << std::setw(6) << (x(18) * 1.0e3)
            << '\n';
}

}  // namespace observability

std::int32_t main() {
  std::int32_t status{0};
  try {
    const std::array<observability::Case, 7U> cases{{
        {"stop", &observability::stop},
        {"straight", &observability::straight},
        {"brake", &observability::brake},
        {"circle", &observability::circle},
        {"eight", &observability::eight},
        {"slalom", &observability::slalom},
        {"combined", &observability::combined},
    }};
    std::cout << "motion    yaw[deg] bgz[deg/h] bax[mm/s2] bay[mm/s2]"
              << " lx[cm] ly[cm] lz[cm] td[ms]\n";
    for (const observability::Case& item : cases) {
      observability::report(item);
    }
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

두 프로그램의 출력은 같다.

```text
motion    yaw[deg] bgz[deg/h] bax[mm/s2] bay[mm/s2] lx[cm] ly[cm] lz[cm] td[ms]
stop          3.02       25.0       19.5       19.5   10.0   10.0   10.0   10.0
straight      3.02       25.0       19.5       19.5   10.0   10.0   10.0   10.0
brake         0.03        3.2        2.4       19.5   10.0   10.0   10.0    0.3
circle        0.50        1.8       19.8        7.2    9.7    9.3   10.0    9.7
eight         0.02        2.4        0.6        0.5    5.2    0.6   10.0    5.2
slalom        0.09        9.2       19.4        7.5    3.2    0.6   10.0    3.0
combined      0.02        2.7        0.8        0.8    0.8    0.6   10.0    0.6
```

`stop`은 정지, `brake`는 직진 가감속, `eight`는 8자, `combined`는 세 주행의 조합이다. `yaw`는 heading, `bgz`는 yaw 방향의 각속도 bias, `bax`와 `bay`는 가속도계의 전후와 좌우 bias다. `lx`, `ly`, `lz`는 lever arm, `td`는 time offset이다. 정지 상태임을 이용하여 각속도를 평균하는 처리는 포함하지 않았으므로 `stop`의 bias는 줄지 않는다.

실제 주행에는 scale factor와 slip angle처럼 계산에 포함하지 않은 오차가 있다. 그러므로 이 결과는 주행 방법을 비교하는 데 사용하고, 실제로 얻을 정확도로 해석하지 않는다.

## 7. 검증

### 7.1 검증 방법

- **반복 주행**: 같은 절차를 두세 번 반복하여 추정값을 비교한다. 반복할 때마다 값이 달라지는 정도가 실제 오차를 판단하는 기준이 된다.
- **측정값과의 비교**: 추정한 lever arm을 직접 측정한 값과 비교한다. 전후 성분만 다르면 time offset을 확인한다.
- **왕복 주행**: 같은 직선을 양쪽 방향으로 주행한다. Lever arm의 좌우 성분이 틀리면 두 경로의 위치가 오차의 두 배만큼 어긋난다.
- **다른 기록에 적용**: 저장한 값으로 다른 주행 기록을 처리한다. 필터의 예측 위치와 GNSS 위치의 차이가 이전보다 줄었는지 확인한다.

### 7.2 흔한 오류

| 오류 | 결과 | 해결 방법 |
| :---: | --- | --- |
| 회전하면서 출발함 | 처음 heading이 틀린다 | 직선에서 출발한다 |
| 일정한 속도의 슬라럼만 수행함 | 전후 lever arm과 time offset이 틀린다 | 가감속을 추가한다 |
| 한쪽 방향으로만 회전함 | 여러 값이 서로 구분되지 않는다 | 좌우로 같은 양을 회전한다 |
| 회전 구간에서 장착 yaw를 구함 | 이동 방향의 차이만큼 틀린다 | 직진 구간만 사용한다 |
| 표준편차만 확인하고 저장함 | 다음 주행에서 값이 달라진다 | 반복 주행으로 확인한다 |

_표 10. 주행 캘리브레이션에서 흔한 오류._

## 정리

- INS의 주행 캘리브레이션은 heading, bias, lever arm, 장착 yaw, time offset을 구하는 작업이다.
- 슬라럼은 횡가속도와 yaw rate의 방향을 반복해서 바꾸므로 heading과 lever arm의 좌우 성분을 구할 수 있다.
- 슬라럼에 가감속과 큰 좌우 회전을 추가해야 전후 lever arm, time offset, bias까지 구할 수 있다.
- Lever arm의 높이는 평지 주행으로 구할 수 없으므로 직접 측정한다.
- 장착 yaw는 직진 구간에서 구한다.
- 필터의 표준편차만으로 판단하지 않고, 반복 주행과 측정값으로 확인한다.

## 참고 자료

- OxTS, "RT v2 User Manual." <https://www.oxts.com/software/navsuite/documentation/manuals/RTv2_manual.pdf>
- NovAtel, OEM7 문서, "System start-up and alignment techniques." <https://docs.novatel.com/OEM7/Content/SPAN_Operation/Startup_Alignment_Techniques.htm>
- NovAtel, "APN-080: SPAN Data Collection Recommendations." <https://docs.novatel.com/Waypoint/Content/AppNotes/SPAN_Data_Recommendations.htm>
- SBG Systems, "INS Warm-up and Alignment Status." <https://support.sbg-systems.com/sc/kb/latest/inertial-sensors-operation/ins-warm-up-and-alignment-status>
- SBG Systems, "Land applications." <https://support.sbg-systems.com/sc/el/latest/operating-handbooks/land-applications>
- M. K. Lee, S. Hong, M. H. Lee, S. H. Kwon, H. H. Chun, "Observability Analysis of Alignment Errors in GPS/INS," Journal of Mechanical Science and Technology, vol. 19, no. 6, pp. 1253-1267, 2005. <https://koreascience.kr/article/JAKO200502637244580.page>
- Y. Hwang, Y. Jeong, I. S. Kweon, S. Choi, "Online Misalignment Estimation of Strapdown Navigation for Land Vehicle under Dynamic Condition," International Journal of Automotive Technology, 2021. <https://acl.kaist.ac.kr/wp-content/uploads/2021/10/2021IJAT_HYJ.pdf>
- i2Nav, Wuhan University, awesome-gins-datasets. <https://github.com/i2Nav-WHU/awesome-gins-datasets>
- H. Tang, T. Zhang, X. Niu, J. Fan, J. Liu, "Impact of the Earth Rotation Compensation on MEMS-IMU Preintegration of Factor Graph Optimization," IEEE Sensors Journal, 2022.

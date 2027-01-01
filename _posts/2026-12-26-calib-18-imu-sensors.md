---
title: "IMU와 GNSS·카메라·LiDAR의 캘리브레이션 방법과 절차"
description: "IMU와 GNSS 안테나, 카메라, LiDAR, 레이더, wheel odometry 사이의 위치, 회전, time offset을 구하는 방법의 장단점과 순서를 정리한다. GNSS lever arm의 식과 관측성, 공개 주행 기록에서 lever arm을 추정한 결과, Python·C++ 코드 포함."
date: 2026-12-26 21:30:00 +0900
categories: [센서, 센서 퓨전]
tags: [calibration, extrinsic, imu, gnss, lever-arm, camera, lidar, radar, time-offset, observability]
series: calib
series_order: 18
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: IMU와 다른 센서 사이의 위치, 회전, time offset을 구하는 방법과 절차를 설명한다.
> - **대상**: GNSS, 카메라, LiDAR 등을 IMU와 융합하는 차량이나 로봇을 준비하는 사람
> - **다루는 내용**
>   1. **권장 방법**: 센서별, 성분별로 권장하는 방법과 이유
>   2. **구하는 값과 영향**: 센서마다 구하는 값과 그 값이 틀렸을 때의 오차
>   3. **방법 비교**: 측량, target, hand-eye, batch 최적화, 필터 추정의 장단점
>   4. **움직임과 관측성**: 어떤 움직임이 있어야 어떤 값이 정해지는지
>   5. **GNSS lever arm**: 식, 공개 주행 기록에서 추정한 결과, RTK와 dual antenna가 필요한 경우
>   6. **순서와 검증**: 단계별 작업, 검증 방법, 흔한 오류
> - **기준 자료**: i2Nav의 공개 GNSS/IMU 데이터, OpenVINS와 iKalibr 논문, NovAtel 문서
{: .prompt-summary }

센서 융합은 여러 센서가 같은 물체의 움직임을 측정한다는 사실을 이용한다. 그런데 센서는 서로 다른 위치에 다른 방향으로 장착되고, 측정 시각도 조금씩 다르다. 이 차이를 보정하지 않으면 필터는 장착 위치의 차이를 실제 움직임이나 IMU의 bias로 잘못 해석한다.

IMU는 다른 센서보다 빠른 주기로 끊김 없이 움직임을 측정하므로 보통 기준으로 삼는다. 이 글에서는 IMU를 기준으로 다른 센서의 위치와 회전(extrinsic), 측정 시각의 차이(time offset)를 구한다. IMU 자체의 bias와 scale factor는 [IMU 캘리브레이션 방법과 절차]({% post_url 2026-12-26-sensor-07-imu %})에서 다룬다.

## 1. 권장 방법

**움직여서 잘 정해지는 값은 데이터로 추정하고, 그렇지 않은 값은 직접 측정해 고정한다. 카메라와 LiDAR는 차량에 장착하기 전에 IMU와 함께 세 축으로 움직여 캘리브레이션한다. GNSS 안테나까지의 거리는 측량으로 구하고, 주행 기록에서 추정한 값으로 확인한다.**

### 1.1 센서별 권장

| 센서 | 권장 방법 | 이유 |
| :---: | :---: | --- |
| GNSS 안테나 | 측량, 주행 기록으로 확인 | 거리는 mm~cm 단위로 직접 측정할 수 있다. 평면 주행만으로는 높이 차이를 정확히 추정할 수 없다(5장) |
| Dual antenna | 안테나 위치의 측량, 주행 기록으로 각도 추정 | 안테나 간격이 짧으면 위치를 조금만 잘못 측정해도 heading이 크게 틀어진다 |
| 카메라 | Target 기반 batch 최적화 | Target의 크기를 알고 있어 거리의 기준이 분명하다 |
| LiDAR | Target 없는 batch 최적화 | LiDAR가 거리를 직접 측정하므로 주변 구조물만으로 움직임을 구할 수 있다 |
| 레이더 | 도면을 초기값으로 한 최적화 | 측정 noise가 커서 카메라나 LiDAR보다 결과의 흩어짐이 크다(표 6) |
| Wheel odometry, 차체 | 직진과 회전이 섞인 주행 | 차량이 옆으로 미끄러지지 않는다는 조건을 기준으로 쓴다 |

_표 1. 센서별로 권장하는 캘리브레이션 방법._

### 1.2 차량에 이미 장착한 경우

차량에 고정된 센서는 손으로 돌릴 수 없고, 차량은 대부분 평면 위에서 yaw 방향으로만 회전한다. 이때는 여섯 성분을 한 번에 추정하지 말고 성분마다 다른 방법을 쓴다.

| 성분 | 권장 | 이유 |
| :---: | :---: | --- |
| 전후, 좌우 위치 | 측량 또는 회전이 많은 주행 | 차량이 yaw 방향으로 회전하면 두 성분이 측정값에 나타난다 |
| 높이 | 측량이나 도면으로 고정 | 평면 주행에서는 값이 달라져도 측정값이 변하지 않는다 |
| Roll, pitch | 중력 방향, 지면의 법선 | 정지 상태에서 구할 수 있다 |
| Yaw | 직진과 회전이 섞인 주행 | 두 센서가 측정한 진행 방향을 비교한다 |
| Time offset | 회전 속도가 변하는 주행 | 각속도가 변해야 시각의 차이가 드러난다 |

_표 2. 차량에 고정된 센서의 성분별 권장 방법._

## 2. 구하는 값과 영향

### 2.1 센서별로 구하는 값

IMU와 다른 센서를 비교하려면 두 센서가 공통으로 나타내는 물리량이 있어야 한다. 예를 들어 카메라는 각속도를 직접 측정하지 않지만, 연속한 영상에서 구한 회전을 gyro의 적분값과 비교할 수 있다. 센서마다 비교할 수 있는 물리량이 달라서 구할 수 있는 값도 다르다.

| 센서 | IMU와 비교하는 물리량 | 위치 | 회전 | 함께 구하는 값 |
| :---: | :---: | :---: | :---: | :---: |
| GNSS 안테나 1개 | 안테나의 위치와 속도 | 3 | – | Time offset |
| Dual antenna | 두 안테나를 잇는 방향 | – | 2 | – |
| 카메라 | 특징점의 영상 좌표 | 3 | 3 | Time offset, rolling shutter의 readout time |
| LiDAR | 주변 구조물까지의 거리 | 3 | 3 | Time offset |
| 레이더 | 정지한 물체의 Doppler 속도 | 3 | 3 | Time offset |
| Wheel odometry | 바퀴의 속도와 yaw rate | 3 | 3 | Time offset, 바퀴 반지름, 윤거 |

_표 3. 센서별로 IMU와 비교하는 물리량과 구하는 값. 숫자는 구하는 DoF다._

GNSS 안테나는 한 점의 위치만 측정하므로 안테나의 회전은 구할 필요가 없다. 안테나가 두 개이면 두 점을 잇는 방향을 알 수 있지만, 그 선을 축으로 한 회전은 알 수 없어 2 DoF다.

레이더와 바퀴는 위치 대신 속도를 비교한다. IMU에서 센서까지의 벡터를 $$\mathbf l$$, IMU 좌표로 나타낸 IMU의 속도와 각속도를 $$\mathbf v$$, $$\boldsymbol\omega$$라 하면 센서가 있는 위치의 속도는 $$\mathbf v+\boldsymbol\omega\times\mathbf l$$이다. 정지한 물체를 향한 단위 벡터를 레이더 좌표에서 $$\mathbf u$$라 하면, 레이더가 측정하는 Doppler 속도 $$v_r$$과 바퀴가 측정하는 전진 속도 $$v_w$$는 다음 식을 만족한다.

$$
\begin{aligned}
v_r&=-\mathbf u^\top\mathbf R_r^\top\left(\mathbf v+\boldsymbol\omega\times\mathbf l_r\right)\\[1ex]
\mathbf v+\boldsymbol\omega\times\mathbf l_w&=\mathbf R_w\begin{bmatrix}v_w\\0\\0\end{bmatrix}
\end{aligned}
$$

$$\mathbf R_r$$과 $$\mathbf R_w$$는 레이더와 차체의 좌표를 IMU 좌표로 옮기는 회전이다. 두 번째 식에서 0인 두 성분은 바퀴가 옆이나 위로 움직이지 않는다는 조건이다. 두 식 모두 $$\boldsymbol\omega$$가 0이면 $$\mathbf l$$이 사라진다. 그래서 직진만 하면 회전은 구할 수 있어도 위치는 구할 수 없다.

### 2.2 값이 틀렸을 때의 오차

캘리브레이션에 필요한 정확도는 각 오차가 결과를 얼마나 바꾸는지에서 정한다. 세 가지 오차는 서로 다른 조건에서 커지므로, 오차가 언제 커지는지 보면 원인도 구분할 수 있다.

| 틀린 값 | 생기는 오차 | 커지는 조건 | 계산 예 |
| :---: | :---: | :---: | :---: |
| 위치 $$\delta l$$ | $$\delta l$$ | 거리와 속도에 관계없이 일정 | 10 cm 틀리면 10 cm |
| 회전 $$\delta\theta$$ | $$d\,\delta\theta$$ | 물체까지의 거리 $$d$$ | 1°, 50 m에서 0.87 m |
| Time offset $$\delta t$$ | $$v\,\delta t$$ | 차량의 속도 $$v$$ | 10 ms, 20 m/s에서 0.20 m |
| | $$d\,\omega\,\delta t$$ | 거리 $$d$$와 각속도 $$\omega$$ | 10 ms, 30°/s, 50 m에서 0.26 m |

_표 4. 캘리브레이션 오차가 위치에 만드는 오차. 식에 값을 넣은 계산이다._

## 3. 방법 비교

### 3.1 방법별 장단점

방법은 크게 직접 측정하는 방법과 움직인 데이터에서 추정하는 방법으로 나뉜다. 추정하는 방법은 다시 데이터를 모두 모은 뒤 한 번에 푸는 batch 방법과, 사용하면서 계속 고쳐 나가는 필터 방법으로 나뉜다.

| 방법 | 필요한 것 | 장점 | 단점 | 적합한 경우 |
| :---: | :---: | --- | --- | :---: |
| 측량, 도면 | 측정 도구, 센서 도면 | 움직임이 없어도 모든 위치 성분을 구한다 | 작은 하우징에서는 각도를 정확히 측정하기 어렵다. Time offset은 구할 수 없다 | GNSS lever arm, 높이 |
| Hand-eye | 센서별로 구한 상대 회전 | 식이 간단하고 초기값이 필요 없다 | 센서마다 궤적을 먼저 구해야 하고, 그 궤적의 오차가 결과에 들어간다 | 회전의 초기값 |
| Target 기반 batch | 크기를 아는 target | 거리의 기준이 분명하고 반복성이 좋다 | Target을 제작하고, 센서를 손으로 움직일 수 있어야 한다 | 카메라 |
| Target 없는 batch | 특징이 많은 주변 환경 | Target이 없어도 되고, 여러 센서를 한 번에 구한다 | 환경에 따라 정확도가 달라지고 초기값의 영향을 받는다 | LiDAR, 여러 센서 |
| 온라인 필터 추정 | 융합 필터의 추가 상태 | 사용 중에 변하는 값을 따라간다 | 움직임이 부족하면 틀린 값으로 변해 가고, 필터의 다른 상태까지 나빠진다 | Time offset, 작은 변화의 보정 |

_표 5. IMU와 다른 센서의 캘리브레이션 방법 비교._

**Hand-eye.** 두 센서가 한 몸으로 움직이면 같은 시간 동안 회전한 각도가 같고, 회전축의 방향만 좌표계에 따라 다르게 보인다. IMU에서 구한 회전 벡터를 $$\boldsymbol\alpha$$, 다른 센서에서 구한 회전 벡터를 $$\boldsymbol\beta$$라 하면 $$\boldsymbol\alpha=\mathbf R\,\boldsymbol\beta$$이고, 여러 쌍을 모아 회전 $$\mathbf R$$을 구한다.

**Batch 최적화.** 센서마다 측정 시각이 다르므로, 궤적을 시간에 대한 매끄러운 곡선(spline)으로 나타낸다. 곡선이 있으면 어느 시각의 위치, 속도, 가속도도 계산할 수 있어서 측정 시각이 다른 센서를 한 식에서 비교할 수 있고, time offset도 미지수로 넣을 수 있다. 카메라에는 Kalibr가 널리 쓰인다.

**온라인 필터 추정.** EKF 같은 융합 필터에 extrinsic과 time offset을 상태로 추가한다. 주행하면서 추정값이 갱신되므로 별도의 작업이 필요 없다. 대신 필터는 정보가 없는 성분에도 값을 내놓는다. 어떤 성분을 추정하고 어떤 성분을 고정할지는 4장의 표로 정한다.

### 3.2 논문에서 보고한 반복성

iKalibr는 target 없이 IMU와 여러 센서를 한 번에 캘리브레이션하는 batch 방법이다. 표 6은 IMU 2개, 레이더 2개, LiDAR 2개, 카메라 2개를 함께 캘리브레이션했을 때 결과가 흩어진 정도로, 같은 장치에서 센서 종류에 따른 차이를 보여 준다.

| 센서 | 위치 [cm] | 회전 [°] | Time offset [ms] |
| :---: | :---: | :---: | :---: |
| 두 번째 IMU | 0.04~0.06 | 0.01~0.15 | 0.27 |
| LiDAR-0 | 0.09~0.58 | 0.03~0.14 | 0.03 |
| Cam-0 | 0.21~0.29 | 0.01~0.14 | 0.33 |
| Rad-0 | 0.71~1.59 | 0.28~1.13 | 1.18 |

_표 6. iKalibr의 센서별 추정값의 표준편차. 범위는 세 축의 최솟값과 최댓값이다. 출처: Chen 등(2024) Table VIII._

레이더의 표준편차가 다른 센서보다 크다. 논문은 레이더의 측정 noise가 IMU보다 훨씬 크기 때문이라고 설명한다. 카메라에서는 target을 쓰는 Kalibr와도 비교했다. 두 방법의 차이는 위치 약 1 cm, 회전 0.1°, time offset 0.8 ms였고, 위치의 반복성은 Kalibr가 더 좋았다. 논문은 Kalibr가 체커보드에서 정확한 거리 기준을 얻는 반면, target을 쓰지 않는 방법은 IMU의 가속도로 거리를 추정해야 한다는 점을 이유로 들었다.

이 값은 같은 작업을 반복했을 때의 흩어짐이다. 매번 같은 방향으로 틀리는 오차는 표준편차에 나타나지 않으므로 6.2절의 검증이 따로 필요하다.

## 4. 움직임과 관측성

### 4.1 움직임에 따라 정해지는 값

관측성(observability)은 측정값으로 어떤 값을 하나로 정할 수 있는지를 뜻한다. 값을 바꿔도 측정값이 똑같다면 그 값은 관측할 수 없다. 이때도 최적화나 필터는 숫자를 출력하므로, 결과만 보고는 알아차리기 어렵다.

표 7은 IMU와 카메라에 대해 Yang 등(2022)이 정리한 결과다. GNSS lever arm에 대한 열은 5.1절의 식에서 구했다.

| 움직임 | 카메라의 위치 | GNSS lever arm | Time offset |
| :---: | :---: | :---: | :---: |
| 회전 없는 이동 | 세 성분 모두 불가 | 세 성분 모두 불가 | 속도가 변하면 가능 |
| 한 축 회전(평면 주행) | 회전축 방향 불가 | 회전축 방향 불가 | 가능 |
| IMU에서 본 각속도와 속도가 일정 | 회전축 방향 불가 | 회전축 방향 불가 | 불가 |
| 세 축 회전과 변하는 속도 | 가능 | 가능 | 가능 |

_표 7. 움직임에 따라 구할 수 없는 값. 카메라의 회전은 네 경우 모두 구할 수 있다. 출처: Yang 등(2022) Table 3, GNSS 열은 직접 유도._

평면 주행에서 높이를 구할 수 없는 이유는 간단하다. 차량이 수직축 둘레로만 회전하면 높이가 다른 두 점은 항상 똑같이 움직인다. 센서가 10 cm 위에 있는지 20 cm 위에 있는지 측정값으로는 구분할 수 없다.

같은 논문은 의자 위에 카메라와 IMU를 놓고 바닥에서만 움직인 실험도 실었다. 회전축 방향의 위치는 5 cm 넘게 벗어났고, time offset은 기준값에 잘 수렴했다.

### 4.2 Lever arm과 time offset의 혼동

일정한 속도로 직진할 때는 time offset과 전후 방향의 위치도 구분할 수 없다. 센서의 시각이 $$t_d$$만큼 늦게 기록되면, 그 시각에 센서는 이미 $$v\,t_d$$만큼 앞으로 이동해 있다. 측정값에는 센서가 $$v\,t_d$$만큼 뒤에 장착된 것과 똑같이 나타난다. 20 m/s에서 10 ms면 20 cm다.

속도를 바꾸면 두 값이 구분된다. 장착 위치의 차이는 속도와 관계없이 일정하지만, $$v\,t_d$$는 속도에 비례해 변하기 때문이다. 그래서 캘리브레이션용 주행에는 가속, 감속, 정지를 넣는다. 정속 원 선회만 하면 회전이 있어도 차량에서 본 속도와 각속도가 일정하므로 두 값이 구분되지 않는다.

### 4.3 캘리브레이션용 움직임

| 움직임 | 정해지는 값 | 손으로 드는 장치 | 차량 |
| :---: | :---: | :---: | :---: |
| 세 축 회전 | 회전과 위치의 모든 성분 | 가능 | 거의 불가 |
| 좌회전과 우회전 | 전후, 좌우 위치 | 가능 | 가능 |
| 가속과 감속 | Time offset과 전후 위치의 구분 | 가능 | 가능 |
| 경사로, 둔덕 | 높이의 일부 | – | 정보가 적음 |

_표 8. 움직임과 그 움직임으로 정해지는 값._

## 5. GNSS lever arm

### 5.1 안테나의 위치와 속도

GNSS 수신기가 출력하는 위치는 안테나의 위치이고, 관성항법이 계산하는 위치는 IMU의 위치다. IMU에서 안테나까지의 벡터를 lever arm이라고 한다. 차체가 휘지 않으면 lever arm $$\mathbf l$$은 IMU 좌표에서 일정하지만, 지면에서 보면 차량의 방향에 따라 돌아간다.

![차량의 방향에 따라 달라지는 안테나의 상대 위치](/assets/img/calib-18-imu-sensors/lever-arm.svg){: width="720" }
_그림 1. IMU와 GNSS 안테나의 관계를 위에서 본 개념도. Lever arm은 차량에서 보면 일정하지만 지면에서 보면 차량과 함께 회전한다._

IMU의 위치와 속도를 $$\mathbf p$$, $$\mathbf v$$, IMU 좌표를 지면 좌표로 옮기는 회전을 $$\mathbf R$$, IMU 좌표의 각속도를 $$\boldsymbol\omega$$라 하면 안테나의 위치는 다음과 같다. 이 식을 시간으로 미분하고 $$\dot{\mathbf R}=\mathbf R[\boldsymbol\omega]_\times$$를 넣으면 속도가 나온다.

$$
\begin{aligned}
\mathbf p_{\mathrm{ant}}&=\mathbf p+\mathbf R\,\mathbf l\\[1ex]
\mathbf v_{\mathrm{ant}}&=\mathbf v+\mathbf R\,(\boldsymbol\omega\times\mathbf l)
\end{aligned}
$$

GNSS의 시각이 IMU의 시각보다 $$t_d$$만큼 늦게 기록되면, 기록된 시각 $$t$$의 측정값은 실제로 $$t-t_d$$의 위치다. $$t_d$$가 짧으면 측정값 $$\mathbf z$$는 다음과 같이 근사할 수 있다.

$$
\mathbf z(t)\approx\mathbf p+\mathbf R\,\mathbf l-\mathbf v_{\mathrm{ant}}\,t_d
$$

필터에서 lever arm과 time offset을 함께 추정할 때는 이 식을 각 상태로 미분한 값이 필요하다. 자세 오차 $$\delta\boldsymbol\theta$$를 지면 좌표에서 $$\mathbf R\leftarrow\exp([\delta\boldsymbol\theta]_\times)\mathbf R$$로 정의하면 다음과 같다. $$t_d$$가 곱해진 작은 항은 생략했다.

$$
\frac{\partial\mathbf z}{\partial\mathbf p}=\mathbf I,\quad
\frac{\partial\mathbf z}{\partial\delta\boldsymbol\theta}=-[\mathbf R\,\mathbf l]_\times
$$

$$
\frac{\partial\mathbf z}{\partial\mathbf l}=\mathbf R,\quad
\frac{\partial\mathbf z}{\partial t_d}=-\mathbf v_{\mathrm{ant}}
$$

첫 식과 셋째 식을 비교하면 회전이 필요한 이유가 드러난다. $$\mathbf R$$이 변하지 않으면 lever arm을 바꾼 것과 IMU의 위치를 옮긴 것이 측정값에 똑같이 나타난다. $$\mathbf R$$이 변해야 둘을 구분할 수 있다. 한 축으로만 회전하면 $$\mathbf R\,\mathbf l$$에서 그 축 방향의 성분은 변하지 않으므로, 평면 주행에서는 높이 성분이 남는다.

### 5.2 Lever arm이 틀렸을 때의 오차

식의 영향을 실제 주행에서 확인했다. 우한대 i2Nav 그룹이 공개한 GNSS/IMU 데이터 가운데 ADIS16465 IMU와 RTK 위치(1 Hz)를 쓴 27분, 13 km 길이의 차량 주행 기록이다. 데이터셋 문서에는 lever arm이 전방 −0.073 m, 오른쪽 0.302 m, 아래 0.087 m로 적혀 있다.

이 기록에 GNSS 위치와 IMU를 융합하는 error-state Kalman filter를 적용하고, lever arm을 일부러 틀리게 넣어 데이터셋의 기준 궤적과 비교했다.

| 필터에 넣은 값 | 전후 [m] | 좌우 [m] | 높이 [m] | Yaw [°] |
| :---: | :---: | :---: | :---: | :---: |
| 문서의 lever arm | 0.009 | 0.011 | 0.022 | 0.09 |
| 전방 성분에 +10 cm | 0.100 | 0.012 | 0.022 | 0.13 |
| 오른쪽 성분에 +10 cm | 0.010 | 0.106 | 0.022 | 0.11 |
| Lever arm을 0으로 둠 | 0.074 | 0.296 | 0.091 | 0.16 |
| GNSS 시각을 50 ms 늦춤 | 0.440 | 0.020 | 0.022 | 0.23 |

_표 9. Lever arm과 시각이 틀렸을 때의 위치와 yaw 오차 RMS. awesome-gins-datasets의 ADIS16465 기록으로 계산했고 시작 후 300초는 제외했다. 방향은 IMU 좌표 기준이다._

Lever arm의 오차는 거의 그대로 IMU의 위치 오차가 됐고, yaw 오차도 함께 커졌다. 시각을 50 ms 늦추면 전후 방향의 오차가 0.44 m가 된다. 이 구간의 속도 RMS 8.8 m/s에 50 ms를 곱한 값과 같다. Lever arm이 정확해도 시각이 맞지 않으면 cm급 GNSS를 쓰는 의미가 없어진다.

### 5.3 주행 기록에서 추정한 lever arm

같은 필터에 lever arm과 time offset을 상태로 추가해 추정했다. Lever arm은 0에서 시작하고 초기 표준편차를 1 m로 크게 두었다. 필터의 noise 값은 데이터셋 문서의 권장값이고, 초기 위치와 자세는 기준 궤적에서 가져왔다.

![주행 시간에 따른 lever arm 추정값과 yaw rate](/assets/img/calib-18-imu-sensors/lever-arm-estimate.svg){: width="760" }
_그림 2. 처음 600초 동안의 lever arm 추정값과 ±3σ. 축은 x 전방, y 오른쪽, z 아래쪽이다. 맨 아래는 yaw rate로, 4초 구간마다 절댓값이 가장 큰 값을 표시했다. awesome-gins-datasets의 ADIS16465 기록으로 계산했다._

처음 50초는 거의 직진이어서 추정값이 크게 흔들린다. 52초 무렵 첫 회전을 시작하자 x와 y의 표준편차가 10초 만에 0.20 m에서 0.05 m로 줄었고, 추정값도 문서의 값에 가까워졌다. z의 표준편차는 같은 동안 0.17 m에서 0.16 m로 거의 줄지 않았다. 5.1절에서 예상한 대로 회전축 방향의 성분만 정해지지 않는다.

전체 기록과 9분씩 나눈 세 구간의 최종값은 다음과 같다. 같은 그룹이 KF-GINS의 예제로 공개한 다른 차량 기록도 같은 방법으로 계산했다.

| 기록 | x [m] | y [m] | z [m] | Time offset [ms] |
| :---: | :---: | :---: | :---: | :---: |
| ADIS16465, 문서의 값 | −0.073 | 0.302 | 0.087 | – |
| 전체 27분 | −0.075 ± 0.005 | 0.301 ± 0.004 | −0.055 ± 0.047 | −1.3 ± 0.5 |
| 첫 번째 9분 | −0.080 ± 0.009 | 0.299 ± 0.007 | −0.001 ± 0.073 | −1.6 ± 1.1 |
| 두 번째 9분 | −0.074 ± 0.007 | 0.302 ± 0.006 | 0.018 ± 0.084 | −0.9 ± 0.9 |
| 세 번째 9분 | −0.070 ± 0.008 | 0.303 ± 0.007 | −0.130 ± 0.090 | −1.4 ± 0.9 |
| KF-GINS 예제, 문서의 값 | 0.136 | −0.301 | −0.184 | – |
| 전체 57분 | 0.120 ± 0.002 | −0.305 ± 0.001 | −0.349 ± 0.023 | −6.2 ± 0.1 |

_표 10. 주행 기록에서 추정한 lever arm과 time offset. ± 뒤의 값은 필터가 계산한 표준편차(1σ)다._

- **x와 y**: ADIS16465 기록에서는 세 구간 모두 문서의 값과 1 cm 안에서 같다. 줄자나 도면으로 구한 값이 맞는지 확인하는 용도로 쓸 수 있다.
- **z**: 구간에 따라 15 cm까지 달라지고, 전체 기록의 결과도 문서의 값과 14 cm 차이가 난다. 필터가 계산한 표준편차 0.047 m의 세 배다.
- **표준편차의 한계**: KF-GINS 예제에서는 x가 1.6 cm 다른데 표준편차는 2 mm다. 필터의 표준편차에는 모델에 넣지 않은 오차가 반영되지 않는다. 표준편차가 작다는 이유만으로 추정값을 채택하지 않는다.
- **Time offset**: 표 9처럼 GNSS 시각을 50 ms 늦춘 기록을 넣으면 48.6 ms로 추정했다. 원래 기록의 추정값 −1.3 ms와의 차이가 50 ms이므로 늦춘 만큼 정확히 찾았다.

기준 궤적도 같은 GNSS 기록을 쓴 결과일 수 있으므로, 표 9의 첫 행은 이 필터의 절대 정확도가 아니라 기준 궤적과 얼마나 같은지를 나타낸다. 표 10의 추정에는 초기값을 제외하면 기준 궤적을 쓰지 않았다.

### 5.4 측량과 추정의 비교

| 항목 | 측량 | 주행 기록에서 추정 |
| :---: | --- | --- |
| 필요한 것 | 줄자, 수평기, 또는 측량 장비와 센서 도면 | RTK처럼 정확한 GNSS와 회전이 많은 주행 |
| 장점 | 높이를 포함한 세 성분을 모두 구한다 | IMU 내부의 측정 중심과 축 방향을 몰라도 된다 |
| 단점 | IMU의 축 방향과 측정 중심을 도면에서 확인해야 한다 | 평면 주행에서는 높이가 정해지지 않고, GNSS 오차가 결과에 들어간다 |
| 틀리기 쉬운 부분 | 차체 축을 기준으로 측정하고 IMU 축으로 바꾸지 않음 | Time offset을 함께 추정하지 않아 전후 성분에 섞임 |

_표 11. Lever arm을 구하는 두 방법의 비교._

상용 GNSS/INS도 두 방법을 함께 쓴다. NovAtel의 SPAN은 lever arm을 입력할 때 표준편차도 받으며, 생략하면 입력한 길이의 10 %로 둔다. 문서는 표준편차가 크면 위치와 속도가 부정확해질 수 있으므로 가능한 한 정확하게 측정해 그 정확도에 맞는 표준편차를 넣으라고 권한다. 주행하면서 lever arm을 추정하는 `INSCALIBRATE` 명령도 있으며, 이때 쓰는 표준편차 기준의 기본값은 0.10 m다.

측량할 때는 IMU 하우징의 모서리가 아니라 도면에 표시된 측정 중심에서 시작한다. 안테나 쪽 끝점은 안테나의 위상 중심(phase centre)이다. 위상 중심은 안테나가 신호를 수신하는 기준점으로, 하우징의 바닥면보다 위에 있으며 안테나의 문서에 높이가 적혀 있다.

### 5.5 Dual antenna의 heading 정렬

안테나 두 개를 쓰면 정지 상태에서도 heading을 알 수 있다. 다만 수신기가 출력하는 heading은 첫 번째 안테나에서 두 번째 안테나를 향한 선(baseline)의 방향이다. IMU의 heading으로 쓰려면 IMU 좌표에서 baseline이 향하는 각도를 차감해야 한다. IMU 좌표(x 전방, y 오른쪽, z 아래쪽)로 나타낸 baseline이 $$(b_x,b_y,b_z)$$이고 차량이 수평이면 다음과 같다.

$$
\psi_{\mathrm{imu}}=\psi_{\mathrm{baseline}}-\operatorname{atan2}(b_y,\,b_x)
$$

이 식은 두 가지 이유로 틀어질 수 있다.

- **안테나 위치의 측정 오차**: Baseline의 길이가 $$L$$일 때 안테나 하나의 옆 방향 위치가 $$e$$만큼 틀리면 heading은 약 $$e/L$$만큼 틀린다. $$e$$가 5 mm면 $$L$$이 1 m일 때 0.29°, 2 m일 때 0.14°다.
- **두 안테나의 높이 차이**: 앞뒤로 놓은 안테나의 높이가 $$h$$만큼 다르면, 차량이 $$\phi$$만큼 roll 방향으로 기울 때 heading이 약 $$h\,\phi/L$$만큼 변한다. $$h$$ 0.1 m, $$L$$ 1 m, $$\phi$$ 5°면 0.5°다. 필터에 세 성분을 모두 넣고 자세까지 고려해 계산하면 이 오차는 생기지 않는다.

각도의 오차는 주행 기록으로 확인한다. 가속과 회전이 있는 주행에서는 안테나 하나와 IMU만으로도 필터가 heading을 추정할 수 있다. 이 값과 dual antenna의 heading을 비교해 평균 차이를 구하면 정렬 각도의 오차가 된다. SPAN 문서도 dual antenna를 쓸 때 설치할 때마다 정확한 각도가 필요하며, 입력한 값의 오차가 5°보다 클 수 있으면 캘리브레이션하라고 안내한다.

### 5.6 RTK와 dual antenna가 필요한 경우

GNSS로 IMU를 보정할 때 RTK와 dual antenna가 항상 필요하지는 않다. 두 장비가 정확하게 만드는 값이 서로 다르므로, 구하려는 값에 따라 정한다. RTK는 안테나의 **위치**를, dual antenna는 차량의 **heading**을 정확하게 측정한다.

| 구하는 값 | RTK | Dual antenna | 이유 |
| :---: | :---: | :---: | --- |
| Lever arm | 필요 | 도움이 적음 | 구하려는 값이 수 cm~수십 cm이므로 위치 오차가 그보다 작아야 한다 |
| 가속도계 bias | 있으면 유리 | 있으면 유리 | GNSS의 속도로도 추정할 수 있다. Heading이 정확하면 수평 방향의 bias를 구분하기 쉽다 |
| Roll, pitch 방향의 gyro bias | 있으면 유리 | 도움이 적음 | 기울기가 틀리면 중력 때문에 속도가 틀어지므로 GNSS의 속도로 추정할 수 있다 |
| Yaw 방향의 gyro bias | 도움이 적음 | 유리 | 정지하거나 정속으로 직진하면 안테나 하나로는 heading의 변화를 알기 어렵다 |
| Scale factor, 비직교 | 부족 | 부족 | 차량의 움직임이 단순해 오차를 구분하기 어렵다. 장착 전에 따로 보정한다 |

_표 12. 구하는 값에 따라 RTK와 dual antenna가 주는 도움. 5.1절의 식과 필터의 관측성을 바탕으로 정리했다._

**RTK.** u-blox ZED-F9P의 사양을 보면 수평 위치 정확도는 단독 측위에서 1.5 m, RTK에서 0.01 m + 1 ppm이다. 단독 측위의 1.5 m는 lever arm보다 크다. 단독 측위의 오차는 위성 궤도와 대기 지연 때문에 천천히 변하므로 오래 평균해도 충분히 줄지 않는다. 그래서 lever arm을 추정하려면 정수를 확정한(fixed) RTK나 PPK가 필요하고, 없으면 측량값을 그대로 쓴다.

Bias는 사정이 다르다. GNSS는 위치와 별도로 Doppler로 속도를 측정하며, 같은 수신기의 속도 정확도 사양은 0.05 m/s다. IMU를 적분한 속도와 이 속도를 비교하면 RTK가 없어도 bias를 추정할 수 있다. 다만 정확한 RTK 위치가 있으면 더 짧은 시간에 더 정확하게 구할 수 있다.

**Dual antenna.** 안테나 하나로는 차량이 어느 쪽을 향하는지 직접 측정할 수 없다. 가속하거나 회전할 때 IMU의 가속도와 GNSS의 속도 변화를 비교해 heading을 추정한다. PX4 문서도 GNSS 위치나 속도를 융합하면서 차량이 가속할 때 heading을 관측할 수 있다고 설명한다. 정지해 있거나 정속으로 직진하면 이 정보가 없어져 heading과 yaw 방향의 gyro bias를 구분하기 어렵다. Dual antenna는 이런 상황에서도 heading을 측정하므로 두 값을 안정적으로 구할 수 있다. 가속과 회전이 충분한 주행에서는 안테나 하나로도 추정할 수 있어 차이가 줄어든다.

정지한 것이 확실하면 dual antenna가 없어도 된다. 정지 상태의 gyro 출력을 평균하면 세 축의 gyro bias를 모두 구할 수 있기 때문이다 ([IMU 캘리브레이션 방법과 절차]({% post_url 2026-12-26-sensor-07-imu %})). 안테나 수를 정하는 기준은 [GNSS/INS의 single antenna와 dual antenna 선택]({% post_url 2026-12-26-sensor-12-gnss-dual-antenna %})에서 다룬다.

### 5.7 회전에 따른 차이를 확인하는 코드

안테나와 IMU의 위치 차이에서 lever arm을 구하고, 데이터가 각 성분을 얼마나 잘 구속하는지 확인하는 코드다. $$k$$번째 시각의 위치 차이는 $$\mathbf d_k=\mathbf R_k\,\mathbf l+\mathbf c$$로 쓸 수 있다. $$\mathbf c$$는 IMU 궤적 전체가 일정하게 밀린 양으로, 실제로는 모르는 값이다. 전체 평균을 차감하면 $$\mathbf c$$가 없어진다.

$$
\mathbf d_k-\bar{\mathbf d}=\left(\mathbf R_k-\bar{\mathbf R}\right)\mathbf l
$$

이 식을 최소제곱으로 풀면 lever arm이 나온다. $$\mathbf R_k-\bar{\mathbf R}$$를 모두 쌓은 행렬의 특이값(singular value)은 데이터에 담긴 정보의 양이다. 0에 가까운 특이값이 있으면 그에 해당하는 방향은 정해지지 않는다.

입력은 ADIS16465 기록에서 고른 12개 시각이 두 묶음이다. `TURNING`은 주행 전체에서 고르게 골라 차량의 방향이 다양하고, `STRAIGHT`는 36초 동안 직진한 구간이다. 위치 차이는 RTK 위치에서 기준 궤적의 IMU 위치를 차감한 값이다.

**Python**

```python
from __future__ import annotations

import numpy as np

# 시각마다 roll, pitch, yaw [deg], 안테나 위치 - IMU 위치의 북쪽, 동쪽, 아래쪽 성분 [m]
TURNING = np.array([
    [1.75, 0.16, 274.37, 0.284, 0.107, 0.052],
    [1.30, -0.54, 93.77, -0.293, -0.098, 0.109],
    [0.73, 0.15, 265.17, 0.299, 0.039, 0.081],
    [0.62, 0.47, 343.98, 0.024, 0.311, 0.160],
    [1.22, -0.82, 167.36, -0.009, -0.316, 0.055],
    [0.71, -1.33, 2.49, -0.090, 0.296, 0.094],
    [2.25, -0.24, 273.12, 0.279, 0.090, 0.078],
    [1.29, -1.29, 179.58, 0.082, -0.321, 0.209],
    [0.67, 0.39, 268.73, 0.295, 0.079, 0.096],
    [1.15, -0.87, 165.41, -0.008, -0.304, 0.110],
    [0.88, 0.29, 350.89, -0.023, 0.299, 0.082],
    [1.77, 0.50, 225.59, 0.270, -0.171, 0.058],
])
STRAIGHT = np.array([
    [1.42, -0.94, 179.96, 0.075, -0.305, 0.078],
    [1.09, -0.86, 178.86, 0.077, -0.303, 0.099],
    [0.97, -0.77, 178.51, 0.072, -0.265, 0.159],
    [1.06, -0.97, 179.12, 0.068, -0.283, 0.077],
    [0.84, -0.96, 178.93, 0.069, -0.301, 0.080],
    [0.18, -0.95, 178.85, 0.067, -0.296, 0.069],
    [0.80, -0.74, 179.61, 0.072, -0.298, 0.100],
    [0.80, -1.15, 179.33, 0.069, -0.302, 0.085],
    [1.21, -0.76, 179.33, 0.071, -0.295, 0.099],
    [1.08, -0.88, 178.75, 0.067, -0.300, 0.102],
    [1.35, -0.92, 178.78, 0.067, -0.297, 0.092],
    [1.32, -1.11, 181.45, 0.076, -0.293, 0.087],
])


def rotation(rpy: np.ndarray) -> np.ndarray:
    """IMU 좌표(전방, 오른쪽, 아래)의 벡터를 북쪽, 동쪽, 아래쪽 좌표로 옮긴다."""
    (sr, sp, sy), (cr, cp, cy) = np.sin(rpy), np.cos(rpy)
    return np.array([
        [cp * cy, sr * sp * cy - cr * sy, cr * sp * cy + sr * sy],
        [cp * sy, sr * sp * sy + cr * cy, cr * sp * sy - sr * cy],
        [-sp, sr * cp, cr * cp],
    ])


def report(name: str, rows: np.ndarray) -> None:
    rot = np.array([rotation(np.radians(row[:3])) for row in rows])
    diff = rows[:, 3:]
    a = (rot - rot.mean(axis=0)).reshape(-1, 3)  # 평균을 차감해 일정한 위치 차이를 없앤다
    b = (diff - diff.mean(axis=0)).reshape(-1)
    normal = a.T @ a
    lever = np.linalg.solve(normal, a.T @ b)
    rms = np.sqrt(np.mean((b - a @ lever) ** 2))
    sigma = rms * np.sqrt(np.diag(np.linalg.inv(normal)))
    s = np.sqrt(np.linalg.eigvalsh(normal)[::-1])
    print(name)
    print("  singular values {:.3f} {:.3f} {:.3f}".format(*s))
    print("  lever arm [m]   {:.3f} {:.3f} {:.3f}".format(*lever))
    print("  sigma [m]       {:.3f} {:.3f} {:.3f}".format(*sigma))


if __name__ == "__main__":
    report("turning", TURNING)
    report("straight", STRAIGHT)
```

**C++**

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

namespace lever_arm {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t kRadPerDeg{3.14159265358979323846 / 180.0};
constexpr std::size_t kCount{12U};

using Row = std::array<float64_t, 6U>;
using Rows = std::array<Row, kCount>;

// 시각마다 roll, pitch, yaw [deg], 안테나 위치 - IMU 위치의 북쪽, 동쪽, 아래쪽 성분 [m]
constexpr Rows kTurning{{
    {1.75, 0.16, 274.37, 0.284, 0.107, 0.052},
    {1.30, -0.54, 93.77, -0.293, -0.098, 0.109},
    {0.73, 0.15, 265.17, 0.299, 0.039, 0.081},
    {0.62, 0.47, 343.98, 0.024, 0.311, 0.160},
    {1.22, -0.82, 167.36, -0.009, -0.316, 0.055},
    {0.71, -1.33, 2.49, -0.090, 0.296, 0.094},
    {2.25, -0.24, 273.12, 0.279, 0.090, 0.078},
    {1.29, -1.29, 179.58, 0.082, -0.321, 0.209},
    {0.67, 0.39, 268.73, 0.295, 0.079, 0.096},
    {1.15, -0.87, 165.41, -0.008, -0.304, 0.110},
    {0.88, 0.29, 350.89, -0.023, 0.299, 0.082},
    {1.77, 0.50, 225.59, 0.270, -0.171, 0.058},
}};
constexpr Rows kStraight{{
    {1.42, -0.94, 179.96, 0.075, -0.305, 0.078},
    {1.09, -0.86, 178.86, 0.077, -0.303, 0.099},
    {0.97, -0.77, 178.51, 0.072, -0.265, 0.159},
    {1.06, -0.97, 179.12, 0.068, -0.283, 0.077},
    {0.84, -0.96, 178.93, 0.069, -0.301, 0.080},
    {0.18, -0.95, 178.85, 0.067, -0.296, 0.069},
    {0.80, -0.74, 179.61, 0.072, -0.298, 0.100},
    {0.80, -1.15, 179.33, 0.069, -0.302, 0.085},
    {1.21, -0.76, 179.33, 0.071, -0.295, 0.099},
    {1.08, -0.88, 178.75, 0.067, -0.300, 0.102},
    {1.35, -0.92, 178.78, 0.067, -0.297, 0.092},
    {1.32, -1.11, 181.45, 0.076, -0.293, 0.087},
}};

struct Sample {
  Eigen::Matrix3d rotation{Eigen::Matrix3d::Zero()};
  Eigen::Vector3d difference{Eigen::Vector3d::Zero()};
};

using Samples = std::array<Sample, kCount>;

// IMU 좌표(전방, 오른쪽, 아래)의 벡터를 북쪽, 동쪽, 아래쪽 좌표로 옮긴다.
[[nodiscard]] inline Eigen::Matrix3d rotation(const Row& row) {
  const Eigen::AngleAxisd roll{row.at(0U) * kRadPerDeg, Eigen::Vector3d::UnitX()};
  const Eigen::AngleAxisd pitch{row.at(1U) * kRadPerDeg, Eigen::Vector3d::UnitY()};
  const Eigen::AngleAxisd yaw{row.at(2U) * kRadPerDeg, Eigen::Vector3d::UnitZ()};
  return (yaw * pitch * roll).toRotationMatrix();
}

// 평균을 차감해 일정한 위치 차이를 없앤다.
[[nodiscard]] inline Samples centered(const Rows& rows) {
  Samples samples{};
  Sample mean{};
  for (std::size_t i{0U}; i < kCount; ++i) {
    const Row& row{rows.at(i)};
    samples.at(i).rotation = rotation(row);
    samples.at(i).difference = Eigen::Vector3d{row.at(3U), row.at(4U), row.at(5U)};
    mean.rotation += samples.at(i).rotation / static_cast<float64_t>(kCount);
    mean.difference += samples.at(i).difference / static_cast<float64_t>(kCount);
  }
  for (Sample& sample : samples) {
    sample.rotation -= mean.rotation;
    sample.difference -= mean.difference;
  }
  return samples;
}

inline void print(const std::string_view label, const Eigen::Vector3d& v) {
  std::cout << "  " << label << v.x() << ' ' << v.y() << ' ' << v.z() << '\n';
}

inline void report(const std::string_view name, const Rows& rows) {
  const Samples samples{centered(rows)};
  Eigen::Matrix3d normal{Eigen::Matrix3d::Zero()};
  Eigen::Vector3d right{Eigen::Vector3d::Zero()};
  for (const Sample& sample : samples) {
    normal += sample.rotation.transpose() * sample.rotation;
    right += sample.rotation.transpose() * sample.difference;
  }
  const Eigen::Matrix3d inverse{normal.inverse()};
  const Eigen::Vector3d lever{inverse * right};
  float64_t sum{0.0};
  for (const Sample& sample : samples) {
    sum += (sample.difference - (sample.rotation * lever)).squaredNorm();
  }
  const float64_t rms{std::sqrt(sum / static_cast<float64_t>(3U * kCount))};
  const Eigen::JacobiSVD<Eigen::Matrix3d> svd{normal};
  std::cout << name << '\n' << std::fixed << std::setprecision(3);
  print("singular values ", svd.singularValues().cwiseSqrt());
  print("lever arm [m]   ", lever);
  print("sigma [m]       ", rms * inverse.diagonal().cwiseSqrt());
}

}  // namespace lever_arm

std::int32_t main() {
  std::int32_t status{0};
  try {
    lever_arm::report("turning", lever_arm::kTurning);
    lever_arm::report("straight", lever_arm::kStraight);
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

두 프로그램의 출력은 같다.

```text
turning
  singular values 3.296 3.296 0.049
  lever arm [m]   -0.073 0.303 0.125
  sigma [m]       0.009 0.014 0.551
straight
  singular values 0.050 0.047 0.019
  lever arm [m]   -0.018 0.222 -0.165
  sigma [m]       0.329 0.285 0.734
```

방향이 다양한 묶음에서는 x와 y가 문서의 값과 1 mm 안에서 같다. 다만 입력으로 쓴 기준 궤적이 문서의 lever arm을 적용해 계산된 것일 수 있으므로, 이 일치를 추정 정확도로 보지 않는다. 이 예제에서 볼 것은 두 묶음의 차이다. 직진 묶음은 시각의 수가 같은데도 특이값이 모두 작고, y의 오차가 8 cm다. 측정 횟수를 늘리는 것보다 차량의 방향을 바꾸는 것이 중요하다. 두 묶음 모두 z의 특이값은 0.05보다 작아 이 데이터로는 z를 정할 수 없다. 실제 시스템에서는 기준 궤적이 없으므로, 5.3절처럼 필터로 IMU의 궤적과 lever arm을 함께 추정한다.

## 6. 순서와 검증

### 6.1 순서와 단계별 작업

```mermaid
flowchart TD
    A["IMU 자체 캘리브레이션"] --> B["좌표축과 부호 정의"]
    B --> C["센서 시각 동기화"]
    C --> D["측량과 도면으로 초기값"]
    D --> E["세 축으로 움직이거나 회전이 많은 주행 기록"]
    E --> F["회전과 time offset 추정"]
    F --> G["위치 추정, 정해지지 않는 성분은 고정"]
    G --> H["다른 기록으로 검증"]
    H -- "기준 초과" --> D
    H -- "기준 이내" --> I["값과 조건 저장"]
```
_그림 3. IMU와 다른 센서를 캘리브레이션하는 순서._

뒤 단계는 앞 단계의 결과를 쓴다. IMU의 scale factor가 틀리면 적분한 회전이 틀리고, 회전이 틀리면 위치를 구하는 식의 $$\mathbf R\,\mathbf l$$도 틀린다. 회전과 time offset을 위치보다 먼저 구하는 이유도 같다. 두 값은 각속도만 비교해 구할 수 있으므로 위치를 몰라도 된다.

| 단계 | 하는 일 | 이유 | 얻는 값 | 확인 사항 |
| :---: | --- | --- | :---: | --- |
| 1. IMU | Bias, scale factor, 비직교를 보정하고 noise 파라미터를 구한다 | IMU의 오차가 extrinsic에 섞인다 | 보정값, noise 파라미터 | 정지 상태의 가속도 크기가 중력과 같음 |
| 2. 좌표 정의 | 센서마다 축의 방향과 변환의 방향을 적는다 | 부호와 역변환의 실수를 막는다 | 좌표계 정의 | 정지한 IMU에서 위쪽 축의 가속도가 양수 |
| 3. 시각 | 가능한 센서는 하드웨어로 동기화한다 | 일정하지 않은 지연은 상수 하나로 보정할 수 없다 | 공통 시각 | 시각의 간격이 일정하고 누락이 없음 |
| 4. 초기값 | 위치를 측량하고 회전은 도면에서 읽는다 | 최적화가 틀린 해로 수렴하는 것을 막는다 | 위치, 대략의 회전 | 두 번 측정한 값이 같음 |
| 5. 기록 | 세 축으로 움직인다. 차량은 좌우 회전과 가감속을 반복한다 | 움직임이 없는 성분은 구할 수 없다 | 캘리브레이션용 기록 | 특이값이나 표준편차가 충분히 작음 |
| 6. 회전, 시각 | 각속도나 상대 회전을 비교한다 | 위치를 몰라도 구할 수 있다 | $$\mathbf R$$, $$t_d$$ | 초기값을 바꿔도 결과가 같음 |
| 7. 위치 | 전체 식으로 위치를 구하고, 정해지지 않는 성분은 측량값으로 고정한다 | 정보가 없는 성분을 추정하면 다른 값까지 틀어진다 | $$\mathbf l$$ | 측량값과의 차이가 측량 오차 이내 |
| 8. 검증 | 6단계와 7단계에 쓰지 않은 기록에 적용한다 | 특정 기록에만 맞는 값을 찾아 제외한다 | 잔차, 반복성 | 6.2절의 항목 |

_표 13. 단계별 작업과 확인 사항._

1단계의 보정 방법은 [IMU 캘리브레이션 방법과 절차]({% post_url 2026-12-26-sensor-07-imu %})에서 다룬다. 1단계의 noise 파라미터는 긴 정지 기록에서 구하고 ([Allan 분산으로 IMU noise 파라미터 구하기]({% post_url 2026-12-26-sensor-13-allan-variance %})), 6단계의 time offset은 두 센서의 각속도 크기를 비교해 구한다.

### 6.2 검증 방법

최적화의 잔차가 작아도 값이 맞는다고 할 수 없다. 관측할 수 없는 성분은 값이 틀려도 잔차가 커지지 않기 때문이다. 다음 세 가지를 함께 확인한다.

- **반복성**: 따로 기록한 데이터로 두 번 이상 구해 값을 비교한다. 표 10의 z처럼 기록마다 크게 달라지는 성분은 채택하지 않고 측량값을 쓴다.
- **다른 방법과의 비교**: 추정한 위치를 도면이나 측량값과 비교한다. 반복성이 좋아도 매번 같은 방향으로 틀릴 수 있기 때문이다.
- **잔차가 커지는 조건**: 남은 잔차를 속도, 각속도, 거리와 비교하면 어느 값이 틀렸는지 알 수 있다.

| 잔차의 모양 | 의심할 값 |
| --- | :---: |
| 차량에서 볼 때 항상 같은 방향과 크기로 어긋남 | 위치(lever arm) |
| 속도에 비례해 앞뒤로 어긋남 | Time offset |
| 멀리 있는 물체일수록 크게 어긋남 | 회전 |
| 회전하는 동안에만 어긋나고 멈추면 맞음 | Time offset |
| 시간이 지나면서 점점 커짐 | 장착 상태의 변화, IMU bias |

_표 14. 잔차의 모양으로 원인을 구분하는 방법. 2.2절과 5.1절의 식에서 구했다._

### 6.3 흔한 오류

| 오류 | 나타나는 현상 | 확인 방법 |
| --- | --- | --- |
| Lever arm의 방향을 반대로 넣음 | 위치가 lever arm의 두 배만큼 어긋난다 | 벡터가 IMU에서 안테나로 향하는지 확인한다 |
| 전방-오른쪽-아래와 전방-왼쪽-위 좌표를 섞음 | 좌우와 높이의 부호가 바뀐다 | 정지한 IMU의 수직축 부호를 확인한다 |
| 수신기와 필터에서 두 번 보정 | Lever arm만큼 반대 방향으로 어긋난다 | 수신기가 출력하는 위치의 기준점을 확인한다 |
| 데이터를 받은 시각을 측정 시각으로 사용 | 속도에 비례하는 오차가 생기고, 지연이 변하면 흔들린다 | 센서가 기록한 측정 시각을 쓴다 |
| 모든 성분을 온라인으로 추정 | 높이 등이 천천히 변하고 다른 상태도 나빠진다 | 표 7에서 구할 수 없는 성분을 고정한다 |

_표 15. IMU와 다른 센서를 캘리브레이션할 때 흔한 오류._

센서를 뗐다가 다시 장착하거나 브래킷이 바뀌면 다시 캘리브레이션한다. 값을 저장할 때는 변환의 방향, 좌표축의 정의, 측정 날짜, 고정한 성분과 추정한 성분을 함께 적는다.

## 정리

- 움직임으로 잘 정해지는 값은 데이터로 추정하고, 평면 주행에서 정해지지 않는 높이는 측량해 고정한다.
- 카메라와 LiDAR는 장착 전에 IMU와 함께 세 축으로 움직여 캘리브레이션한다.
- 공개 주행 기록에서 GNSS lever arm의 전후, 좌우 성분은 9분 기록마다 문서의 값과 1 cm 안에서 같았고, 높이 성분은 기록에 따라 15 cm까지 달라졌다.
- Lever arm을 추정하려면 RTK급 위치가 필요하지만, bias는 GNSS의 속도로도 추정할 수 있다. Dual antenna는 정지나 정속 직진에서 heading과 yaw 방향의 gyro bias를 구할 때 유리하다.
- Time offset과 전후 위치를 구분하려면 속도가 변해야 한다. 캘리브레이션용 주행에는 좌우 회전과 가감속을 넣는다.
- 필터가 계산한 표준편차만으로 채택하지 않는다. 다른 기록에서의 반복성과 측량값을 함께 비교한다.

## 참고 자료

- i2Nav, Wuhan University, awesome-gins-datasets. <https://github.com/i2Nav-WHU/awesome-gins-datasets>
- i2Nav, Wuhan University, KF-GINS와 예제 데이터. <https://github.com/i2Nav-WHU/KF-GINS>
- H. Tang, T. Zhang, X. Niu, J. Fan, J. Liu, "Impact of the Earth Rotation Compensation on MEMS-IMU Preintegration of Factor Graph Optimization," IEEE Sensors Journal, 2022.
- X. Niu et al., "KF-GINS: an open-sourced software for GNSS/INS integrated navigation," GPS Solutions, vol. 29, no. 4, 2025. <https://doi.org/10.1007/s10291-025-01967-w>
- Y. Yang, P. Geneva, X. Zuo, G. Huang, "Online Self-Calibration for Visual-Inertial Navigation Systems: Models, Analysis and Degeneracy," 2022. <https://arxiv.org/abs/2201.09170>
- S. Chen et al., "iKalibr: Unified Targetless Spatiotemporal Calibration for Resilient Integrated Inertial Systems," 2024. <https://arxiv.org/abs/2407.11420>
- W. Lee, K. Eckenhoff, Y. Yang, P. Geneva, G. Huang, "Visual-Inertial-Wheel Odometry with Online Calibration," IROS 2020. <https://udel.edu/~ghuang/papers/tr_wheel-vio.pdf>
- Kalibr. <https://github.com/ethz-asl/kalibr>
- u-blox, ZED-F9P-04B Data sheet, UBX-21044850 R05. <https://content.u-blox.com/sites/default/files/ZED-F9P-04B_DataSheet_UBX-21044850.pdf>
- PX4, "Using PX4's Navigation Filter (EKF2)." <https://docs.px4.io/main/en/advanced_config/tuning_the_ecl_ekf>
- NovAtel, OEM7 문서, "SETINSTRANSLATION." <https://docs.novatel.com/OEM7/Content/SPAN_Commands/SETINSTRANSLATION.htm>
- NovAtel, OEM7 문서, "INSCALIBRATE." <https://docs.novatel.com/OEM7/Content/SPAN_Commands/INSCALIBRATE.htm>

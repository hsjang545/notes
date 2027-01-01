---
title: "Ackermann steering과 Bicycle 모델의 steering angle"
title_only: true
description: "순간 회전 중심에서 좌우 바퀴의 조향각을 유도하고, Ackermann 비율의 여러 정의, 핸들 각에서 bicycle 모델의 조향각을 구하는 방법, 속도가 오를 때의 한계와 바퀴별 속도 계산을 정리한다."
date: 2026-12-26 20:31:00 +0900
categories: [차량 동역학, Vehicle 모델]
group: Bicycle 모델
tags: [ackermann, steering-geometry, steering-ratio, kinematic-bicycle, odometry]
series: vdyn
series_order: 16
math: true
---

> **이 글의 내용**
>
> - **목적**: 좌우 앞바퀴의 조향각을 계산하는 Ackermann 식과, 이 각을 핸들 각과 bicycle 모델의 조향각으로 바꾸는 방법을 설명한다.
> - **대상**: 조향 명령, 바퀴별 속도, 오도메트리를 계산하는 차량 제어 개발자와 로봇 개발자
> - **다루는 내용**
>   1. **권장 방법과 이유**: Ackermann 식, parallel 조향, 실측 표를 쓰는 경우와 용어 구분
>   2. **Ackermann 조건**: 순간 회전 중심에서의 유도와 선회 반경
>   3. **조향 기구와 Ackermann 비율**: 조향 trapezoid, 비율의 정의, 실측 예
>   4. **핸들 각에서 bicycle 조향각까지**: 랙, 조향비, 변환 오차
>   5. **속도와 횡가속도의 영향**: Understeer 식과의 관계, slip angle과 하중 이동
>   6. **바퀴별 속도와 구현**: 오도메트리, Python과 C++ 코드, 주의할 점
> - **기준 자료**: ISO 8855:2011(좌표계), Nissan Leaf의 공개 제원과 Aertssen 등(2026)의 측정값, ros2_controllers 문서
{: .prompt-summary }

차가 선회하면 안쪽 앞바퀴는 바깥쪽 앞바퀴보다 작은 원을 그린다. 두 바퀴가 옆으로 미끄러지지 않고 구르려면 안쪽을 더 꺾어야 한다. 이 각도 관계가 Ackermann 조건이다. Bicycle 모델은 두 바퀴를 하나로 합치므로 조향각이 하나이고, 실제 차에는 핸들 각, 왼쪽 바퀴 각, 오른쪽 바퀴 각이 따로 있다.

## 1. 권장 방법과 이유

**좌우 바퀴에 명령을 따로 보내거나 저속의 바퀴별 속도를 계산할 때는 Ackermann 식을 쓴다. 승용차의 bicycle 모델에 넣을 조향각은 저속 선회에서 측정한 핸들 각과 곡률의 표로 구한다.** Ackermann 식은 미끄럼 없이 구르는 조건이므로 저속에서 맞는다. 승용차의 조향 기구는 이 조건을 근사할 뿐이고, 핸들 각과 바퀴 각의 관계와 영점도 차마다 다르다.

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| :---: | :---: | --- |
| 좌우 조향 모터가 따로 있는 로봇 | Ackermann 식 | 두 각을 독립적으로 정할 수 있어 저속의 미끄럼을 없앤다 |
| 주차, 저속 주행의 바퀴별 속도 | Ackermann 식 | 횡가속도가 작아 순간 회전 중심이 뒤축의 연장선에 있다 |
| 승용차의 핸들 각을 bicycle 조향각으로 변환 | 실측 표 | 조향비의 변화, 기구의 오차, 영점을 한 번에 반영한다 |
| 조향각이 작은 주행의 시뮬레이션 | Parallel 조향 | 조향각 5°에서 좌우 차이가 0.25°다(표 3) |
| 횡가속도가 큰 네 바퀴 모델 | 실측한 좌우 조향각 표 | 작은 각도 차가 좌우 slip angle을 바꾸고, 필요한 각도 차도 속도에 따라 달라진다 |

_표 1. 상황에 따른 조향각 계산 방법. Parallel 조향은 좌우 바퀴를 같은 각으로 꺾는 방식이다._

### 1.2 같은 이름의 다른 용어

| 용어 | 뜻 | 이 글의 절 |
| :---: | --- | :---: |
| Ackermann 조건 | 네 바퀴의 회전축이 한 점에서 만나는 좌우 조향각의 관계 | 2.1 |
| Ackermann 비율 | 실제 기구가 이 조건에 가까운 정도[%] | 3.2 |
| Ackermann angle | 저속 선회에 필요한 조향각 $$L/R$$ | 5.1 |
| 로봇의 Ackermann 조향 | 앞바퀴를 조향하는 승용차형 구동 방식 | 6.2 |

_표 2. Ackermann이 붙은 용어._

ROS의 `ackermann_msgs/AckermannDrive`는 네 번째 뜻의 차량에 보내는 명령이다. 이 메시지의 `steering_angle`은 앞축 가운데에 놓은 가상 바퀴의 각이고 왼쪽이 양이다. `speed`는 회전 중심, 보통 뒤축 가운데의 속도다. 좌우 바퀴 각도 핸들 각도 아니며, 2.2절의 $$\delta$$와 같은 값이다.

## 2. Ackermann 조건

### 2.1 순간 회전 중심에서의 유도

![좌선회하는 차의 순간 회전 중심과 세 조향각](/assets/img/vdyn-16-ackermann/geometry.svg){: width="560" }
_그림 1. 좌선회의 기하. 점선으로 그린 바퀴는 bicycle 모델의 앞바퀴다._

좌표는 ISO 8855를 따라 x가 전방, y가 좌측이고 조향각은 반시계 방향이 양이다. 강체인 차체는 매 순간 한 점을 중심으로 회전한다. 옆으로 미끄러지지 않는 바퀴는 회전축의 연장선이 이 점을 지난다. 뒷바퀴는 조향하지 않으므로 회전 중심 O는 뒤축의 연장선에 있다.

축거를 $$L$$, 좌우 킹핀 축이 지면과 만나는 두 점 사이의 거리를 $$t$$, 뒤축 가운데에서 O까지의 거리를 $$R$$이라고 하면 안쪽 바퀴의 각 $$\delta_i$$와 바깥쪽 바퀴의 각 $$\delta_o$$는 다음과 같다.

$$
\begin{aligned}
\tan\delta_i&=\frac{L}{R-t/2}\\[1ex]
\tan\delta_o&=\frac{L}{R+t/2}
\end{aligned}
$$

두 식의 역수의 차를 구하면 $$R$$이 없어지고 Ackermann 조건이 남는다.

$$
\cot\delta_o-\cot\delta_i=\frac{t}{L}
$$

$$t$$는 바퀴 사이의 거리인 윤거가 아니라 킹핀 축 사이의 거리다. 킹핀 축은 조향할 때 바퀴가 도는 축이고, 보통 바퀴 중심면보다 안쪽에 있다. 제원표에는 윤거만 실리는 경우가 많아 앞 윤거로 근사하기도 한다. 작은 각에서 좌우 각도 차는 $$t$$에 비례하므로 $$t$$를 10 % 크게 넣으면 각도 차도 약 10 % 크게 나온다.

### 2.2 Bicycle 모델의 조향각

Bicycle 모델의 앞바퀴는 두 킹핀의 가운데에 있으므로 $$\tan\delta=L/R$$이다. 이 값은 좌우 바퀴의 cot를 평균한 것과 같다.

$$
\cot\delta=\frac{\cot\delta_i+\cot\delta_o}{2}
$$

이 식은 직진에서 cot가 무한대가 된다. 구현에는 뒤축 가운데의 곡률 $$\kappa=\tan\delta/L$$을 쓰는 편이 낫다. 좌회전에서 $$\kappa$$가 양이면 왼쪽과 오른쪽 바퀴의 각은

$$
\begin{aligned}
\delta_L&=\arctan\frac{L\kappa}{1-\kappa t/2}\\[1ex]
\delta_R&=\arctan\frac{L\kappa}{1+\kappa t/2}
\end{aligned}
$$

이다. 직진에서는 0이 되고, 우회전에서는 $$\kappa$$가 음이 되어 두 각이 모두 음이고 오른쪽의 크기가 커진다. 안쪽과 바깥쪽을 나누는 조건문이 필요 없다. 이 식은 회전 중심이 안쪽 킹핀보다 바깥에 있는 $$\lvert\kappa\rvert t/2<1$$에서 쓴다.

바퀴 각에서 곡률을 구하는 역산은 다음과 같다.

$$
\begin{aligned}
\kappa&=\frac{\tan\delta_L}{L+(t/2)\tan\delta_L}\\[1ex]
\kappa&=\frac{\tan\delta_R}{L-(t/2)\tan\delta_R}
\end{aligned}
$$

두 바퀴가 Ackermann 조건을 만족하면 두 값이 같다. 실제 기구에서는 다르므로 평균해서 쓴다. Bicycle 모델의 운동방정식은 [Kinematic bicycle 모델의 유도와 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %})에서 다룬다.

### 2.3 선회 반경

"선회 반경"은 어느 점의 반경인지에 따라 값이 다르다. 뒤축 가운데에서 앞으로 $$l_r$$만큼 떨어진 무게중심(CG)의 반경 $$R_{cg}$$와, 바깥쪽 앞바퀴 접지점의 반경 $$R_{out}$$은 다음과 같다. $$t_f$$는 앞 윤거다.

$$
\begin{aligned}
R&=\frac{L}{\tan\delta}\\[1ex]
R_{cg}&=\sqrt{R^2+l_r^2}\\[1ex]
R_{out}&=\sqrt{\left(R+\frac{t_f}{2}\right)^2+L^2}
\end{aligned}
$$

제원표의 최소 회전 반경은 대개 바깥쪽 앞바퀴나 차체 모서리의 값이다. 이 값을 $$R$$ 자리에 넣으면 최대 조향각이 작게 나온다.

| $$\delta$$ | 안쪽 $$\delta_i$$ | 바깥쪽 $$\delta_o$$ | 차이 | $$R$$ | $$R_{cg}$$ | $$R_{out}$$ |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 2° | 2.02° | 1.98° | 0.04° | 77.32 m | 77.33 m | 78.13 m |
| 5° | 5.13° | 4.88° | 0.25° | 30.86 m | 30.90 m | 31.75 m |
| 10° | 10.52° | 9.53° | 0.99° | 15.31 m | 15.39 m | 16.31 m |
| 20° | 22.10° | 18.25° | 3.85° | 7.42 m | 7.57 m | 8.62 m |
| 30° | 34.65° | 26.37° | 8.28° | 4.68 m | 4.92 m | 6.08 m |

_표 3. Nissan Leaf(ZE0)의 제원을 넣은 계산값. 축거 2.700 m와 앞 윤거 1.540 m는 Nissan의 제원, $$l_r$$ 1.524 m는 Aertssen 등(2026)의 측정값이다. 킹핀 사이 거리는 앞 윤거로 근사했다._

각도 차는 $$\delta_i-\delta_o\approx(t/L)\delta^2$$으로 늘어난다. 조향각이 두 배가 되면 차이는 네 배가 된다. 그래서 주차에서는 크게 나타나고 고속도로의 완만한 곡선에서는 거의 없다.

## 3. 조향 기구와 Ackermann 비율

### 3.1 조향 trapezoid

좌우 바퀴를 기계로 연결한 차는 앞축, 좌우 조향 암, tie rod가 이루는 사다리꼴로 각도 차를 만든다. 조향 암을 안쪽으로 $$\lambda$$만큼 모아 두면 같은 tie rod로 움직여도 안쪽 바퀴가 더 꺾인다. 흔히 쓰는 작도법은 두 조향 암의 연장선이 뒤축 가운데에서 만나게 하는 것이고, 이때 $$\tan\lambda=t/(2L)$$이다.

이 작도법은 Ackermann 조건을 정확히 만족하지 않는다. 앞축 뒤에 있는 tie rod가 앞축과 나란히 움직인다고 근사하면 좌우 암 끝의 횡방향 변위가 같아야 하므로

$$
\begin{aligned}
\sin(\lambda+\delta_i)+\sin(\lambda-\delta_o)&=2\sin\lambda\\
\delta_i-\delta_o&\approx\tan\lambda\;\delta^2
\end{aligned}
$$

이다. 둘째 식은 작은 각에서 2차 항까지 남긴 것이다. $$\tan\lambda=t/(2L)$$을 넣으면 각도 차는 $$t\delta^2/(2L)$$로, 2.3절에서 구한 $$t\delta^2/L$$의 절반이다. 직진 부근에서 조건을 맞추려면 연장선이 축거의 가운데에서 만날 만큼 암을 더 모아야 한다.

![조향 trapezoid와 세 가지 정의로 계산한 Ackermann 비율](/assets/img/vdyn-16-ackermann/ratio.svg){: width="820" }
_그림 2. 연장선이 뒤축 가운데에서 만나는 trapezoid의 비율. 표 3의 축거와 $$t$$, 조향 암 0.15 m를 평면 기구에 넣은 계산이며 Leaf의 실제 조향 기구가 아니다. 왼쪽 그림은 암의 길이를 늘려 그렸다._

### 3.2 Ackermann 비율의 정의

실제 기구가 조건에 가까운 정도를 Ackermann 비율(percent Ackermann)로 나타낸다. 정의가 하나로 정해져 있지 않다. Mitchell 등(2006)은 널리 쓰이는 두 측정 방법이 서로 크게 다른 결과를 준다고 적었다. 자주 보이는 정의는 다음 셋이다.

| 정의 | 식 | 특징 |
| :---: | :---: | --- |
| cot 차 기준 | $$\dfrac{\cot\delta_o-\cot\delta_i}{t/L}$$ | 두 앞바퀴의 회전축이 만나는 점까지의 거리로 나타내면 $$L/x$$와 같다 |
| 각도 차 기준 | $$\dfrac{\delta_i-\delta_o}{\delta_i-\delta_{o,\mathrm{ideal}}}$$ | 같은 안쪽 각에서 이상적인 바깥 각 $$\delta_{o,\mathrm{ideal}}$$과 비교한다 |
| 암의 연장선 기준 | $$\dfrac{L}{x_a}$$ | 직진 상태의 도면만으로 구하며, 조향각에 따른 변화가 없다 |

_표 4. Ackermann 비율의 정의. $$x$$는 앞축에서 두 회전축의 교점까지 뒤쪽으로 측정한 거리, $$x_a$$는 앞축에서 두 조향 암의 연장선이 만나는 점까지의 거리다._

같은 기구라도 정의에 따라 값이 다르다. 그림 2의 기구는 암의 연장선 기준으로 100 %지만 다른 두 정의로는 그보다 작고 조향각에 따라 변한다.

| 안쪽 각 | 바깥쪽 각 | 이상적인 바깥쪽 각 | cot 차 기준 | 각도 차 기준 |
| :---: | :---: | :---: | :---: | :---: |
| 10° | 9.49° | 9.10° | 54 % | 56 % |
| 20° | 18.00° | 16.77° | 58 % | 62 % |
| 30° | 25.44° | 23.48° | 65 % | 70 % |
| 40° | 31.67° | 29.57° | 75 % | 80 % |

_표 5. 그림 2의 기구에서 계산한 값._

비율을 주고받을 때는 정의와 측정한 조향각을 함께 적는다. 이 글의 나머지에서는 cot 차 기준을 쓴다.

### 3.3 Parallel 조향과 anti-Ackermann

| 항목 | Ackermann | Parallel | Anti-Ackermann |
| :---: | :---: | :---: | :---: |
| 비율 | 100 % | 0 % | 음수 |
| 더 많이 꺾는 바퀴 | 안쪽 | 같음 | 바깥쪽 |
| 저속의 앞바퀴 미끄럼 | 없음 | 생김 | 더 커짐 |
| 고속 선회 | 안쪽 바퀴의 slip angle이 커짐 | 둘의 중간 | 바깥쪽 바퀴의 slip angle이 커짐 |
| 쓰이는 곳 | 저속 차량, 독립 조향 로봇 | 각이 작은 구간의 근사 | 일부 경주용 차 |

_표 6. 세 가지 조향 방식의 차이._

0 %와 100 % 사이의 기구도 있다. 이런 기구의 앞바퀴는 저속에서도 회전축이 한 점에서 만나지 않아 조금씩 옆으로 끌리고, 실제 회전 중심은 네 타이어의 힘이 평형을 이루는 곳에 생긴다. 크게 꺾은 채 천천히 돌 때는 이 미끄럼이 타이어 소음과 숄더 마모의 원인이 된다.

### 3.4 기구의 실측 예

Ackermann 조향이라고 부르는 기구도 조건과 크게 다를 수 있다. 다음은 축거 0.255 m, 앞 윤거 0.180 m인 1:10 크기 자율주행차에서 서보 명령별로 좌우 바퀴의 각을 측정한 값이다.

| 선회 방향 | 안쪽 각 | 바깥쪽 각 | 조건에 맞는 바깥쪽 각 | Ackermann 비율 |
| :---: | :---: | :---: | :---: | :---: |
| 오른쪽 | 19.1° | 18.3° | 15.6° | 20 % |
| | 27.4° | 25.7° | 20.8° | 21 % |
| | 35.7° | 33.2° | 25.5° | 20 % |
| | 40.7° | 37.6° | 28.2° | 19 % |
| 왼쪽 | 16.0° | 19.1° | 13.4° | -87 % |
| | 23.4° | 27.5° | 18.3° | -55 % |
| | 30.9° | 35.8° | 22.8° | -41 % |
| | 38.3° | 44.1° | 26.9° | -33 % |

_표 7. 1:10 차량의 좌우 조향각 실측값. 비율은 cot 차 기준이다. 출처: Auriga Robotics Team의 기술 보고서 Table 13. 각의 불확도는 바퀴마다 약 1°다._

오른쪽으로 돌 때는 약 20 %이고, 왼쪽으로 돌 때는 바깥쪽 바퀴가 더 꺾인다. 저자들은 두 바퀴의 유효 이득이 다르고 영점이 조금 어긋난 것이 이 모양을 만든다고 설명했다. 좌우 바퀴의 각이 다르다는 사실만으로는 Ackermann 조건을 만족한다고 볼 수 없으므로, 좌선회와 우선회에서 두 각을 측정해 비율을 계산한다.

## 4. 핸들 각에서 bicycle 조향각까지

### 4.1 랙과 tie rod

Rack-and-pinion 조향에서는 핸들 각 $$\theta$$에 비례해 랙이 $$s=r_p\theta$$만큼 움직인다. $$r_p$$는 pinion의 유효 반지름이다. 랙 끝과 조향 암 끝은 길이 $$\ell$$인 tie rod로 이어진다. 한쪽 바퀴의 킹핀을 원점으로 두고, 직진 상태의 암 끝을 $$\mathbf{p}$$, 랙 끝을 $$\mathbf{d}(s)$$라고 하면 평면 기구의 구속 조건은

$$
\lVert\mathbf{R}(\delta)\mathbf{p}-\mathbf{d}(s)\rVert=\ell
$$

이다. $$\mathbf{R}(\delta)$$는 회전 행렬이다. 제곱해서 정리하면 반복 계산 없이 풀린다.

$$
\begin{aligned}
A&=d_xp_x+d_yp_y\\
B&=d_yp_x-d_xp_y\\
C&=\tfrac12\left(\lVert\mathbf{p}\rVert^2+\lVert\mathbf{d}\rVert^2-\ell^2\right)\\
\delta&=\mathrm{atan2}(B,A)\pm\arccos\frac{C}{\sqrt{A^2+B^2}}
\end{aligned}
$$

부호는 $$s=0$$에서 $$\delta=0$$이 되는 쪽을 고른다. 좌우 바퀴를 따로 풀면 두 각이 나오고, 핸들 각에 대한 기울기가 일정하지 않은 것도 이 식에서 나타난다. 실제 현가에서는 킹핀이 기울어 있고 바퀴의 상하 운동과 부싱의 변형으로도 조향각이 변한다. 도면이 있어도 완성차의 각은 측정으로 확인한다.

### 4.2 조향비로 근사하는 방법

기구의 치수를 모르면 전체 조향비 $$n$$을 쓴다. 이 글에서는 핸들 각을 좌우 바퀴 각의 평균 $$\delta_m$$으로 나눈 값으로 정의한다.

$$
n=\frac{\theta}{\delta_m},\qquad \delta_m=\frac{\delta_L+\delta_R}{2}
$$

Aertssen 등은 Nissan Leaf의 앞바퀴를 턴테이블에 올리고 핸들을 약 45° 간격으로 돌리며 두 바퀴의 평균 각에 직선을 맞춰 $$n=17.3$$을 구했다. 직진 주행의 yaw rate를 맞추는 핸들 각 offset은 -2.7°였다.

평균 각과 Ackermann 비율 $$p$$(100 %면 1)를 알면 좌우 각을 나눌 수 있다. $$q=pt/L$$로 놓으면 비율의 정의에서 다음 식이 나온다.

$$
\begin{aligned}
h&=\frac12\left[\arctan\frac q2-\arcsin\frac{q\cos2\delta_m}{\sqrt{4+q^2}}\right]\\[1ex]
\delta_L&=\delta_m+h,\qquad \delta_R=\delta_m-h
\end{aligned}
$$

$$h$$는 $$\delta_m$$의 부호와 관계없이 $$p>0$$이면 양이고, 직진에서 0이다. 왼쪽으로 돌면 왼쪽 바퀴의 크기가 커지고 오른쪽으로 돌면 오른쪽 바퀴의 크기가 커진다.

### 4.3 변환 오차

핸들 각을 조향비로 나눈 $$\delta_m$$을 그대로 bicycle 모델에 넣으면 $$\cot$$ 평균과 산술 평균의 차이만큼 틀린다. 다음은 그 크기다.

| 핸들 각 | 평균 $$\delta_m$$ | $$\delta$$, 비율 100 % | $$\delta$$, 비율 0 % | $$\delta_m-\delta$$, 100 % | $$\delta_m-\delta$$, 0 % |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 90° | 5.20° | 5.20° | 5.21° | 0.00° | 0.00° |
| 180° | 10.40° | 10.38° | 10.43° | 0.03° | -0.03° |
| 270° | 15.61° | 15.52° | 15.70° | 0.09° | -0.10° |
| 360° | 20.81° | 20.62° | 21.04° | 0.19° | -0.23° |
| 450° | 26.01° | 25.67° | 26.46° | 0.35° | -0.44° |

_표 8. 평균 각을 bicycle 조향각으로 쓸 때의 오차. 조향비 17.3과 표 3의 치수를 넣은 계산값이다. 비율 0 %의 $$\delta$$는 2.2절의 두 곡률을 평균해 구했다._

좌우 평균을 쓰는 오차는 크게 꺾어도 0.5°를 넘지 않는다. 한쪽 바퀴의 각만 쓰면 오차가 훨씬 크다. $$\delta=20^\circ$$일 때 안쪽 바퀴의 각을 넣으면 곡률이 11.6 % 크게, 바깥쪽을 넣으면 9.4 % 작게 나온다. 평균을 쓰면 1 %다. 각도 센서가 한쪽 바퀴에만 있으면 2.2절의 역산식으로 바꾼다.

영점의 영향은 직진에서도 쌓인다. 핸들 각 2.7°는 바퀴 각 0.16°이고, 보정하지 않고 100 m를 직진했다고 계산하면 heading이 5.8° 틀린다.

### 4.4 실측 표의 계산

저속 정상 선회에서 뒤축 가운데의 속도 $$v_r$$과 yaw rate $$r$$을 측정하면 곡률은 $$\kappa=r/v_r$$이고, 그때의 bicycle 조향각은 $$\delta=\arctan(L\kappa)$$다. 핸들 각마다 이 값을 구해 표로 두면 조향비의 변화, 좌우 비대칭, 기구의 오차가 모두 들어간다. 영점은 $$\kappa=0$$이 되는 핸들 각이다. 속도가 오르면 understeer가 섞이므로 곡률이 속도에 따라 달라지지 않는 범위의 자료만 쓴다. 조향비와 cornering stiffness를 구하는 시험은 [차량 모델 파라미터 추정과 시험 검증]({% post_url 2026-12-26-vdyn-13-parameter-id %})에서 다룬다.

## 5. 속도와 횡가속도의 영향

### 5.1 Ackermann angle과 understeer 식

작은 각에서 $$\tan\delta=L/R$$은 $$\delta\approx L/R$$이 된다. 이 $$L/R$$을 Ackermann angle이라고 부른다. Bicycle 모델의 각이며 좌우 바퀴의 차이와는 관계가 없다. 속도가 오르면 앞뒤 타이어의 slip angle 차이가 더해진다.

$$
\delta=\frac{L}{R}+K_{us}a_y
$$

첫 항은 기하로 정해지는 각이고, 둘째 항은 understeer gradient $$K_{us}$$와 횡가속도 $$a_y$$로 정해지는 보정이다. 유도는 [2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})에서 다룬다.

Aertssen 등이 Leaf에서 추정한 질량 1590 kg, 축당 cornering stiffness 앞 70, 뒤 106 kN/rad를 넣으면 $$K_{us}$$는 0.36°/(m/s²)다. 속도 10 m/s로 반경 33.3 m를 돌면 횡가속도는 3 m/s²이고, $$L/R$$은 4.6°, 둘째 항은 1.1°다. 이 조건에서 좌우 각도 차는 0.2°, 산술 평균의 오차는 0.01° 아래다. 차선 유지 속도에서는 Ackermann 기구의 오차보다 understeer 보정이 훨씬 크다.

### 5.2 Slip angle이 같아지는 각도 차

횡력을 내려면 뒷바퀴에도 slip angle $$\alpha_r$$이 생긴다. 그러면 회전 중심은 뒤축의 연장선에서 앞쪽으로 $$R\alpha_r$$만큼 옮겨 간다. 앞축에서 본 거리가 $$L$$에서 $$L-R\alpha_r$$로 줄어, 좌우 앞바퀴가 지나는 방향의 차이도 준다. 앞바퀴의 조향각은 이 방향에 slip angle을 더한 값이다. 두 앞바퀴의 slip angle을 같게 하는 각도 차는 작은 각에서

$$
\begin{aligned}
\delta_i-\delta_o&\approx\frac{tL}{R^2}\left(1-\frac{V^2}{V_p^2}\right)\\[1ex]
V_p&=L\sqrt{\frac{C_{\alpha r}}{m\,l_f}}
\end{aligned}
$$

이다. 선형 타이어에서 $$C_{\alpha r}\alpha_r=ml_fV^2/(LR)$$를 넣은 결과이며, $$C_{\alpha r}$$은 축당 cornering stiffness, $$l_f$$는 CG에서 앞축까지의 거리다. 정지에 가까우면 Ackermann 조건과 같고, $$V_p$$에서는 parallel 조향이 두 slip angle을 같게 한다. 더 빠르면 바깥쪽을 더 꺾어야 한다. 위의 Leaf 값으로 계산한 $$V_p$$는 20.3 m/s(73 km/h)다. 10 m/s에서도 필요한 각도 차는 Ackermann 조건의 76 %로 준다.

![반경에 따른 각도 차와 속도에 따른 비](/assets/img/vdyn-16-ackermann/demand.svg){: width="820" }
_그림 3. 왼쪽은 표 3의 치수로 계산한 Ackermann 조건의 좌우 각도 차다. 오른쪽은 두 앞바퀴의 slip angle을 같게 하는 각도 차를 Ackermann 조건의 각도 차로 나눈 값이다._

### 5.3 하중 이동과 타이어 특성

선회하면 하중이 바깥쪽 바퀴로 옮겨 간다. Brush 모델에서 횡력이 포화되는 slip angle은 다음과 같다.

$$
\tan\alpha_{sl}=\frac{3\mu F_z}{C_\alpha}
$$

$$C_\alpha$$는 바퀴당 cornering stiffness, $$\mu$$는 마찰계수, $$F_z$$는 수직 하중이다. $$C_\alpha$$는 하중에 비례하는 것보다 느리게 늘어나므로, $$\mu$$의 감소가 이보다 작으면 하중이 큰 바깥쪽 바퀴의 $$\alpha_{sl}$$이 더 크다. 두 앞바퀴의 최대 횡력을 함께 쓰려면 바깥쪽의 slip angle이 더 커야 하고, 필요한 $$\delta_i-\delta_o$$는 5.2절의 값보다 작아진다. 일부 경주용 차가 anti-Ackermann을 쓰는 이유 가운데 하나다. 식의 유도와 하중에 따른 $$C_\alpha$$는 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %}), 하중 이동의 식은 [휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})에서 다룬다.

반경 50 m가 넘는 곡선에서는 Ackermann 조건의 각도 차가 0.1°보다 작다. 이 크기는 toe 설정이나 조향계의 변형과 비슷하거나 작을 수 있어, 네 바퀴 모델에서도 비율보다 실측한 조향각과 하중 이동을 먼저 맞춘다.

## 6. 바퀴별 속도와 구현

### 6.1 바퀴별 속도

회전 중심을 알면 각 바퀴의 속도는 중심까지의 거리에 비례한다. $$v_r$$은 뒤축 가운데의 속도, $$t_f$$와 $$t_r$$은 앞뒤 윤거다. 위쪽 부호가 왼쪽 바퀴다.

$$
\begin{aligned}
v_{RL},\,v_{RR}&=v_r\left(1\mp\frac{\kappa t_r}{2}\right)\\[1ex]
v_{FL},\,v_{FR}&=v_r\sqrt{\left(1\mp\frac{\kappa t_f}{2}\right)^2+(\kappa L)^2}
\end{aligned}
$$

앞바퀴의 식은 접지점의 속력이다. 킹핀과 바퀴 중심면이 떨어져 있으면 $$t_f$$와 $$t$$가 다르므로, 앞바퀴의 구동 속도에는 접지점 사이의 거리인 $$t_f$$를 쓰고 조향각에는 $$t$$를 쓴다. 바퀴의 회전 속도는 이 값을 구름 반경으로 나눈 것이다.

급선회에서 네 바퀴의 속도는 서로 다르다. 네 바퀴에 같은 속도를 명령하거나 네 바퀴 속도의 평균을 차속으로 쓰면 그만큼 어긋난다. 좌우 구동 모터가 따로 있는 로봇은 위 식으로 속도를 나누고, 승용차는 differential이 이 차이를 만든다.

### 6.2 오도메트리와 ROS 제어기

뒷바퀴 속도에서 heading 변화를 구하는 방법은 둘이다.

$$
\begin{aligned}
v_r&=\frac{v_{RL}+v_{RR}}{2}\\[1ex]
r&=\frac{v_{RR}-v_{RL}}{t_r}\quad\text{(two-track)}\\[1ex]
r&=\frac{v_r\tan\delta}{L}\quad\text{(one-track)}
\end{aligned}
$$

Two-track은 좌우 바퀴의 반경 차이에 민감하다. 뒤 윤거 1.535 m에서 좌우 구름 반경이 1 % 다르면 1 m마다 heading이 0.37° 틀어진다. One-track은 조향각의 영점과 Ackermann 오차에 민감하다. Eising 등(2021)은 승용차의 CAN 신호로 계산한 궤적을 DGPS/IMU와 비교했다.

| 방법 | Heading에 쓰는 신호 | 최소 | 중앙값 | 최대 |
| :---: | :---: | :---: | :---: | :---: |
| Two-track | 좌우 바퀴의 tick | 0.38° | 1.26° | 3.60° |
| One-track | 앞바퀴 조향각 | 5.83° | 11.20° | 33.12° |
| Yaw rate | Yaw rate 센서 | 0.53° | 9.46° | 23.99° |

_표 9. 주행 끝에서의 heading 오차. 24.6~223.3 m 길이의 주행 10개에서 구한 값이다. 출처: Eising 등(2021) Table 2의 $$e_{alig}$$를 요약했다._

저자들은 one-track의 오차가 큰 이유로 앞바퀴 조향각의 부정확함을 들었다. 차량 통신망의 조향각은 두 바퀴의 평균이고, 실제 조향 기구는 Ackermann 조건을 근사할 뿐이라는 설명이다. 조향각으로 오도메트리를 구하려면 4.4절의 표를 쓴다. 바퀴 속도 신호의 분해능과 저속 특성은 따로 확인한다.

ROS 2의 `ackermann_steering_controller`는 앞바퀴 둘을 각각 조향하고 뒷바퀴 둘을 구동하는 로봇에 쓴다. 문서는 앞 윤거를 두 킹핀 사이의 거리로 정의하고, 좌우 조향각을 각각 bicycle 각으로 바꾼 뒤 평균해 오도메트리에 넣는다. 파라미터 `steering_track_width`를 비우면 뒷바퀴의 `traction_track_width`가 대신 들어가므로 킹핀 거리를 따로 적는다. 두 앞바퀴가 링크로 이어져 조향 입력이 하나인 로봇은 bicycle 모델과 같은 명령을 쓴다.

### 6.3 코드와 검산

아래 코드는 핸들 각에서 좌우 조향각과 bicycle 조향각, 선회 반경을 구하고, 표 7의 측정값 두 쌍으로 비율 계산을 검산한다. 마지막으로 네 바퀴의 속도를 구한 뒤 뒷바퀴 속도에서 yaw rate를 역산한다. 핸들 각 0은 영점 보정이 끝난 값이다.

**Python**

```python
from __future__ import annotations

import math
from dataclasses import dataclass


@dataclass(frozen=True)
class Geometry:
    wheelbase: float
    kingpin: float  # 좌우 킹핀 축 사이의 거리 [m]
    track_f: float
    track_r: float


@dataclass(frozen=True)
class Steer:
    left: float
    right: float


def wheel_angles(g: Geometry, kappa: float) -> Steer:
    """뒤축 가운데의 곡률(좌회전이 양)에서 Ackermann 조건의 좌우 각을 구한다."""
    half = 0.5 * kappa * g.kingpin
    return Steer(math.atan2(g.wheelbase * kappa, 1.0 - half), math.atan2(g.wheelbase * kappa, 1.0 + half))


def split_mean(g: Geometry, mean: float, ratio: float) -> Steer:
    """좌우 평균 각과 Ackermann 비율(1이면 100 %)에서 좌우 각을 구한다."""
    q = ratio * g.kingpin / g.wheelbase
    h = 0.5 * (math.atan(0.5 * q) - math.asin(q * math.cos(2.0 * mean) / math.sqrt(4.0 + q * q)))
    return Steer(mean + h, mean - h)


def curvature(g: Geometry, s: Steer) -> float:
    """좌우 바퀴가 각각 가리키는 곡률의 평균."""
    a, b = math.tan(s.left), math.tan(s.right)
    half = 0.5 * g.kingpin
    return 0.5 * (a / (g.wheelbase + half * a) + b / (g.wheelbase - half * b))


def ackermann_ratio(g: Geometry, s: Steer) -> float | None:
    """cot 차 기준의 비율. 직진 부근에서는 정의되지 않는다."""
    if min(abs(s.left), abs(s.right)) < 1.0e-3:
        return None
    return (1.0 / math.tan(s.right) - 1.0 / math.tan(s.left)) * g.wheelbase / g.kingpin


def wheel_speeds(g: Geometry, v_rear: float, kappa: float) -> tuple[float, float, float, float]:
    """접지점의 속력. FL, FR, RL, RR 순서이고 후진이면 음이다."""
    f, r, lk = 0.5 * kappa * g.track_f, 0.5 * kappa * g.track_r, kappa * g.wheelbase
    return (v_rear * math.hypot(1.0 - f, lk), v_rear * math.hypot(1.0 + f, lk),
            v_rear * (1.0 - r), v_rear * (1.0 + r))


LEAF = Geometry(2.700, 1.540, 1.540, 1.535)  # Nissan Leaf ZE0, 킹핀 거리는 앞 윤거로 근사
STEER_RATIO = 17.3  # Aertssen et al. (2026)

print("handwheel left right bicycle radius")
for handwheel in (450.0, 90.0, 0.0, -450.0):
    s = split_mean(LEAF, math.radians(handwheel / STEER_RATIO), 1.0)
    k = curvature(LEAF, s)
    radius = 1.0 / k if abs(k) > 1.0e-9 else math.inf
    angles = (s.left, s.right, math.atan(LEAF.wheelbase * k))
    print(f"{handwheel:.0f} " + " ".join(f"{math.degrees(x):.2f}" for x in angles) + f" {radius:.2f}")

back = wheel_angles(LEAF, math.tan(math.radians(20.0)) / LEAF.wheelbase)
print(f"bicycle 20 -> {math.degrees(back.left):.2f} {math.degrees(back.right):.2f}")

CAR_1_10 = Geometry(0.255, 0.180, 0.180, 0.180)  # 표 7의 차량
for left, right in ((-37.6, -40.7), (38.3, 44.1)):
    value = ackermann_ratio(CAR_1_10, Steer(math.radians(left), math.radians(right)))
    print(f"ratio {100.0 * value:.0f} %" if value is not None else "ratio undefined")

V_REAR = 2.0
k = curvature(LEAF, split_mean(LEAF, math.radians(450.0 / STEER_RATIO), 1.0))
speeds = wheel_speeds(LEAF, V_REAR, k)
print("speeds " + " ".join(f"{x:.3f}" for x in speeds))
print(f"yaw rate {(speeds[3] - speeds[2]) / LEAF.track_r:.4f} {V_REAR * k:.4f}")
```

**C++17**

```cpp
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <optional>

namespace ackermann {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t deg_to_rad{3.14159265358979323846 / 180.0};

struct Geometry {
  float64_t wheelbase{0.0};
  float64_t kingpin{0.0};  // 좌우 킹핀 축 사이의 거리 [m]
  float64_t track_f{0.0};
  float64_t track_r{0.0};
};

struct Steer {
  float64_t left{0.0};
  float64_t right{0.0};
};

struct WheelSpeeds {
  float64_t fl{0.0};
  float64_t fr{0.0};
  float64_t rl{0.0};
  float64_t rr{0.0};
};

// 뒤축 가운데의 곡률(좌회전이 양)에서 Ackermann 조건의 좌우 각을 구한다.
[[nodiscard]] inline Steer wheel_angles(const Geometry& g, const float64_t kappa) noexcept {
  const float64_t half{0.5 * kappa * g.kingpin};
  return Steer{std::atan2(g.wheelbase * kappa, 1.0 - half), std::atan2(g.wheelbase * kappa, 1.0 + half)};
}

// 좌우 평균 각과 Ackermann 비율(1이면 100 %)에서 좌우 각을 구한다.
[[nodiscard]] inline Steer split_mean(const Geometry& g, const float64_t mean, const float64_t ratio) noexcept {
  const float64_t q{(ratio * g.kingpin) / g.wheelbase};
  const float64_t offset{std::asin((q * std::cos(2.0 * mean)) / std::sqrt(4.0 + (q * q)))};
  const float64_t h{0.5 * (std::atan(0.5 * q) - offset)};
  return Steer{mean + h, mean - h};
}

// 좌우 바퀴가 각각 가리키는 곡률의 평균.
[[nodiscard]] inline float64_t curvature(const Geometry& g, const Steer& s) noexcept {
  const float64_t a{std::tan(s.left)};
  const float64_t b{std::tan(s.right)};
  const float64_t half{0.5 * g.kingpin};
  return 0.5 * ((a / (g.wheelbase + (half * a))) + (b / (g.wheelbase - (half * b))));
}

// cot 차 기준의 비율. 직진 부근에서는 정의되지 않는다.
[[nodiscard]] inline std::optional<float64_t> ackermann_ratio(const Geometry& g, const Steer& s) noexcept {
  std::optional<float64_t> result{};
  if (std::min(std::abs(s.left), std::abs(s.right)) >= 1.0e-3) {
    result = (((1.0 / std::tan(s.right)) - (1.0 / std::tan(s.left))) * g.wheelbase) / g.kingpin;
  }
  return result;
}

// 접지점의 속력. 후진이면 음이다.
[[nodiscard]] inline WheelSpeeds wheel_speeds(const Geometry& g, const float64_t v_rear,
                                              const float64_t kappa) noexcept {
  const float64_t f{0.5 * kappa * g.track_f};
  const float64_t r{0.5 * kappa * g.track_r};
  const float64_t lk{kappa * g.wheelbase};
  return WheelSpeeds{v_rear * std::hypot(1.0 - f, lk), v_rear * std::hypot(1.0 + f, lk), v_rear * (1.0 - r),
                     v_rear * (1.0 + r)};
}

constexpr Geometry leaf{2.700, 1.540, 1.540, 1.535};  // Nissan Leaf ZE0, 킹핀 거리는 앞 윤거로 근사
constexpr float64_t steer_ratio{17.3};                // Aertssen et al. (2026)

inline void print_steering() {
  constexpr std::array<float64_t, 4U> handwheels{450.0, 90.0, 0.0, -450.0};
  std::cout << "handwheel left right bicycle radius\n";
  for (const float64_t handwheel : handwheels) {
    const Steer s{split_mean(leaf, (handwheel / steer_ratio) * deg_to_rad, 1.0)};
    const float64_t k{curvature(leaf, s)};
    const float64_t radius{(std::abs(k) > 1.0e-9) ? (1.0 / k) : std::numeric_limits<float64_t>::infinity()};
    std::cout << std::setprecision(0) << handwheel << std::setprecision(2) << ' ' << (s.left / deg_to_rad) << ' '
              << (s.right / deg_to_rad) << ' ' << (std::atan(leaf.wheelbase * k) / deg_to_rad) << ' ' << radius
              << '\n';
  }
  const Steer back{wheel_angles(leaf, std::tan(20.0 * deg_to_rad) / leaf.wheelbase)};
  std::cout << "bicycle 20 -> " << (back.left / deg_to_rad) << ' ' << (back.right / deg_to_rad) << '\n';
}

inline void print_ratio() {
  constexpr Geometry car{0.255, 0.180, 0.180, 0.180};  // 표 7의 차량
  constexpr std::array<Steer, 2U> pairs{Steer{-37.6, -40.7}, Steer{38.3, 44.1}};
  for (const Steer& p : pairs) {
    const std::optional<float64_t> value{
        ackermann_ratio(car, Steer{p.left * deg_to_rad, p.right * deg_to_rad})};
    if (value.has_value()) {
      std::cout << std::setprecision(0) << "ratio " << (100.0 * value.value()) << " %\n";
    } else {
      std::cout << "ratio undefined\n";
    }
  }
}

inline void print_speeds() {
  constexpr float64_t v_rear{2.0};
  const float64_t k{curvature(leaf, split_mean(leaf, (450.0 / steer_ratio) * deg_to_rad, 1.0))};
  const WheelSpeeds v{wheel_speeds(leaf, v_rear, k)};
  std::cout << std::setprecision(3) << "speeds " << v.fl << ' ' << v.fr << ' ' << v.rl << ' ' << v.rr << '\n';
  std::cout << std::setprecision(4) << "yaw rate " << ((v.rr - v.rl) / leaf.track_r) << ' ' << (v_rear * k)
            << '\n';
}

}  // namespace ackermann

int main() {
  try {
    std::cout << std::fixed;
    ackermann::print_steering();
    ackermann::print_ratio();
    ackermann::print_speeds();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

두 프로그램의 출력은 같다.

```text
handwheel left right bicycle radius
450 29.11 22.91 25.67 5.62
90 5.34 5.07 5.20 29.67
0 0.00 0.00 0.00 inf
-450 -22.91 -29.11 -25.67 -5.62
bicycle 20 -> 22.10 18.25
ratio 19 %
ratio -33 %
speeds 1.975 2.469 1.727 2.273
yaw rate 0.3560 0.3560
```

공개 제원을 식에 넣은 계산이며 측정값이 아니다. 핸들을 반대로 돌리면 좌우 각이 서로 바뀌고 부호가 뒤집힌다. 비율은 표 7의 19 %, -33 %와 같다. 핸들 450°에서 뒤축 가운데가 2 m/s로 갈 때 바깥쪽 앞바퀴는 안쪽 뒷바퀴보다 43 % 빠르고, 네 바퀴 속도의 평균은 2.11 m/s로 뒤축 속도보다 5.6 % 크다. 뒷바퀴 속도 차로 역산한 yaw rate는 $$v_r\kappa$$와 같다.

구현을 바꾸면 세 가지를 확인한다. 핸들 각 0에서 두 각이 0이어야 한다. 비율 100 %에서 `split_mean`의 두 각은 `wheel_angles`에 그 곡률을 넣은 결과와 같아야 한다. 후진에서는 곡률의 부호가 그대로이고 속도와 yaw rate의 부호만 바뀌어야 한다.

### 6.4 적용 범위와 주의

- **속도**: Ackermann 식은 slip angle이 작은 저속에서 쓴다. Leaf의 값으로는 10 m/s에서 두 앞바퀴의 slip angle을 같게 하는 각도 차가 이미 24 % 줄어든다. 고속의 조향각은 [2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})의 식으로 보정한다.
- **조향각의 종류**: 신호가 핸들 각, 랙 변위, 한쪽 바퀴 각, 평균 각, bicycle 각 가운데 무엇인지 먼저 확인한다.
- **제한**: 최대 조향각은 바퀴마다 걸린다. 한계를 bicycle 각에 적용하려면 안쪽 바퀴의 최대각을 2.2절의 식으로 바꾼 뒤 비교한다.
- **윤거와 킹핀 거리**: 조향각에는 킹핀 거리, 바퀴 속도에는 윤거를 넣는다.
- **뒷바퀴 조향**: 뒷바퀴를 조향하면 회전 중심이 뒤축의 연장선을 벗어나므로 이 글의 식을 그대로 쓸 수 없다. 앞축에서 회전 중심까지의 종방향 거리로 $$L$$을 바꿔 두 축을 각각 계산한다.
- **0 부근의 비율**: 직진 부근에서는 cot의 차이에 측정 잡음이 크게 섞인다. 표 7의 보고서도 15° 아래의 각은 비율 계산에서 제외했다.

## 정리

- Ackermann 조건은 $$\cot\delta_o-\cot\delta_i=t/L$$이고, bicycle 조향각은 좌우 cot의 평균에 해당한다. 구현에는 부호와 직진을 함께 처리하는 곡률 식을 쓴다.
- 조향 암의 연장선이 뒤축 가운데에서 만나는 trapezoid는 직진 부근에서 필요한 각도 차의 절반만 만든다. Ackermann 비율은 정의와 측정한 각을 함께 적는다.
- Leaf 치수의 계산에서 좌우 평균 각을 bicycle 각으로 쓰는 오차는 핸들 450°에서도 0.5° 아래다. 실제 변환에서는 조향비, 영점, 기구의 오차가 남으므로 저속 선회로 표를 만든다.
- 속도가 오르면 회전 중심이 앞으로 옮겨 가고 하중이 바깥으로 이동해, 필요한 각도 차가 Ackermann 조건보다 작아진다.
- 승용차의 주행 10개에서 조향각으로 구한 heading의 오차는 중앙값 11.2°, 좌우 뒷바퀴 속도로 구한 값은 1.26°였다.

## 참고 자료

- A. J. Aertssen 외, "Short-Horizon Position Accuracy of Single-Track Models: Implications for Motion Planning of Autonomous Vehicles," 2026. [arXiv:2606.14216](https://arxiv.org/abs/2606.14216)
- C. Eising, L.-F. Pereira 외, "2.5D Vehicle Odometry Estimation," 2021. [arXiv:2111.08398](https://arxiv.org/abs/2111.08398)
- Auriga Robotics Team, "Technical Report of Auriga's 1:10 Scale Autonomous Vehicle Robot," 2026. [arXiv:2611.18855](https://arxiv.org/abs/2611.18855)
- W. C. Mitchell, A. Staniforth, I. Scott, "Analysis of Ackermann Steering Geometry," SAE Technical Paper 2006-01-3638, 2006 (초록). <https://saemobilus.sae.org/papers/analysis-ackermann-steering-geometry-2006-01-3638>
- Nissan, "2012 Nissan LEAF Specifications." <https://canada.nissannews.com/en-CA/releases/2012-nissan-leaf-specifications-3>
- ros2_controllers, "Wheeled Mobile Robot Kinematics." <https://control.ros.org/master/doc/ros2_controllers/doc/mobile_robot_kinematics.html>
- ros2_controllers, "ackermann_steering_controller." <https://control.ros.org/master/doc/ros2_controllers/ackermann_steering_controller/doc/userdoc.html>
- ROS `ackermann_msgs`, `AckermannDrive.msg`. <https://github.com/ros-drivers/ackermann_msgs>
- Skill-Lync, "Ackermann Steering Calculator"(각도 차 기준의 비율). <https://skill-lync.com/tools/steering-geometry-calculator>
- Wikipedia, "Ackermann steering geometry"(작도법, 경주용 차의 reverse Ackermann). <https://en.wikipedia.org/wiki/Ackermann_steering_geometry>
- ISO 8855:2011, *Road vehicles — Vehicle dynamics and road-holding ability — Vocabulary*

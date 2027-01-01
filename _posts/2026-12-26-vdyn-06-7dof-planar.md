---
title: "7DoF Vehicle 모델의 운동방정식과 wheel 회전"
title_only: true
description: "차체의 종·횡·yaw 운동과 네 바퀴의 회전을 함께 푸는 7DoF 모델의 운동방정식과 준정적 load transfer를 유도하고, 실차 측정과 비교한 하중 오차와 적분 간격을 정리한다."
date: 2026-12-26 19:29:00 +0900
categories: [차량 동역학, Vehicle 모델]
group: Multi-DoF 모델
tags: [vehicle-dynamics, 7dof, wheel-slip, load-transfer, abs, esc, torque-vectoring]
series: vdyn
series_order: 6
math: true
---

> **이 글의 내용**
>
> - **목적**: 7DoF 평면 모델의 운동방정식과 load transfer 식, 실차 측정과 비교한 정확도를 설명한다.
> - **대상**: ABS, ESC, torque vectoring의 제어기나 시뮬레이션을 만드는 사람
> - **다루는 내용**
>   1. **권장 모델과 구조**: 7DoF를 쓰는 경우와 이유, single-track 모델과의 차이
>   2. **운동방정식**: 차체와 바퀴의 운동, 가속도에서 구하는 수직 하중
>   3. **바퀴별 토크가 만드는 yaw moment**: 제동하는 바퀴에 따른 모멘트의 방향
>   4. **구현**: 바퀴 회전이 정하는 적분 간격과 계산 코드
>   5. **정확도와 유효 범위**: 실차 측정과 비교한 오차, 모델이 맞지 않는 조건
> - **기준 자료**: ISO 8855, Viehweger 등(2019)과 Bou Ghosn 등(2025)의 실차 자료, CommonRoad vehicle models 3.0.2의 차량 파라미터
{: .prompt-summary }

ABS는 바퀴 하나의 제동 압력을 조절하고, ESC는 네 바퀴 중 하나를 골라 제동해 yaw moment를 만든다. 앞뒤 축을 바퀴 하나씩으로 묶은 모델에는 이런 입력을 넣을 수 없다. 네 바퀴를 나누면 바퀴마다 수직 하중이 필요하고, 7DoF 모델은 이것을 가속도로 계산한다.

이 글의 7DoF는 차체의 종·횡·yaw 3DoF와 바퀴 회전 4DoF이며 상하 운동은 없다. 승차감 해석에서 7DoF라고 부르는, 차체의 상하·pitch·roll과 네 바퀴의 상하 운동을 푸는 모델은 [Quarter, half, full car 승차감 모델]({% post_url 2026-12-26-vdyn-08-quarter-half-car %})에서 다룬다.

## 1. 권장 모델과 구조

**바퀴별 토크나 제동 압력이 입력이면 7DoF 평면 모델을 쓴다. 횡속도나 sideslip angle만 필요하면 앞뒤 축을 바퀴 하나씩으로 묶은 single-track 모델을 쓴다.** 네 바퀴를 따로 두어야 바퀴마다 slip ratio(바퀴가 구르는 속도와 접지점 속도의 차이를 나타내는 비)와 yaw moment를 계산할 수 있다.

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| --- | :---: | --- |
| 바퀴별 토크나 제동 압력이 입력이다 | 7DoF | 바퀴마다 slip ratio와 yaw moment를 계산한다 |
| 횡속도나 sideslip angle만 필요하다 | Single-track ([비선형 single-track 모델과 마찰 한계]({% post_url 2026-12-26-vdyn-04-nonlinear-single-track %})) | 네 바퀴로 나눠도 $$v_y$$ 예측이 거의 같았다 |
| Roll 고유진동수에 가까운 조향을 넣는다 | 8DoF ([Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %})) | 7DoF는 load transfer의 지연을 나타내지 못한다 |
| 급제동 초기나 거친 노면의 하중을 본다 | 14DoF ([14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})) | 상하 운동이 있어야 접지력의 변동이 나온다 |

_표 1. 상황에 따른 모델._

측정한 바퀴 속도를 두 모델에 똑같이 넣은 실차 비교에서 yaw rate 오차는 24~31 % 줄었지만 횡속도 $$v_y$$의 오차는 거의 같고 종속도 $$v_x$$의 오차는 오히려 커졌다(5.2절). 급조향과 거친 노면에서는 load transfer(가감속과 선회로 바퀴 하중이 옮겨 가는 것)를 가속도만으로 구하는 방식이 맞지 않으므로 roll이나 상하 운동을 상태로 둔 모델이 낫다.

### 1.2 Single-track 모델과의 차이

종방향 힘을 축 단위의 지령으로 넣는 single-track 모델은 [비선형 single-track 모델과 마찰 한계]({% post_url 2026-12-26-vdyn-04-nonlinear-single-track %})에서 다룬다. 7DoF 모델은 여기에 토크에서 바퀴 속도, slip ratio, 타이어 힘으로 이어지는 과정과, 좌우 바퀴의 하중과 접지점 속도 차이를 더한다.

| 구분 | 항목 | Single-track | 7DoF 평면 |
| :---: | :---: | :---: | :---: |
| 구조 | 바퀴 | 축마다 하나로 묶음 | 네 바퀴를 따로 둠 |
| | 종방향 힘 | 축 단위의 지령 | 토크에서 바퀴 속도와 slip ratio를 거쳐 계산 |
| | 바퀴별 토크와 제동 압력 | 넣을 수 없음 | 입력으로 사용 |
| | 종력이 만드는 yaw moment | 없음 | 좌우 바퀴의 종력 차이로 생김 |
| 예측 오차 | Yaw rate | 0.0091 rad/s | 0.0063 rad/s |
| | $$v_y$$ | 0.019 m/s | 0.018 m/s |
| | $$v_x$$ | 0.034 m/s | 0.041 m/s |

_표 2. 두 모델의 차이. 예측 오차는 5.2절의 실차 자료 가운데 최대 횡가속도 0.5 g 초과 구간이다. 두 모델 모두 측정한 바퀴 속도를 입력으로 받아, 바퀴 회전을 푸는 효과는 들어 있지 않다._

### 1.3 상태와 가정

![7DoF 모델에서 네 바퀴에 작용하는 힘과 바퀴의 회전 평형](/assets/img/vdyn-06-7dof-planar/structure.svg){: width="820" }
_그림 1. 모델에 쓰는 힘과 기호. 타이어 힘은 바퀴 좌표계로 구한 뒤 조향각만큼 회전해 차체 좌표계로 옮긴다._

상태는 차체의 $$v_x,\ v_y,\ r$$과 네 바퀴의 회전 속도 $$\omega_i$$다. 좌표는 ISO 8855를 따라 x 전방, y 좌측이고 yaw rate $$r$$과 조향각 $$\delta$$는 반시계 방향이 양이다. 바퀴 순서는 FL, FR, RL, RR이다.

- 노면은 평탄하고 차체의 상하·roll·pitch 운동은 없다.
- 수직 하중은 그 순간의 가속도에 비례해 즉시 옮겨 간다. 앞뒤 분배는 축별 roll stiffness의 비로 정한다.
- 타이어 힘은 slip에 바로 따라온다. Relaxation length에 의한 지연, 복원 모멘트, 구름 저항, 공기 저항은 없다.
- 타이어의 유효 구름 반경은 정하중 반경 $$R$$과 같고 일정하다.

## 2. 운동방정식

### 2.1 차체의 운동

바퀴 $$i$$의 위치를 $$(x_i,\ y_i)$$라고 하면 $$x_i$$는 앞바퀴가 $$l_f$$, 뒷바퀴가 $$-l_r$$이고, $$y_i$$는 좌측이 $$+t/2$$, 우측이 $$-t/2$$다. 바퀴 좌표계의 힘 $$F_{x,i}$$, $$F_{y,i}$$를 차체 좌표계로 옮기면 다음과 같다. 뒷바퀴는 $$\delta_i=0$$이다.

$$
\begin{aligned}
F_{X,i}&=F_{x,i}\cos\delta_i-F_{y,i}\sin\delta_i\\
F_{Y,i}&=F_{x,i}\sin\delta_i+F_{y,i}\cos\delta_i
\end{aligned}
$$

회전하는 좌표계에서 본 가속도에는 원심 항이 붙으므로 차체의 운동방정식은

$$
\begin{aligned}
m(\dot v_x-rv_y)&=\sum_iF_{X,i}\\
m(\dot v_y+rv_x)&=\sum_iF_{Y,i}\\
I_z\dot r&=\sum_i\left(x_iF_{Y,i}-y_iF_{X,i}\right)
\end{aligned}
$$

이다. Yaw 방정식의 $$-y_iF_{X,i}$$가 single-track 모델에 없던 항이다. 우측 바퀴는 $$y_i<0$$이므로 우측의 구동력은 양의 yaw moment를, 우측의 제동력은 음의 yaw moment를 만든다.

### 2.2 바퀴의 회전과 slip

바퀴 하나의 회전 평형은 구동 토크 $$T_{d,i}$$, 제동 토크 $$T_{b,i}$$, 타이어 종력이 정한다.

$$
I_w\dot\omega_i=T_{d,i}-T_{b,i}\,\mathrm{sgn}(\omega_i)-RF_{x,i}
$$

제동 토크는 회전을 막는 방향으로만 작용한다. 부호 함수를 그대로 쓰면 잠긴 바퀴에서 적분이 진동하므로 $$\tanh(\omega_i/\omega_0)$$로 바꿔 쓰는 방법이 있다. 대신 잠긴 바퀴도 아주 느리게 돌아서 slip ratio가 정확히 -1이 되지는 않는다.

접지점의 속도는 바퀴마다 다르다. 차체 좌표계로 $$u_{x,i}=v_x-y_ir$$, $$u_{y,i}=v_y+x_ir$$이고, 이것을 조향각만큼 회전해 바퀴 좌표계의 속도를 얻는다.

$$
\begin{aligned}
v^w_{x,i}&=u_{x,i}\cos\delta_i+u_{y,i}\sin\delta_i\\
v^w_{y,i}&=-u_{x,i}\sin\delta_i+u_{y,i}\cos\delta_i
\end{aligned}
$$

Slip ratio와 slip angle은 다음과 같이 정의한다. $$\varepsilon$$은 저속에서 분모가 0이 되는 것을 막는 작은 속도다.

$$
\begin{aligned}
\kappa_i&=\frac{\omega_iR-v^w_{x,i}}{\max(\lvert v^w_{x,i}\rvert,\ \lvert\omega_iR\rvert,\ \varepsilon)}\\
\alpha_i&=-\mathrm{atan2}\!\left(v^w_{y,i},\ \max(\lvert v^w_{x,i}\rvert,\varepsilon)\right)
\end{aligned}
$$

$$\kappa$$는 제동에서 음, 구동에서 양이고, $$\alpha$$가 양이면 횡력이 좌측으로 작용한다. ISO 8855의 slip angle과는 부호가 반대다. 두 slip을 함께 받는 combined slip 타이어 모델은 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %})에서 다룬다.

### 2.3 준정적 수직 하중

종방향 load transfer는 강체의 모멘트 평형에서 나온다. 감속하면 $$a_x<0$$이고 바퀴 하나당 $$-ma_xh/(2L)$$만큼 앞바퀴로 옮겨 간다.

횡방향은 roll을 포함한 식에서 출발한다. 이 식의 유도는 [Yaw-roll 모델과 rollover 지표]({% post_url 2026-12-26-vdyn-05-yaw-roll %})에서 다룬다. $$\phi$$는 roll angle(좌선회에서 양), $$p$$는 roll rate, $$t_i$$는 축 $$i$$의 윤거, $$m_{si}$$는 그 축이 받치는 sprung mass, $$h_{ri}$$는 roll center 높이, $$K_{\phi i}$$와 $$C_{\phi i}$$는 축별 roll stiffness와 감쇠다. $$m_{ui}$$는 바퀴 하나의 unsprung mass이고, 그 CG 높이는 바퀴 반경 $$R$$로 둔다.

$$
\begin{aligned}
\Delta F_{z,i}\,t_i&=m_{si}h_{ri}a_{ys}+2m_{ui}Ra_{yu}\\
&\quad+K_{\phi i}\phi+C_{\phi i}p
\end{aligned}
$$

이 모델에는 $$\phi$$와 $$p$$가 없으므로 roll이 곧바로 정상값에 도달한다고 본다. $$h_s$$는 roll 축에서 sprung mass CG까지의 높이이고, $$a_{ys}$$와 $$a_{yu}$$는 sprung mass와 unsprung mass의 횡가속도다. $$p=0$$, $$a_{ys}=a_{yu}=a_y$$로 두면 sprung mass의 roll 평형은 $$K_\phi\phi=m_sh_s(a_y+g\phi)$$이고

$$
\phi=\frac{m_sh_sa_y}{K_\phi-m_sgh_s}
$$

이다. 이것을 넣으면 하중이 가속도만의 함수가 된다.

$$
\begin{aligned}
\frac{\Delta F_{z,i}\,t_i}{a_y}&=m_{si}h_{ri}+2m_{ui}R\\
&\quad+\frac{m_sh_sK_{\phi i}}{K_\phi-m_sgh_s}
\end{aligned}
$$

분모의 $$m_sgh_s$$는 차체가 기울면서 무게중심이 바깥으로 나가는 효과다. 전체 CG 높이 $$h$$를 두 질량의 CG에서 구했다면, 이 항을 제외한 식의 합은 강체의 roll moment와 같은 $$\sum_i\Delta F_{z,i}t_i=mha_y$$가 된다. 항을 넣으면 그보다 $$m_sgh_s\phi$$만큼 커진다. 바퀴별 하중은 다음과 같다. 위쪽 부호가 좌측 바퀴다.

$$
\begin{aligned}
F_{z,FL},\,F_{z,FR}&=F_{z0,f}-\frac{ma_xh}{2L}\mp\Delta F_{z,f}\\
F_{z,RL},\,F_{z,RR}&=F_{z0,r}+\frac{ma_xh}{2L}\mp\Delta F_{z,r}
\end{aligned}
$$

시뮬레이션에서는 이 식에 순환이 생긴다. 하중은 가속도에서, 가속도는 타이어 힘에서, 타이어 힘은 하중에서 나온다. 이전 스텝의 가속도를 쓰면 결과가 스텝 크기에 따라 달라지고 적분기의 차수도 떨어진다. 하중, 타이어 힘, 가속도를 차례로 다시 계산하는 고정점 반복을 스텝마다 돌리는 편이 안전하다. 가속도를 IMU로 측정하는 추정기에서는 순환이 없다.

## 3. 바퀴별 토크가 만드는 yaw moment

한 바퀴를 제동하면 두 가지가 동시에 일어난다. 종력이 윤거의 절반을 팔로 yaw moment를 만들고, 복합 slip 때문에 그 바퀴의 횡력이 줄면서 $$x_iF_{Y,i}$$가 변한다. 좌선회에서 바퀴마다 두 효과의 방향을 따지면 다음과 같다.

| 제동하는 바퀴 | 종력의 모멘트 | 횡력 감소의 모멘트 | 합 |
| :---: | :---: | :---: | :---: |
| 바깥쪽 앞(FR) | 선회를 폄 | 선회를 폄 | 항상 선회를 폄 |
| 안쪽 뒤(RL) | 선회 안쪽 | 선회 안쪽 | 항상 선회 안쪽 |
| 안쪽 앞(FL) | 선회 안쪽 | 선회를 폄 | slip에 따라 다름 |
| 바깥쪽 뒤(RR) | 선회를 폄 | 선회 안쪽 | slip에 따라 다름 |

_표 3. 좌선회에서 한 바퀴를 제동할 때 생기는 yaw moment의 방향._

ESC가 oversteer에서 바깥쪽 앞바퀴를, understeer에서 안쪽 뒷바퀴를 주로 고르는 이유는 두 효과의 방향이 같아 slip이 커져도 yaw moment의 부호가 바뀌지 않기 때문이다.

구동 토크를 좌우로 나누는 torque vectoring도 같은 식으로 본다. 한 축에서 우측 토크를 $$\Delta T$$만큼 늘리고 좌측을 같은 만큼 줄이면, 바퀴 속도가 일정하고 타이어가 포화하지 않는 한 yaw moment는 다음과 같다.

$$
\Delta M_z=\frac{t}{R}\Delta T
$$

## 4. 구현

### 4.1 적분 간격

바퀴의 회전은 차체보다 훨씬 빠르다. 작은 slip에서 $$F_x\approx C_\kappa(\omega R-v_x)/v_x$$이므로 회전 속도의 감쇠율은 다음과 같다.

$$
\lambda_w\approx\frac{C_\kappa R^2}{I_wv_x}
$$

4차 Runge-Kutta(RK4)는 음의 실수축에서 $$\lambda\Delta t<2.785$$일 때 안정하므로 간격은 $$2.785/\lambda_w$$보다 작아야 한다. 한계가 속도에 비례하므로 느릴수록 간격을 줄여야 한다. 정지 직전까지 계산하려면 implicit 적분기를 쓰거나, 저속에서 바퀴 회전을 떼어 내고 kinematic 모델로 바꾼다. Kinematic 모델은 [Kinematic bicycle 모델의 유도와 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %})에서 다룬다.

> 스텝을 줄였더니 바퀴 속도의 떨림이 사라졌다면 물리적인 진동이 아니라 적분 불안정이었을 가능성이 크다. 결과를 해석하기 전에 스텝을 절반으로 줄여 같은 값이 나오는지 확인한다.
{: .prompt-warning }

### 4.2 계산 코드

아래 코드는 Viehweger 등이 시험한 compact SUV의 제원(논문의 표 1)을 하중 식에 넣고, 바퀴 힘에서 상태 미분을 구하는 함수를 검산한다. 적분 간격에는 CommonRoad vehicle models 패키지(3.0.2)의 BMW 320i 값(바퀴 관성 1.7 kg m², 반경 0.344 m, 공칭 하중에서 $$C_\kappa=22.303F_z$$)을 썼다. 출력은 공개 파라미터를 식에 넣은 계산이며 측정값이 아니다.

```python
"""7DoF 평면 모델의 하중, 상태 미분, 적분 간격. 바퀴 순서 FL, FR, RL, RR."""
import math

G = 9.81
M, L_F, L_R, T, H = 2442.0, 1.439, 1.236, 1.625, 0.65  # kg, m
K_F, K_R, H_F, H_R = 95300.0, 123400.0, 0.19, 0.07  # N m/rad, m
I_Z, I_W, R = 3231.0, 0.9, 0.343  # kg m^2, m
L = L_F + L_R
X_W = (L_F, L_F, -L_R, -L_R)
Y_W = (T / 2, -T / 2, T / 2, -T / 2)


def loads(a_x, a_y, gravity_roll):
    """준정적 수직 하중. 전체 질량을 sprung mass로 본다."""
    h_s = H - (H_F + ((H_R - H_F) * L_F / L))  # CG에서 roll 축까지
    stiff = K_F + K_R - (M * G * h_s if gravity_roll else 0.0)
    d_f = M * a_y * ((K_F * h_s / stiff) + (L_R / L * H_F)) / T
    d_r = M * a_y * ((K_R * h_s / stiff) + (L_F / L * H_R)) / T
    d_x = M * a_x * H / (2 * L)
    f, r = M * G * L_R / (2 * L), M * G * L_F / (2 * L)
    return (f - d_x - d_f, f - d_x + d_f, r + d_x - d_r, r + d_x + d_r)


def derivative(v, omega_torque, f_x, f_y, delta):
    """v = (v_x, v_y, r). 바퀴 좌표계의 힘에서 (v_x', v_y', r', omega_i')를 구한다."""
    s_x = s_y = s_m = 0.0
    omega_dot = []
    for i in range(4):
        d = delta if i < 2 else 0.0
        fx = (f_x[i] * math.cos(d)) - (f_y[i] * math.sin(d))
        fy = (f_x[i] * math.sin(d)) + (f_y[i] * math.cos(d))
        s_x += fx
        s_y += fy
        s_m += (X_W[i] * fy) - (Y_W[i] * fx)
        omega_dot.append((omega_torque[i] - (R * f_x[i])) / I_W)
    return (s_x / M + v[2] * v[1], s_y / M - v[2] * v[0], s_m / I_Z, *omega_dot)


def rk4_limit(v_x):
    """BMW 320i 앞바퀴의 감쇠율 [1/s]과 RK4 안정 한계 [ms]."""
    f_z = 1093.3 * G * 1.4227 / (2 * (1.1562 + 1.4227))
    rate = 22.303 * f_z * 0.344**2 / (1.7 * v_x)
    return rate, 2785.0 / rate


for name, a_x, a_y, full in (("static", 0, 0, True), ("a_y=4", 0, 4, True),
                             ("a_y=4, no g", 0, 4, False), ("a_x=-4, a_y=4", -4, 4, True)):
    fz = loads(a_x, a_y, full)
    moment = (fz[1] - fz[0] + fz[3] - fz[2]) * T / 2
    print(f"{name}: " + " ".join(f"{f:.0f}" for f in fz) + f" N, roll moment {moment:.0f} N m")
print(f"m h a_y = {M * H * 4:.0f} N m")

dT = 300.0
torque = (0.0, 0.0, -dT, dT)
out = derivative((20.0, 0.0, 0.0), torque, tuple(t / R for t in torque), (0.0,) * 4, 0.0)
print(f"torque vectoring: M_z = {out[2] * I_Z:.1f} N m, r_dot = {out[2]:.3f} rad/s^2")
for v_x in (20.0, 5.0, 1.0):
    rate, limit = rk4_limit(v_x)
    print(f"v = {v_x:.0f} m/s: rate {rate:.0f} 1/s, dt < {limit:.2f} ms")
```

```cpp
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <string_view>

namespace planar7 {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t));
static_assert(std::numeric_limits<float64_t>::is_iec559);

using Wheels = std::array<float64_t, 4U>;  // FL, FR, RL, RR
using Body = std::array<float64_t, 3U>;    // v_x, v_y, r

constexpr float64_t g{9.81};
constexpr float64_t m{2442.0};
constexpr float64_t l_f{1.439};
constexpr float64_t l_r{1.236};
constexpr float64_t l{l_f + l_r};
constexpr float64_t t{1.625};
constexpr float64_t h{0.65};
constexpr float64_t k_f{95300.0};
constexpr float64_t k_r{123400.0};
constexpr float64_t h_f{0.19};
constexpr float64_t h_r{0.07};
constexpr float64_t i_z{3231.0};
constexpr float64_t i_w{0.9};
constexpr float64_t radius{0.343};
constexpr Wheels x_w{l_f, l_f, -l_r, -l_r};
constexpr Wheels y_w{t / 2.0, -t / 2.0, t / 2.0, -t / 2.0};

struct Derivative {
  Body body{};
  Wheels omega{};
};

struct StepLimit {
  float64_t rate{0.0};
  float64_t dt_ms{0.0};
};

[[nodiscard]] inline Wheels loads(const float64_t a_x, const float64_t a_y, const bool gravity_roll) {
  const float64_t h_s{h - (h_f + (((h_r - h_f) * l_f) / l))};
  const float64_t stiff{(k_f + k_r) - (gravity_roll ? (m * g * h_s) : 0.0)};
  const float64_t d_f{(m * a_y * (((k_f * h_s) / stiff) + ((l_r / l) * h_f))) / t};
  const float64_t d_r{(m * a_y * (((k_r * h_s) / stiff) + ((l_f / l) * h_r))) / t};
  const float64_t d_x{(m * a_x * h) / (2.0 * l)};
  const float64_t front{(m * g * l_r) / (2.0 * l)};
  const float64_t rear{(m * g * l_f) / (2.0 * l)};
  return Wheels{(front - d_x) - d_f, (front - d_x) + d_f, (rear + d_x) - d_r, (rear + d_x) + d_r};
}

[[nodiscard]] inline Derivative derivative(const Body& v, const Wheels& torque, const Wheels& f_x,
                                    const Wheels& f_y, const float64_t delta) {
  Derivative out{};
  float64_t s_x{0.0};
  float64_t s_y{0.0};
  float64_t s_m{0.0};
  for (std::size_t i{0U}; i < f_x.size(); ++i) {
    const float64_t d{(i < 2U) ? delta : 0.0};
    const float64_t fx{(f_x.at(i) * std::cos(d)) - (f_y.at(i) * std::sin(d))};
    const float64_t fy{(f_x.at(i) * std::sin(d)) + (f_y.at(i) * std::cos(d))};
    s_x += fx;
    s_y += fy;
    s_m += (x_w.at(i) * fy) - (y_w.at(i) * fx);
    out.omega.at(i) = (torque.at(i) - (radius * f_x.at(i))) / i_w;
  }
  out.body = Body{(s_x / m) + (v.at(2U) * v.at(1U)), (s_y / m) - (v.at(2U) * v.at(0U)), s_m / i_z};
  return out;
}

[[nodiscard]] inline StepLimit rk4_limit(const float64_t v_x) {
  const float64_t f_z{(1093.3 * g * 1.4227) / (2.0 * (1.1562 + 1.4227))};
  const float64_t rate{(22.303 * f_z * (0.344 * 0.344)) / (1.7 * v_x)};
  return StepLimit{rate, 2785.0 / rate};
}

inline void print_case(const std::string_view name, const Wheels& fz) {
  std::cout << name << ':' << std::setprecision(0);
  for (const float64_t f : fz) {
    std::cout << ' ' << f;
  }
  const float64_t moment{(((fz.at(1U) - fz.at(0U)) + (fz.at(3U) - fz.at(2U))) * t) / 2.0};
  std::cout << " N, roll moment " << moment << " N m\n";
}

}  // namespace planar7

int main() {
  std::int32_t status{0};
  try {
    std::cout << std::fixed;
    planar7::print_case("static", planar7::loads(0.0, 0.0, true));
    planar7::print_case("a_y=4", planar7::loads(0.0, 4.0, true));
    planar7::print_case("a_y=4, no g", planar7::loads(0.0, 4.0, false));
    planar7::print_case("a_x=-4, a_y=4", planar7::loads(-4.0, 4.0, true));
    std::cout << "m h a_y = " << (planar7::m * planar7::h * 4.0) << " N m\n";

    constexpr planar7::float64_t d_t{300.0};
    constexpr planar7::float64_t f{d_t / planar7::radius};
    const planar7::Derivative out{planar7::derivative(
        planar7::Body{20.0, 0.0, 0.0}, planar7::Wheels{0.0, 0.0, -d_t, d_t},
        planar7::Wheels{0.0, 0.0, -f, f}, planar7::Wheels{}, 0.0)};
    const planar7::float64_t r_dot{out.body.at(2U)};
    std::cout << std::setprecision(1) << "torque vectoring: M_z = " << (r_dot * planar7::i_z)
              << std::setprecision(3) << " N m, r_dot = " << r_dot << " rad/s^2\n";
    constexpr std::array<planar7::float64_t, 3U> speeds{20.0, 5.0, 1.0};
    for (const planar7::float64_t v_x : speeds) {
      const planar7::StepLimit limit{planar7::rk4_limit(v_x)};
      std::cout << std::setprecision(0) << "v = " << v_x << " m/s: rate " << limit.rate
                << std::setprecision(2) << " 1/s, dt < " << limit.dt_ms << " ms\n";
    }
  } catch (...) {
    status = 1;
  }
  return status;
}
```

Python과 C++의 출력은 같다.

```text
static: 5535 5535 6443 6443 N, roll moment 0 N m
a_y=4: 3549 7520 4330 8557 N, roll moment 6662 N m
a_y=4, no g: 3633 7436 4438 8449 N, roll moment 6349 N m
a_x=-4, a_y=4: 4736 8707 3143 7371 N, roll moment 6662 N m
m h a_y = 6349 N m
torque vectoring: M_z = 1421.3 N m, r_dot = 0.440 rad/s^2
v = 20 m/s: rate 230 1/s, dt < 12.13 ms
v = 5 m/s: rate 919 1/s, dt < 3.03 ms
v = 1 m/s: rate 4593 1/s, dt < 0.61 ms
```

횡가속도 4 m/s²에서 앞축은 안쪽과 바깥쪽 하중이 두 배 넘게 차이 난다. 무게중심이 바깥으로 나가는 항을 제외하면 roll moment가 $$mha_y$$와 같아지고, 넣으면 5 % 커진다. 같은 횡가속도에서 4 m/s²로 제동하면 안쪽 뒷바퀴가 3143 N으로 가장 가볍다. 네 바퀴에 비슷한 제동력을 걸면 먼저 잠기는 바퀴가 여기다. RK4 한계는 20 m/s에서 12 ms지만 1 m/s에서는 0.6 ms까지 내려간다.

구현을 점검할 때는 다음을 본다. 조향과 토크를 0으로 두면 모든 상태가 그대로 유지되어야 한다. 조향 부호를 바꾸면 좌우 바퀴의 결과가 서로 바뀌어야 한다. 네 바퀴 하중의 합은 항상 $$mg$$여야 한다.

## 5. 정확도와 유효 범위

### 5.1 수직 하중의 오차

Viehweger 등은 compact SUV로 시험장을 돌며 2.3절과 같은 꼴의 식으로 네 바퀴 하중을 계산하고, 뒷바퀴에 단 wheel force transducer의 측정값과 비교했다. 입력은 측정한 가속도이고, 축별 roll stiffness는 하중 측정값에 맞춰 조정했다. Unsprung mass를 따로 나누지 않고 전체 질량을 sprung mass처럼 다룬 점이 2.3절의 식과 다르다.

| 주행 | $$F_z$$ RMSE | $$F_z$$ 최대 오차 |
| :---: | :---: | :---: |
| 느린 랩 | 348 N | 6906 N |
| 빠른 랩 | 625 N | 7258 N |

_표 4. 준정적 load transfer 식의 수직 하중 오차(Viehweger 등의 표 5, 6)._

이 차량의 뒷바퀴 정하중은 4.2절의 계산으로 약 6443 N이므로 RMSE는 그 5~10 %다. 최대 오차는 정하중과 비슷하다. 논문은 이 값의 원인을 따로 설명하지 않지만, 주행로에는 돌을 깐 코너와 언덕 구간이 있었고 차체 가속도만 받는 식은 노면 요철로 생기는 하중 변동을 원리적으로 낼 수 없다. 저자들도 결과가 질량, 치수, 현가 특성의 정확도에 크게 좌우된다고 적었다.

### 5.2 상태 예측의 오차

Bou Ghosn 등은 실차로 달린 28개 궤적, 약 45분의 데이터에서 0.02초 뒤 상태를 예측한 오차를 모델별로 비교했다. 두 모델 모두 Pacejka 타이어를 쓰고 측정한 바퀴 속도를 입력으로 받았다. 바퀴 회전은 풀지 않았으므로 두 모델의 차이는 좌우 바퀴의 속도와 하중을 나눈 효과다.

| 평균 절대 오차 | 최대 횡가속도 | Bicycle | 네 바퀴 |
| :---: | :---: | :---: | :---: |
| Yaw rate [rad/s] | 0.5 g 미만 | 0.0082 | 0.0062 |
| | 0.5 g 초과 | 0.0091 | 0.0063 |
| $$v_y$$ [m/s] | 0.5 g 미만 | 0.013 | 0.012 |
| | 0.5 g 초과 | 0.019 | 0.018 |
| $$v_x$$ [m/s] | 0.5 g 미만 | 0.026 | 0.035 |
| | 0.5 g 초과 | 0.034 | 0.041 |

_표 5. 같은 타이어 모델에서 bicycle과 네 바퀴 모델의 한 스텝 예측 오차(Bou Ghosn 등의 표 V)._

Yaw rate 오차는 24~31 % 줄었지만 $$v_y$$는 거의 같고 $$v_x$$는 오히려 커졌다.

### 5.3 유효 범위와 한계

- 하중이 가속도를 지연 없이 따라간다. 실제로는 차체가 기울어야 스프링이 하중을 옮기므로 급조향에서 load transfer가 늦고 정상값을 넘기도 한다. Roll을 상태로 넣은 모델은 [Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %})에서 다룬다.
- Pitch도 준정적이다. 급제동 초기의 하중 변동과 거친 노면에서 접지력이 변하는 상황은 상하 운동이 있는 모델이 필요하다. 이 모델은 [14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})에서 다룬다.
- 하중이 음수로 나오면 바퀴가 들린 것이다. 0으로 자르면 네 바퀴 하중의 합이 $$mg$$와 달라지므로, 합을 기록해 두면 모델이 범위를 벗어난 시점을 알 수 있다.
- Relaxation length가 없어 ABS처럼 빠르게 변하는 제동 입력에서는 힘이 실제보다 빨리 반응한다. 제어기의 이득을 이 모델로만 정하면 실제 차량에서 진동할 수 있다.

## 정리

- 7DoF 평면 모델은 종·횡·yaw 운동과 네 바퀴의 회전을 함께 풀어 slip ratio를 결과로 얻는다. 바퀴별 토크나 압력이 입력일 때 쓴다.
- 준정적 load transfer 식의 실차 오차는 뒷바퀴 하중 기준 RMSE 348~625 N이었다. 최대 오차는 6906~7258 N으로 정하중과 비슷하다.
- 좌우 바퀴를 나누면 yaw rate 예측은 좋아졌지만 $$v_y$$는 거의 같고 $$v_x$$는 나빠졌다.
- 바퀴 회전의 시정수는 속도에 비례하므로 저속일수록 적분 간격을 줄여야 한다.

## 참고 자료

- M. Viehweger et al., "Vehicle State and Tyre Force Estimation: Demonstrations and Guidelines," 저자 원고, 2019. [KU Leuven 공개본](https://lirias.kuleuven.be/retrieve/559407)
- A. Bou Ghosn, P. Polack, A. de La Fortelle, "Model Validity in Observers: When to Increase the Complexity of Your Model?," 2025. [arXiv:2502.05479](https://arxiv.org/abs/2502.05479)
- CommonRoad vehicle models 3.0.2, `parameters_vehicle2.yaml`, `parameters_tire.yaml`. <https://pypi.org/project/commonroad-vehicle-models/>
- ISO 8855:2011, *Road vehicles — Vehicle dynamics and road-holding ability — Vocabulary*
- H. B. Pacejka, *Tire and Vehicle Dynamics*, 3rd ed., Butterworth-Heinemann, 2012

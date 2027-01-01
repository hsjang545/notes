---
title: "Kinematic Bicycle 모델의 운동방정식과 유효 범위"
title_only: true
description: "미끄럼 없는 구름 조건에서 kinematic bicycle 모델을 유도하고, 뒤축과 CG 기준점, understeer에 따른 오차, 실차 데이터로 비교한 예측 오차, 이산화 방법을 정리한다."
date: 2026-12-26 19:25:00 +0900
categories: [차량 동역학, Vehicle 모델]
group: Bicycle 모델
tags: [kinematic-bicycle, ackermann, vehicle-model, discretization, path-tracking]
series: vdyn
series_order: 2
math: true
---

> **이 글의 내용**
>
> - **목적**: Kinematic bicycle 모델의 식과, 이 모델을 쓸 수 있는 속도와 용도를 설명한다.
> - **대상**: 주차, 경로 계획, 저속 MPC에 쓸 차량 모델을 구현하는 사람
> - **다루는 내용**
>   1. **권장 모델과 이유**: 용도별 권장 모델과 dynamic 모델과의 차이
>   2. **운동방정식**: 뒤축과 CG 기준의 식, 모델에 넣을 조향각
>   3. **유효 범위**: Understeer와 실차 시험에 나타난 예측 오차
>   4. **구현**: 이산화 방법과 기준점 확인
> - **기준 자료**: ISO 8855:2011(좌표계), Kong 등(2015)의 실차 시험, Plank(2007)의 정상 선회 시험
{: .prompt-summary }

Kinematic bicycle 모델은 축거와 조향각만으로 차량의 움직임을 예측한다. 질량과 타이어 값이 필요 없고 정지 상태에서도 계산할 수 있어 주차, 경로 계획, 저속 MPC에 많이 쓰인다. 타이어의 미끄럼을 무시하므로 속도가 올라가면 예측이 실제 움직임과 어긋난다.

## 1. 권장 모델과 이유

**경로 계획과 되먹임이 있는 경로 추종에는 kinematic 모델을 쓰고, sideslip angle이나 yaw 안정성을 다루면 dynamic 모델을 쓴다. MPC처럼 짧은 구간을 예측할 때는 예측 끝의 위치 오차가 허용치 안이면 kinematic 모델로 충분하다.** 평균 13.8 m/s의 실차 시험에서 0.4 s 예측까지 두 모델의 평균 위치 오차 차이는 0.03 m 이내였다(3.2절).

### 1.1 용도별 권장

| 쓰임 | 권장 모델 | 이유 | 볼 값 | 판단 |
| :---: | --- | --- | :---: | --- |
| 경로 계획의 실행 가능성 | Kinematic | 횡가속도를 제한하면 필요한 조향각이 9DoF 시뮬레이션 모델과 가깝다 | $$a_y=V^2/R$$와 $$0.5\mu g$$ | 넘으면 속도를 낮추거나 반경을 키운다 |
| 되먹임이 있는 경로 추종 | Kinematic과 조향 보정 | Understeer로 모자라는 조향각을 계산해 더할 수 있다 | $$K_{us}a_y$$ | 이만큼을 feedforward 조향에 더한다 |
| 짧은 구간 예측(MPC, Kalman filter) | 허용치 안이면 kinematic, 넘으면 dynamic | 예측 시간이 길수록 두 모델의 위치 오차가 벌어진다 | $$1/(1+(V/V_{ch})^2)$$와 예측 시간 | 예측 끝의 위치 오차가 허용치 안인지 본다 |
| Sideslip angle, yaw 안정성 | Dynamic | Kinematic 모델의 $$\beta$$는 부호까지 틀릴 수 있다 | – | Dynamic 모델이나 측정값을 쓴다 |

_표 1. 용도별 모델과 판단 기준. $$a_y$$는 횡가속도, $$V$$는 속도, $$R$$은 선회 반경, $$\mu$$는 마찰계수, $$K_{us}$$는 understeer gradient, $$V_{ch}$$는 characteristic speed, $$\beta$$는 sideslip angle이다. 기준의 근거는 3장에 있다._

### 1.2 Dynamic 모델이 나은 경우

- **속도가 characteristic speed에 가까워진다.** 속도가 $$V_{ch}$$의 절반이면 kinematic 모델은 같은 조향각의 yaw rate를 25 % 크게 예측한다(3.1절).
- **되먹임이 있어도 속도가 높다.** Kinematic 모델을 쓴 MPC의 평균 경로 오차는 10 m/s에서 0.41 m, 15 m/s에서 1.08 m였다(3.2절).
- **예측 시간이 길다.** 3.2의 실차 시험에서 0.8 s 뒤의 평균 위치 오차는 kinematic 0.40 m, dynamic 0.27 m였다.

### 1.3 Dynamic 모델과의 차이

| 항목 | Kinematic bicycle | 선형 타이어를 넣은 dynamic bicycle |
| :---: | :---: | :---: |
| 타이어 | Slip angle이 0 | Slip angle에 따라 횡력을 냄 |
| 필요한 값 | 축거(CG 기준이면 $$l_r$$도) | 질량과 타이어 특성이 더 필요 |
| 같은 조향각의 정상 선회 yaw rate | $$v_r\tan\delta/L$$ | Kinematic 모델의 $$1/(1+(V/V_{ch})^2)$$배 |
| Sideslip angle의 부호 | 항상 선회 방향과 같음 | 속도가 오르면 바뀜 |
| 실차 위치 오차, 0.4 s 예측 | 0.16 m | 0.13 m |
| 실차 위치 오차, 0.8 s 예측 | 0.40 m | 0.27 m |

_표 2. 두 모델의 차이. 위치 오차는 Kong 등(2015)의 시험에서 100 ms로 이산화한 평균값이며 조건은 3.2에 있다. $$v_r$$은 뒤축 속도, $$\delta$$는 조향각, $$L$$은 축거다._

## 2. 운동방정식

### 2.1 가정과 좌표

- 앞바퀴 둘과 뒷바퀴 둘을 각각 차량 중심선 위의 바퀴 하나로 합친다.
- 바퀴는 향한 방향으로만 움직인다. Slip angle이 0이라는 뜻이다.
- 차량은 평면 위의 강체이고, 앞바퀴만 조향한다.

좌표는 ISO 8855를 따라 x가 전방, y가 좌측이고 yaw $$\psi$$와 조향각 $$\delta$$는 반시계 방향이 양이다. CG에서 앞축과 뒤축까지의 거리가 $$l_f, l_r$$, 축거가 $$L=l_f+l_r$$이다.

### 2.2 뒤축 기준

![Kinematic bicycle 모델의 기하](/assets/img/vdyn-02-kinematic-bicycle/geometry.svg){: width="600" }
_그림 1. 두 바퀴의 속도에 수직인 선이 만나는 점 O가 순간 회전 중심이다. 뒤축, CG, 앞축의 속도 방향이 모두 다르다._

뒷바퀴는 차체와 같은 방향을 향하므로 뒤축 중심의 속도 $$v_r$$에는 횡방향 성분이 없다. 앞축 중심의 속도는 차체 좌표계에서 전방 $$v_r$$, 좌측 $$L\dot\psi$$이고, 이 방향이 조향각과 같아야 하므로 다음 식이 나온다.

$$
\begin{aligned}
\dot X&=v_r\cos\psi,\quad \dot Y=v_r\sin\psi\\
\dot\psi&=\frac{v_r}{L}\tan\delta
\end{aligned}
$$

선회 반경은 $$R_r=L/\tan\delta$$이고 속도가 들어 있지 않다. 같은 조향각이면 어느 속도에서나 같은 원을 그린다. 3.1절의 오차는 여기서 생긴다.

### 2.3 CG 기준

CG는 뒤축보다 $$l_r$$ 앞에 있어 좌측 속도 $$l_r\dot\psi$$를 갖는다. 속도 방향과 차체 방향 사이의 sideslip angle $$\beta$$와, CG의 속력 $$v$$로 쓴 식은 다음과 같다.

$$
\begin{aligned}
\beta&=\arctan\!\left(\frac{l_r}{L}\tan\delta\right)\\
\dot X&=v\cos(\psi+\beta)\\
\dot Y&=v\sin(\psi+\beta)\\
\dot\psi&=\frac{v}{l_r}\sin\beta
\end{aligned}
$$

두 식은 같은 운동을 나타내지만 속도의 뜻이 다르다. $$v_r=v\cos\beta$$이므로 휠 속도계로 구한 뒤축 속도를 CG 식의 $$v$$에 넣으면 $$\cos\beta$$만큼 어긋난다.

| 기준점 | 속도 방향 | Yaw rate | 쓰기 좋은 곳 |
| :---: | :---: | :---: | --- |
| 뒤축 중심 | $$\psi$$ | $$v_r\tan\delta/L$$ | 주차, 후진, pure pursuit |
| CG | $$\psi+\beta$$ | $$v\sin\beta/l_r$$ | Dynamic 모델과 비교하거나 전환할 때 |
| 앞축 중심 | $$\psi+\delta$$ | $$v_f\sin\delta/L$$ | 앞축 기준 경로 추종 |

_표 3. 기준점에 따른 식. $$v_f$$는 앞축 중심의 속력이고 $$v_r=v_f\cos\delta$$다._

측위 장치가 다른 곳에 있으면 그 점으로 속도를 옮긴다. 뒤축에서 앞으로 $$d_x$$, 왼쪽으로 $$d_y$$ 떨어진 점의 차체 좌표계 속도는 $$(v_r-d_y\dot\psi,\ d_x\dot\psi)$$다.

### 2.4 모델에 넣을 조향각

실제 앞바퀴 둘은 회전 중심까지의 거리가 달라 꺾이는 각도 다르다. 좌우 조향축 사이의 거리가 $$t_f$$일 때(보통 앞 윤거로 근사한다) Ackermann 조건은

$$
\begin{aligned}
\cot\delta_{\text{out}}-\cot\delta_{\text{in}}&=\frac{t_f}{L}\\
\tfrac12\left(\cot\delta_{\text{in}}+\cot\delta_{\text{out}}\right)&=\cot\delta
\end{aligned}
$$

이다. 실제 조향 기구는 이 조건과 조금씩 다르다. 그래서 핸들 각을 조향비로 나눈 값보다, 저속 정상 선회에서 측정한 반경으로 $$\delta=\arctan(L/R_r)$$를 역산해 핸들 각과의 표를 만드는 편이 정확하다. 안쪽 바퀴의 최대각을 모델의 한계로 쓰면 최소 회전 반경이 실제보다 작게 나온다. Ackermann 조건의 유도와 핸들 각의 변환은 [Ackermann 조향 기하와 좌우 바퀴의 조향각]({% post_url 2026-12-26-vdyn-16-ackermann %})에서 다룬다.

## 3. 유효 범위

### 3.1 Understeer로 생기는 오차

타이어가 횡력을 내려면 slip angle이 있어야 한다. 선형 타이어를 넣은 2DoF 모델의 정상 선회 조건은 $$\delta=L/R_c+K_{us}a_y$$이고, 유도는 [2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})에서 다룬다. 같은 조향각을 넣었을 때 yaw rate의 비는 다음과 같다.

$$
\begin{aligned}
\frac{r_{\text{dynamic}}}{r_{\text{kinematic}}}&=\frac{1}{1+(V/V_{ch})^2}\\
V_{ch}&=\sqrt{\frac{L}{K_{us}}}
\end{aligned}
$$

$$K_{us}$$[rad/(m/s²)]는 understeer gradient, $$V_{ch}$$는 characteristic speed이고, 이 식은 $$K_{us}>0$$인 차에 쓴다. 이 비에는 횡가속도가 들어 있지 않다. 완만하게 도는 상황이라도 속도가 $$V_{ch}$$의 절반이면 kinematic 모델은 yaw rate를 25 % 크게 예측한다.

다음은 공개된 시험값을 넣은 예다. Plank(2007)가 2007년형 Chevrolet Malibu를 반경 30.5 m 원에서 정속 선회시켜 구한 understeer gradient는 좌우 평균 0.0569 rad/g이고 축거는 2.737 m다. $$K_{us}$$를 9.81로 나눠 단위를 맞추면 $$V_{ch}$$는 21.7 m/s(78 km/h)이고, 25 % 차이가 나는 속도는 약 39 km/h다. 이 시험의 횡가속도는 최대 약 0.6 g다. 다른 차에는 그 차의 $$K_{us}$$를 넣는다.

Sideslip angle은 방향까지 틀릴 수 있다. Kinematic 모델의 $$\beta$$는 항상 선회 방향과 같은 부호지만, 실제 차는 뒤축 slip angle만큼 뒤쪽이 바깥으로 밀려 어느 속도부터 부호가 바뀐다. 그래서 이 모델의 $$\beta$$는 sideslip angle의 추정값으로 쓰지 않는다.

### 3.2 실차 데이터로 비교한 위치 오차

Kong 등(2015)은 Hyundai Azera로 굽은 시험로를 달리며 상태를 측정하고, 측정한 상태에서 출발해 실제 입력을 넣었을 때 두 모델이 예측한 위치와 실제 위치의 차이를 비교했다. 축거는 2.843 m, 평균 속도는 13.8 m/s, 최고 속도는 17.1 m/s이고 위치 기준은 RTK 또는 DGPS와 IMU를 합친 장비다. 두 모델 모두 Euler 방법으로 이산화했다.

| 모델과 이산화 간격 | 0.2 s | 0.4 s | 0.6 s | 0.8 s |
| :---: | :---: | :---: | :---: | :---: |
| Kinematic, 100 ms | 0.08 ± 0.04 | 0.16 ± 0.06 | 0.27 ± 0.11 | 0.40 ± 0.19 |
| Kinematic, 200 ms | 0.07 ± 0.04 | 0.14 ± 0.05 | 0.22 ± 0.08 | 0.33 ± 0.13 |
| 선형 타이어, 100 ms | 0.07 ± 0.04 | 0.13 ± 0.04 | 0.20 ± 0.05 | 0.27 ± 0.06 |
| 선형 타이어, 200 ms | 0.08 ± 0.04 | 0.15 ± 0.05 | 0.23 ± 0.06 | 0.31 ± 0.08 |

_표 4. 예측 시간별 위치 오차[m], 평균 ± 표준편차. 출처: Kong 등(2015), Table I._

![예측 시간에 따른 위치 오차](/assets/img/vdyn-02-kinematic-bicycle/prediction-error.svg){: width="700" }
_그림 2. 표 4의 값을 그린 것이다. 막대는 표준편차이고, 겹치지 않게 가로 위치를 조금씩 옮겼다._

0.4 s까지는 두 모델의 평균 차이가 0.03 m 이내이고, 0.8 s에서는 100 ms 간격 기준으로 0.40 m와 0.27 m로 벌어진다. 논문이 적은 측위 오차의 표준편차는 RTK에서 0.02 m, DGPS에서 0.4 m다. 0.4 s까지의 차이는 측위 오차와 구분하기 어려운 크기다.

Kinematic 모델은 200 ms로 더 거칠게 이산화했을 때 오차가 줄었다. 저자들의 설명에 따르면 Euler 방법은 선회를 실제 식보다 넓게 그리고, understeer 차량도 kinematic 모델보다 넓게 돌아 두 오차가 상쇄된다. 차량과 속도가 달라지면 상쇄되는 정도도 달라진다.

같은 논문에서 이 모델을 쓴 MPC로 진폭 4 m, 파장 100 m의 사인 경로를 따라갔을 때 평균 경로 오차는 10 m/s에서 0.41 m, 15 m/s에서 1.08 m였다. 속도가 올라 횡가속도가 커지면 되먹임이 있어도 경로 오차가 커진다.

### 3.3 횡가속도 기준

Polack 등은 곡선을 도는 데 필요한 조향각을 9DoF 시뮬레이션 모델과 비교해, 횡가속도를 $$0.5\mu g$$ 아래로 제한하면 kinematic 모델로 경로를 계획할 수 있다는 기준을 제시했다. 시뮬레이션 차량에서 두 모델의 조향각이 가깝게 유지된 범위이므로, 실차의 예측 오차를 보증하는 값은 아니다. 이 기준을 만족해도 3.1절의 yaw rate 차이는 남으므로, 용도에 맞는 값을 표 1에서 골라 함께 확인한다.

다른 차량에서는 Kong 등의 방법으로 확인한다. 측정한 상태에서 출발해 실제 입력을 넣고 예측 시간별 위치 오차를 모은다. 속도와 횡가속도 구간별로 나눈 오차가 허용치를 넘는 구간부터 dynamic 모델을 쓴다.

## 4. 구현

### 4.1 이산화

Forward Euler는 한 스텝 동안 시작 방향으로 직진한다. 실제로는 원호를 따라 $$\Delta\psi=\dot\psi\,\Delta t$$만큼 돌고, 원호의 현은 시작 방향에서 $$\Delta\psi/2$$만큼 돌아간 쪽을 향한다. 오차가 스텝마다 같은 방향으로 쌓이므로, 시작점에서 직선거리 $$D$$만큼 간 곳의 위치 오차는 대략 다음과 같다.

$$
e\approx\frac{\dot\psi\,\Delta t}{2}\,D
$$

스텝 안에서 속도와 조향각이 일정하면 원호를 그대로 적분할 수 있다.

$$
\begin{aligned}
\Delta s &= v\,\Delta t\,\frac{\sin(\Delta\psi/2)}{\Delta\psi/2}\\
X_{k+1} &= X_k+\Delta s\cos(\psi_k+\beta+\Delta\psi/2)\\
Y_{k+1} &= Y_k+\Delta s\sin(\psi_k+\beta+\Delta\psi/2)
\end{aligned}
$$

$$\sin x/x$$는 $$x=0$$에서 1로 두면 직진에서도 0으로 나누지 않는다. 뒤축 기준이면 $$\beta=0$$이고 $$v$$ 대신 $$v_r$$을 넣는다. 스텝 안에서 조향각이 변하면 양 끝의 평균을 쓴다.

### 4.2 코드와 검산

아래 코드는 Kong 등이 두 이산화를 비교할 때 쓴 조건(10 m/s, 조향각 0.05 rad, 간격 200 ms)과 Azera의 $$l_f, l_r$$을 넣어 0.8 s를 적분한다.

**Python**

```python
from __future__ import annotations

import math

L_F, L_R = 1.105, 1.738  # Hyundai Azera, Kong et al. (2015) [m]

State = tuple[float, float, float]  # X, Y, psi


def rates(speed: float, steer: float) -> tuple[float, float]:
    """CG 기준 (beta, yaw rate). speed는 CG의 속력."""
    beta = math.atan(L_R / (L_F + L_R) * math.tan(steer))
    return beta, speed / L_R * math.sin(beta)


def step_euler(x: State, speed: float, steer: float, dt: float) -> State:
    beta, r = rates(speed, steer)
    heading = x[2] + beta
    return x[0] + speed * dt * math.cos(heading), x[1] + speed * dt * math.sin(heading), x[2] + r * dt


def step_arc(x: State, speed: float, steer: float, dt: float) -> State:
    """스텝 안에서 speed, steer가 일정하면 정확하다."""
    beta, r = rates(speed, steer)
    half = 0.5 * r * dt
    ds = speed * dt * (math.sin(half) / half if abs(half) > 1.0e-9 else 1.0)
    heading = x[2] + beta + half
    return x[0] + ds * math.cos(heading), x[1] + ds * math.sin(heading), x[2] + 2.0 * half


V, STEER, DT = 10.0, 0.05, 0.2
euler: State = (0.0, 0.0, 0.0)
arc: State = (0.0, 0.0, 0.0)
for _ in range(4):
    euler = step_euler(euler, V, STEER, DT)
    arc = step_arc(arc, V, STEER, DT)

_, yaw_rate = rates(V, STEER)
print(f"Euler X={euler[0]:.3f} Y={euler[1]:.3f}")
print(f"Arc   X={arc[0]:.3f} Y={arc[1]:.3f}")
print(f"difference {math.dist(euler[:2], arc[:2]):.3f} m")
print(f"estimate   {0.5 * yaw_rate * DT * math.hypot(arc[0], arc[1]):.3f} m")
```

**C++17**

```cpp
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace kinematic {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t l_f{1.105};  // Hyundai Azera, Kong et al. (2015) [m]
constexpr float64_t l_r{1.738};

struct State {
  float64_t x{0.0};
  float64_t y{0.0};
  float64_t psi{0.0};
};

struct Rates {
  float64_t beta{0.0};
  float64_t yaw_rate{0.0};
};

// CG 기준. speed는 CG의 속력.
[[nodiscard]] inline Rates rates(const float64_t speed, const float64_t steer) noexcept {
  const float64_t beta{std::atan((l_r / (l_f + l_r)) * std::tan(steer))};
  return Rates{beta, (speed / l_r) * std::sin(beta)};
}

[[nodiscard]] inline State step_euler(const State& s, const float64_t speed, const float64_t steer,
                                      const float64_t dt) noexcept {
  const Rates k{rates(speed, steer)};
  const float64_t heading{s.psi + k.beta};
  return State{s.x + (speed * dt * std::cos(heading)), s.y + (speed * dt * std::sin(heading)),
               s.psi + (k.yaw_rate * dt)};
}

// 스텝 안에서 speed, steer가 일정하면 정확하다.
[[nodiscard]] inline State step_arc(const State& s, const float64_t speed, const float64_t steer,
                                    const float64_t dt) noexcept {
  const Rates k{rates(speed, steer)};
  const float64_t half{0.5 * k.yaw_rate * dt};
  const float64_t chord{(std::abs(half) > 1.0e-9) ? (std::sin(half) / half) : 1.0};
  const float64_t ds{speed * dt * chord};
  const float64_t heading{s.psi + k.beta + half};
  return State{s.x + (ds * std::cos(heading)), s.y + (ds * std::sin(heading)), s.psi + (2.0 * half)};
}

inline void run() {
  constexpr float64_t speed{10.0};
  constexpr float64_t steer{0.05};
  constexpr float64_t dt{0.2};
  State euler{};
  State arc{};
  for (std::int32_t i{0}; i < 4; ++i) {
    euler = step_euler(euler, speed, steer, dt);
    arc = step_arc(arc, speed, steer, dt);
  }
  const float64_t yaw_rate{rates(speed, steer).yaw_rate};
  std::cout << std::fixed << std::setprecision(3);
  std::cout << "Euler X=" << euler.x << " Y=" << euler.y << '\n';
  std::cout << "Arc   X=" << arc.x << " Y=" << arc.y << '\n';
  std::cout << "difference " << std::hypot(euler.x - arc.x, euler.y - arc.y) << " m\n";
  std::cout << "estimate   " << (0.5 * yaw_rate * dt * std::hypot(arc.x, arc.y)) << " m\n";
}

}  // namespace kinematic

int main() {
  try {
    kinematic::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

두 프로그램의 출력은 같다.

```text
Euler X=7.966 Y=0.666
Arc   X=7.953 Y=0.806
difference 0.141 m
estimate   0.141 m
```

공개된 치수와 조건을 식에 넣은 계산이다. 네 스텝 뒤 두 위치는 0.14 m 벌어지고, 4.1절의 근사식과 소수 셋째 자리까지 같다. 원호 식은 스텝마다 삼각함수 호출이 하나 늘어난다. 원호 식으로 바꾸면 3.2절의 상쇄도 없어져 understeer 차량에서는 예측 오차가 커질 수 있다. 원호 식을 쓰면 남는 오차가 모델의 오차이므로, 모델을 비교하거나 파라미터를 맞출 때 쓴다.

검산할 때는 반경 $$L/\tan\delta$$의 원을 한 바퀴 돌려 제자리로 오는지, $$v<0$$일 때 같은 원을 반대 방향으로 도는지 본다.

### 4.3 기준점과 조향각 0점 확인

모델은 뒤축 기준인데 측위 값은 안테나나 IMU 위치의 값이면 기준점이 어긋난다. 앞뒤로 어긋난 거리는 직진에서는 나타나지 않고 선회할 때 횡오차로 나타난다.

조향각 0점이 틀어져 있으면 모든 구간에서 예측 경로가 한쪽으로 휜다. Understeer로 생기는 오차는 좌선회와 우선회에서 방향이 반대이고 0점 오차는 같은 쪽으로 나타나므로, 좌우 선회 데이터를 나눠 비교하면 구분된다.

## 정리

- Kinematic bicycle 모델은 slip angle이 0이라는 가정에서 $$\dot\psi=v_r\tan\delta/L$$로 정해진다.
- 같은 조향각에서 생기는 yaw rate 오차는 $$1/(1+(V/V_{ch})^2)$$로 정해지고 횡가속도와 무관하다.
- 평균 13.8 m/s의 실차 시험에서 0.4 s 예측까지는 선형 타이어 모델과 비슷했고, 0.8 s에서는 평균 오차가 0.40 m와 0.27 m로 갈렸다.
- $$0.5\mu g$$ 기준은 시뮬레이션 차량의 조향각을 비교해 정한 값이며, 실차의 예측 오차를 뜻하지 않는다.
- Euler 적분은 경로를 $$\dot\psi\Delta t/2$$만큼 돌려놓는다. 원호 식을 쓰면 이 오차가 없어진다.

## 참고 자료

- J. Kong, M. Pfeiffer, G. Schildbach, F. Borrelli, "Kinematic and Dynamic Vehicle Models for Autonomous Driving Control Design," IEEE Intelligent Vehicles Symposium, 2015. <https://doi.org/10.1109/IVS.2015.7225830>
- P. Polack, F. Altché, B. d'Andréa-Novel, A. de La Fortelle, "Guaranteeing Consistency in a Motion Planning and Control Architecture Using a Kinematic Bicycle Model," 2018. <https://arxiv.org/abs/1804.08290>
- D. J. Plank, "Vehicle to Vehicle Comparison of Tire and Chassis Dynamics," honors thesis, The Pennsylvania State University, 2007. <https://www.me.psu.edu/toboldlygo/Publications/Theses/2007_Plank_Honors.pdf>
- ISO 8855:2011, *Road vehicles — Vehicle dynamics and road-holding ability — Vocabulary*

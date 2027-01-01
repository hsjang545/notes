---
title: "제어기와 상태 추정기용 차량 모델"
title_only: true
description: "Bicycle 모델을 경로 오차와 이산 시간의 꼴로 바꾸는 과정을 유도하고, 예측 오차·추종 오차·sideslip angle 추정 오차를 실차에서 측정한 논문의 결과로 제어용 모델을 고르는 기준을 정리한다."
date: 2026-12-26 19:35:00 +0900
categories: [차량 동역학, 추정과 제어]
tags: [vehicle-dynamics, lqr, mpc, discretization, path-tracking, sideslip-estimation, kalman-filter]
series: vdyn
series_order: 14
math: true
---

> **이 글의 내용**
>
> - **목적**: 제어기와 추정기에 넣을 차량 모델의 식과, 속도와 횡가속도에 따라 모델을 고르는 기준을 설명한다.
> - **대상**: 경로 추종 제어기나 sideslip angle 추정기를 설계하는 사람
> - **다루는 내용**
>   1. **권장 모델과 이유**: 상황별 모델과 모델별 차이, 실차에서 측정한 예측·추종 오차
>   2. **경로 오차 모델**: bicycle 모델을 경로 기준으로 바꾼 식과 feedforward 조향
>   3. **이산화**: ZOH와 Euler의 안정성
>   4. **LQR과 MPC에서의 사용**: 되먹임 게인, 예측과 제약, 조향 지연
>   5. **Sideslip angle의 추정**: 운동학 방식과 동역학 모델 방식의 비교
>   6. **확인 순서와 모델 교체 시점**: 주행 중 나타나는 신호와 바꿀 방향
> - **기준 자료**: 예측, 추종, 추정 오차를 실차에서 측정한 논문 5편
{: .prompt-summary }

제어기와 추정기 안의 모델은 정해진 주기 안에 풀려야 하고 파라미터가 조금 틀려도 견뎌야 하므로, 시뮬레이션용 모델과 고르는 기준이 다르다.

## 1. 권장 모델과 이유

**저속, 주차, 정지와 출발에는 kinematic bicycle 모델을 쓰고, 정속에 가까운 차로 유지와 완만한 곡선에는 선형 bicycle의 오차 모델을 쓴다. 횡가속도가 큰 기동에서는 비선형 single-track 모델을 검토하되, 노면의 마찰계수를 먼저 식별하고 선형 모델보다 나은지 확인한다.** Kinematic 모델은 타이어 slip이 없어 횡가속도가 커질수록 오차가 커진다. 동역학 모델은 속도 $$V$$로 나누는 항 때문에 0에 가까운 속도에서 그대로 쓸 수 없다.

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| --- | :---: | --- |
| 저속, 주차, 정지와 출발 | Kinematic bicycle | $$1/V$$ 항이 없어 0에 가까운 속도에서도 풀린다 |
| 정속에 가까운 차로 유지, 완만한 곡선 | 선형 bicycle의 오차 모델 | Slip angle을 반영하면서 선형이라 LQR과 이차 계획법에 바로 쓴다 |
| 큰 횡가속도, 가감속이 섞인 기동 | 비선형 single-track | 타이어 포화와 종·횡 힘의 결합이 필요하다. 마찰계수부터 식별한다 ([차량 모델 파라미터 추정과 시험 검증]({% post_url 2026-12-26-vdyn-13-parameter-id %})) |
| 바퀴별 제동과 토크 배분 | 7DoF 평면 | 바퀴마다 회전과 종력을 따로 계산한다 |

_표 1. 상황에 따른 모델._

오차 모델은 경로에서 벗어난 거리와 방향을 상태로 쓰도록 bicycle 모델을 바꾼 것이다(2장).

횡가속도가 크다고 비선형 모델이 항상 낫지는 않다. 정상 선회 약 6 m/s²의 5초 예측에서 횡위치 오차는 선형 모델이 0.46 m, 비선형 모델이 0.68 m였다(1.3절).

Sideslip angle 추정기에는 비선형 타이어를 넣은 bicycle 모델을 먼저 검토한다. 실차 비교에서 가장 큰 개선은 선형 타이어를 비선형 타이어로 바꿀 때 나왔고, 네 바퀴로 늘린 효과는 그보다 작았다(5.4절).

### 1.2 모델별 차이

| 모델 | 상태 | 횡오차, 약 1.5 m/s² | 횡오차, 약 6 m/s² | 주의할 점 |
| :---: | :---: | :---: | :---: | --- |
| Kinematic bicycle | 위치, yaw angle | 0.41 m | 2.94 m | 타이어 slip이 없어 속도가 오르면 조향을 작게 계산 ([Kinematic bicycle 모델의 유도와 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %})) |
| 선형 bicycle의 오차 모델 | $$e_y,e_\psi,v_y,r$$ | 0.06 m | 0.46 m | $$1/V$$ 항 때문에 0에 가까운 속도에서 쓸 수 없음 ([2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})) |
| 비선형 single-track | 위와 속도 | 0.06 m | 0.68 m | 마찰계수가 필요, 비선형 최적화 ([비선형 single-track 모델과 마찰 한계]({% post_url 2026-12-26-vdyn-04-nonlinear-single-track %})) |
| 7DoF 평면 | 위와 바퀴 회전 4 | – | – | 바퀴 회전 때문에 작은 간격이 필요 ([휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})) |

_표 2. 제어용 모델의 차이. 횡오차는 정상 선회에서 5초 앞을 예측한 횡위치 RMSE로, 1.3절의 실차 자료다. 7DoF는 이 비교에 없다._

### 1.3 실차에서 측정한 예측 오차

Aertssen 등은 Nissan Leaf의 주행 기록에서 100 ms마다 모델을 측정 상태로 초기화하고 5초 앞을 예측했다.

| 기동 | Kinematic | 선형 동역학 | 비선형 동역학 |
| :---: | :---: | :---: | :---: |
| 8자 주행, 4 m/s | 0.33 | 0.13 | 0.13 |
| 정상 선회, 약 1.5 m/s² | 0.41 | 0.06 | 0.06 |
| 정상 선회, 약 4 m/s² | 1.21 | 0.30 | 0.34 |
| 정상 선회, 약 6 m/s² | 2.94 | 0.46 | 0.68 |
| U턴, 4~6 m/s | 0.48 | 0.16 | 0.16 |

_표 3. 5초 예측 구간의 횡위치 RMSE[m]. 비선형 모델은 시험기에서 구한 Magic Formula를 쓰고, cornering stiffness만 주행 추정값에 맞췄다(Aertssen 등)._

반경 약 23 m의 정상 선회에서 kinematic 모델의 오차는 횡가속도와 함께 커졌다. 선형 모델의 횡위치 오차는 표의 모든 기동에서 가장 작거나 비선형 모델과 같았다. 비선형 모델은 약 6 m/s²에서 선형 모델보다 나빴다. 저자들은 시험기에서 구한 마찰을 실제 노면에 그대로 쓴 점과 조향계의 변형을 제외한 점을 원인으로 든다. 파라미터를 추정하는 방법은 [차량 모델 파라미터 추정과 시험 검증]({% post_url 2026-12-26-vdyn-13-parameter-id %})에서 다룬다.

4 m/s의 8자 주행에서도 선형 모델이 kinematic 모델보다 정확했다. 이 논문은 slip angle의 분모에 들어가는 속도를 3 m/s 밑으로 내려가지 않게 제한해 저속에서도 동역학 모델을 풀었다. 저속에 kinematic 모델을 권하는 이유는 정확도가 아니라 0에 가까운 속도에서도 풀린다는 점이다.

예측 구간이 짧으면 차이가 줄어든다. Kong 등은 평균 13.8 m/s로 굽은 길을 달린 자료에서 200 ms 간격으로 이산화한 kinematic 모델의 800 ms 뒤 위치 오차가 평균 0.33 m, 같은 간격의 선형 타이어 모델이 0.31 m라고 보고했다. 간격을 100 ms로 줄이면 kinematic 모델은 0.40 m로 나빠지고 선형 타이어 모델은 0.27 m로 좋아진다. 200 ms의 Euler 이산화 오차가 선회 반경을 넓혀 kinematic 모델에 없는 understeer를 일부 상쇄하기 때문이다. 이 결과를 다른 속도나 간격으로 옮겨 쓰지는 않는다.

### 1.4 실차에서 측정한 추종 오차

Kong 등이 kinematic 모델로 만든 MPC를 실차에 적용했을 때 경로에서 벗어난 거리는 다음과 같다.

| 시험 | 평균 오차 |
| :---: | :---: |
| 0~6 m/s 우회전, 정지와 출발 | 0.03 ± 0.03 m(최대 0.15 m) |
| 사인 경로(진폭 4 m, 파장 100 m), 10 m/s | 0.41 ± 0.25 m |
| 같은 사인 경로, 15 m/s | 1.08 ± 0.68 m |
| 굽은 길, 평균 10.8 m/s | 0.26 ± 0.18 m |
| 굽은 길, 평균 15.4 m/s | 0.58 ± 0.43 m |

_표 4. Kinematic 모델 MPC의 실차 추종 오차(Kong 등). ±는 표준편차다._

사인 경로의 속도를 1.5배로 올리자 평균 오차가 2.6배가 됐다. 저자들은 횡력이 커지면서 늘어난 slip angle을 원인으로 든다. 정지와 출발이 섞인 저속에는 kinematic 모델을 쓰고, 횡가속도가 커지는 경로에는 slip angle을 넣은 모델을 쓴다.

## 2. 경로 오차 모델

### 2.1 유도

경로 위의 기준점은 무게중심에서 경로에 내린 수선의 발로 잡는다. 횡오차 $$e_y$$는 무게중심이 경로 좌측에 있을 때 양이고, 방향 오차는 차체 yaw angle에서 경로 접선의 방향각을 뺀 값이다.

$$
e_\psi=\psi-\psi_{ref}
$$

![경로 오차의 정의](/assets/img/vdyn-14-control-estimation/geometry.svg){: width="680" }
_그림 1. 경로의 곡률 $$\kappa_{ref}$$는 좌로 굽을 때 양이다._

경로의 접선 방향으로 진행하는 속도 $$\dot s$$와 오차의 미분은 기하에서 정확히 구해진다.

$$
\begin{aligned}
\dot s&=\frac{v_x\cos e_\psi-v_y\sin e_\psi}{1-\kappa_{ref}e_y}\\[1ex]
\dot e_y&=v_x\sin e_\psi+v_y\cos e_\psi\\[1ex]
\dot e_\psi&=r-\kappa_{ref}\dot s
\end{aligned}
$$

$$e_\psi$$, $$v_y$$, $$\kappa_{ref}e_y$$가 작고 $$v_x=V$$가 일정하다고 보면 $$\dot s\approx V$$이므로 다음과 같이 선형이 된다. 좌로 굽은 경로에서 $$\kappa_{ref}>0$$이고, 차체가 $$V\kappa_{ref}$$보다 천천히 돌면 $$e_\psi$$가 줄어 차체가 바깥쪽을 향한다.

$$
\dot e_y=Ve_\psi+v_y,\qquad \dot e_\psi=r-V\kappa_{ref}
$$

$$v_y$$와 $$r$$의 식은 선형 bicycle 모델 그대로다. 상태를 $$\mathbf{z}=[e_y,\ e_\psi,\ v_y,\ r]^T$$로 놓으면 $$\dot{\mathbf{z}}=\mathbf{A}\mathbf{z}+\mathbf{B}\delta+\mathbf{E}\kappa_{ref}$$가 된다. Cornering stiffness는 축당 값이고, $$\mathbf{A}$$의 아래쪽 성분은 다음과 같이 줄여 썼다.

$$
\begin{aligned}
a_{11}&=-\frac{C_{\alpha f}+C_{\alpha r}}{mV}\\[1ex]
a_{12}&=-V-\frac{l_fC_{\alpha f}-l_rC_{\alpha r}}{mV}\\[1ex]
a_{21}&=-\frac{l_fC_{\alpha f}-l_rC_{\alpha r}}{I_zV}\\[1ex]
a_{22}&=-\frac{l_f^2C_{\alpha f}+l_r^2C_{\alpha r}}{I_zV}
\end{aligned}
$$

$$
\mathbf{A}=\begin{bmatrix}
0&V&1&0\\
0&0&0&1\\
0&0&a_{11}&a_{12}\\
0&0&a_{21}&a_{22}
\end{bmatrix}
$$

$$
\mathbf{B}=\begin{bmatrix}0\\0\\ C_{\alpha f}/m\\ l_fC_{\alpha f}/I_z\end{bmatrix},\quad
\mathbf{E}=\begin{bmatrix}0\\-V\\0\\0\end{bmatrix}
$$

문헌에는 $$[e_y,\dot e_y,e_\psi,\dot e_\psi]$$를 상태로 쓰는 형태도 많다. 두 형태는 선형 변환으로 이어지는 같은 모델이다. 여기서 고른 상태는 $$r$$을 센서 값 그대로 쓸 수 있고 횡오차를 미분하지 않아도 된다. 대신 $$v_y$$를 추정해야 한다.

### 2.2 Feedforward 조향

곡률이 일정한 원을 횡오차 없이 도는 상태를 구한다. $$\dot{\mathbf{z}}=0$$, $$e_y=0$$이면 $$r=V\kappa_{ref}$$이고 $$e_\psi=-v_y/V$$다. 뒤축의 정상상태 횡력 $$ml_fV^2\kappa_{ref}/L$$에서 뒤축 slip angle을 구해 넣으면

$$
\begin{aligned}
v_{y,ss}&=V\kappa_{ref}\left(l_r-\frac{ml_fV^2}{LC_{\alpha r}}\right)\\[1ex]
\delta_{ff}&=\left(L+K_{us}V^2\right)\kappa_{ref}
\end{aligned}
$$

이다. $$L=l_f+l_r$$은 축거이고 $$K_{us}=\dfrac{m}{L}\left(\dfrac{l_r}{C_{\alpha f}}-\dfrac{l_f}{C_{\alpha r}}\right)$$는 understeer gradient다. 횡오차가 0이어도 방향 오차는 0이 아니다. 차체는 sideslip angle만큼 경로 접선에서 돌아가 있다. 방향 오차까지 0으로 만들려는 제어기는 곡선에서 횡오차를 남긴다. 조향 명령은 이 기준 상태로부터의 차이에 되먹임을 건다.

$$
\begin{aligned}
\delta&=\delta_{ff}-\mathbf{K}\left(\mathbf{z}-\mathbf{z}_{ref}\right)\\[1ex]
\mathbf{z}_{ref}&=\left[0,\ -\tfrac{v_{y,ss}}{V},\ v_{y,ss},\ V\kappa_{ref}\right]^T
\end{aligned}
$$

## 3. 이산화

### 3.1 ZOH와 전진 Euler

제어기는 일정한 주기 $$\Delta t$$로 돈다. 조향 명령이 한 주기 동안 일정하다면 연속 시간 모델을 오차 없이 이산화할 수 있다.

$$
\mathbf{z}_{k+1}=\mathbf{A}_d\mathbf{z}_k+\mathbf{B}_d\delta_k
$$

$$
\begin{bmatrix}\mathbf{A}_d&\mathbf{B}_d\\ \mathbf{0}&1\end{bmatrix}
=\exp\left(\begin{bmatrix}\mathbf{A}&\mathbf{B}\\ \mathbf{0}&0\end{bmatrix}\Delta t\right)
$$

이것이 zero-order hold(ZOH) 이산화다. $$\mathbf{A}$$에는 적분기가 있어 역행렬이 없으므로 $$\mathbf{A}^{-1}$$이 들어간 공식 대신 위의 확대 행렬을 쓴다. 곡률도 같은 방법으로 입력 열에 붙여 이산화한다.

전진 Euler $$\mathbf{A}_d\approx\mathbf{I}+\mathbf{A}\Delta t$$는 간단하지만 저속에서 문제가 생긴다. Bicycle 모델의 고유값은 속도가 낮을수록 $$1/V$$에 비례해 커진다. 고유값 $$\lambda$$마다 안정 조건은

$$
\Delta t<\frac{-2\operatorname{Re}\lambda}{|\lambda|^2}
$$

이다.

간격이 이 한계를 넘으면 실제 차량은 안정한데 예측 모델만 발산한다. 고속에서 정상이던 예측 제어기가 저속에서만 불안정하면 이산화 간격을 이 한계와 비교한다. ZOH로 이산화하면 근이 $$e^{\lambda\Delta t}$$가 되므로 간격과 관계없이 안정성이 보존된다. 비선형 모델이면 Runge-Kutta 방법을 쓰거나 한 예측 간격을 더 잘게 나누어 적분한다. 0에 가까운 속도에서는 이산화 방법을 바꿔도 $$1/V$$이 남으므로 kinematic 모델로 전환한다.

### 3.2 실차 파라미터로 확인

Aertssen 등이 공개한 Nissan Leaf의 값(1590 kg, 2925 kg m², $$l_f$$ 1.176 m, $$l_r$$ 1.524 m, cornering stiffness 앞 70, 뒤 106 kN/rad)을 식에 넣는다. 속도별로 전진 Euler의 안정 한계, 100 ms 간격에서 두 이산화의 $$[v_y,r]$$ 부분 최대 근의 크기, 곡률 0.01 1/m의 feedforward 조향각과 평형 잔차를 구한다.

```python
"""경로 오차 모델의 이산화와 feedforward 조향. 파라미터는 Nissan Leaf의 공개값."""
import numpy as np
from scipy.linalg import expm

M, I_Z, L_F, L_R, C_F, C_R = 1590.0, 2925.0, 1.176, 1.524, 70000.0, 106000.0
L = L_F + L_R
N = (L_F * C_F) - (L_R * C_R)
K_US = M / L * ((L_R / C_F) - (L_F / C_R))


def error_model(v):
    """z = [e_y, e_psi, v_y, r].  z' = A z + B delta + E kappa."""
    a = np.array([[0.0, v, 1.0, 0.0],
                  [0.0, 0.0, 0.0, 1.0],
                  [0.0, 0.0, -(C_F + C_R) / (M * v), -v - (N / (M * v))],
                  [0.0, 0.0, -N / (I_Z * v), -((L_F**2 * C_F) + (L_R**2 * C_R)) / (I_Z * v)]])
    return a, np.array([0.0, 0.0, C_F / M, L_F * C_F / I_Z]), np.array([0.0, -v, 0.0, 0.0])


def zoh(a, b, dt):
    """ZOH 이산화. 확대 행렬의 지수함수."""
    big = np.zeros((5, 5))
    big[:4, :4], big[:4, 4] = a * dt, b * dt
    big = expm(big)
    return big[:4, :4], big[:4, 4]


def radius(a):
    """[v_y, r] 부분의 최대 근의 크기."""
    return np.abs(np.linalg.eigvals(a[2:, 2:])).max()


kappa, dt = 0.01, 0.1
print(f"K_us = {1000 * K_US:.4f}e-3 rad/(m/s^2)")
for v in (1.0, 5.0, 10.0, 20.0):
    a, b, e = error_model(v)
    roots = np.linalg.eigvals(a[2:, 2:]).astype(complex)
    limit = min(-2 * root.real / abs(root) ** 2 for root in roots)
    print(f"V = {v:.0f} m/s: Euler limit {1000 * limit:.1f} ms, "
          f"|root| at 100 ms: Euler {radius(np.eye(4) + (a * dt)):.3f}, ZOH {radius(zoh(a, b, dt)[0]):.3f}")
for v in (5.0, 10.0, 20.0):
    a, b, e = error_model(v)
    r = v * kappa
    v_y = r * (L_R - (M * L_F * v * v / (L * C_R)))
    z, steer = np.array([0.0, -v_y / v, v_y, r]), (L + (K_US * v * v)) * kappa
    residual = np.abs((a @ z) + (b * steer) + (e * kappa)).max()
    print(f"V = {v:.0f} m/s: steer {steer:.5f} rad, kinematic {L * kappa:.5f} rad, "
          f"e_psi {z[1]:.5f} rad, residual {residual:.6f}")
gain = zoh(*error_model(10.0)[:2], 0.02)[1]
print("B_d at 10 m/s, 20 ms: " + ", ".join(f"{value:.6f}" for value in gain))
```

```cpp
#include <algorithm>
#include <array>
#include <cmath>
#include <complex>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace path {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t));
static_assert(std::numeric_limits<float64_t>::is_iec559);

constexpr std::size_t states{4U};
constexpr std::size_t size{5U};
using Row = std::array<float64_t, size>;
using Matrix = std::array<Row, size>;  // [A, B; 0, 0]의 확대 행렬
using Complex = std::complex<float64_t>;

constexpr float64_t m{1590.0};
constexpr float64_t i_z{2925.0};
constexpr float64_t l_f{1.176};
constexpr float64_t l_r{1.524};
constexpr float64_t c_f{70000.0};
constexpr float64_t c_r{106000.0};
constexpr float64_t wheelbase{l_f + l_r};
constexpr float64_t n{(l_f * c_f) - (l_r * c_r)};
constexpr float64_t k_us{(m / wheelbase) * ((l_r / c_f) - (l_f / c_r))};

// 상태 [e_y, e_psi, v_y, r]와 조향 입력
[[nodiscard]] inline Matrix error_model(const float64_t v) {
  Matrix a{};
  a.at(0U).at(1U) = v;
  a.at(0U).at(2U) = 1.0;
  a.at(1U).at(3U) = 1.0;
  a.at(2U).at(2U) = -(c_f + c_r) / (m * v);
  a.at(2U).at(3U) = -v - (n / (m * v));
  a.at(2U).at(4U) = c_f / m;
  a.at(3U).at(2U) = -n / (i_z * v);
  a.at(3U).at(3U) = -((l_f * l_f * c_f) + (l_r * l_r * c_r)) / (i_z * v);
  a.at(3U).at(4U) = (l_f * c_f) / i_z;
  return a;
}

[[nodiscard]] inline Matrix multiply(const Matrix& a, const Matrix& b) {
  Matrix c{};
  for (std::size_t r{0U}; r < size; ++r) {
    for (std::size_t k{0U}; k < size; ++k) {
      for (std::size_t j{0U}; j < size; ++j) {
        c.at(r).at(j) += a.at(r).at(k) * b.at(k).at(j);
      }
    }
  }
  return c;
}

// I + a * h
[[nodiscard]] inline Matrix euler(const Matrix& a, const float64_t h) {
  Matrix out{};
  for (std::size_t r{0U}; r < size; ++r) {
    for (std::size_t c{0U}; c < size; ++c) {
      out.at(r).at(c) = (a.at(r).at(c) * h) + ((r == c) ? 1.0 : 0.0);
    }
  }
  return out;
}

// 테일러 급수와 거듭제곱으로 구한 exp(a * dt)
[[nodiscard]] inline Matrix zoh(const Matrix& a, const float64_t dt) {
  constexpr std::int32_t squarings{10};
  constexpr std::int32_t terms{12};
  const float64_t h{dt / 1024.0};
  const Matrix identity{euler(Matrix{}, 0.0)};
  Matrix out{identity};
  for (std::int32_t k{terms}; k > 0; --k) {
    out = euler(multiply(a, out), h / static_cast<float64_t>(k));
  }
  for (std::int32_t k{0}; k < squarings; ++k) {
    out = multiply(out, out);
  }
  return out;
}

// [v_y, r] 부분의 두 근
[[nodiscard]] inline std::array<Complex, 2U> roots(const Matrix& a) {
  const float64_t trace{a.at(2U).at(2U) + a.at(3U).at(3U)};
  const float64_t det{(a.at(2U).at(2U) * a.at(3U).at(3U)) - (a.at(2U).at(3U) * a.at(3U).at(2U))};
  const Complex root{std::sqrt(Complex{(trace * trace) - (4.0 * det), 0.0})};
  return std::array<Complex, 2U>{(trace + root) / 2.0, (trace - root) / 2.0};
}

[[nodiscard]] inline float64_t radius(const Matrix& a) {
  const std::array<Complex, 2U> value{roots(a)};
  return std::max(std::abs(value.at(0U)), std::abs(value.at(1U)));
}

[[nodiscard]] inline float64_t euler_limit(const Matrix& a) {
  float64_t limit{std::numeric_limits<float64_t>::max()};
  for (const Complex& root : roots(a)) {
    limit = std::min(limit, (-2.0 * root.real()) / std::norm(root));
  }
  return limit;
}

inline void report_reference(const float64_t v, const float64_t kappa) {
  const float64_t r{v * kappa};
  const float64_t v_y{r * (l_r - ((m * l_f * v * v) / (wheelbase * c_r)))};
  const float64_t steer{(wheelbase + (k_us * v * v)) * kappa};
  const Row z{0.0, -v_y / v, v_y, r, steer};
  const Matrix a{error_model(v)};
  float64_t residual{0.0};
  for (std::size_t i{0U}; i < states; ++i) {
    float64_t sum{(i == 1U) ? (-v * kappa) : 0.0};
    for (std::size_t c{0U}; c < size; ++c) {
      sum += a.at(i).at(c) * z.at(c);
    }
    residual = std::max(residual, std::abs(sum));
  }
  std::cout << "V = " << std::setprecision(0) << v << " m/s: steer " << std::setprecision(5)
            << steer << " rad, kinematic " << (wheelbase * kappa) << " rad, e_psi " << z.at(1U)
            << " rad, residual " << std::setprecision(6) << residual << '\n';
}

}  // namespace path

int main() {
  std::int32_t status{0};
  try {
    constexpr path::float64_t kappa{0.01};
    constexpr path::float64_t dt{0.1};
    std::cout << std::fixed << std::setprecision(4) << "K_us = " << (1000.0 * path::k_us)
              << "e-3 rad/(m/s^2)\n";
    constexpr std::array<path::float64_t, 4U> speeds{1.0, 5.0, 10.0, 20.0};
    for (const path::float64_t v : speeds) {
      const path::Matrix a{path::error_model(v)};
      std::cout << "V = " << std::setprecision(0) << v << " m/s: Euler limit "
                << std::setprecision(1) << (1000.0 * path::euler_limit(a))
                << " ms, |root| at 100 ms: Euler " << std::setprecision(3)
                << path::radius(path::euler(a, dt)) << ", ZOH " << path::radius(path::zoh(a, dt))
                << '\n';
    }
    constexpr std::array<path::float64_t, 3U> cruise{5.0, 10.0, 20.0};
    for (const path::float64_t v : cruise) {
      path::report_reference(v, kappa);
    }
    const path::Matrix discrete{path::zoh(path::error_model(10.0), 0.02)};
    const char* separator{"B_d at 10 m/s, 20 ms: "};
    for (std::size_t i{0U}; i < path::states; ++i) {
      std::cout << separator << std::setprecision(6) << discrete.at(i).at(4U);
      separator = ", ";
    }
    std::cout << '\n';
  } catch (...) {
    status = 1;
  }
  return status;
}
```

C++ 코드는 MISRA C++:2023을 참고해 썼고 출력은 Python과 같다.

```text
K_us = 6.2876e-3 rad/(m/s^2)
V = 1 m/s: Euler limit 13.3 ms, |root| at 100 ms: Euler 14.049, ZOH 0.000
V = 5 m/s: Euler limit 71.4 ms, |root| at 100 ms: Euler 1.802, ZOH 0.173
V = 10 m/s: Euler limit 159.0 ms, |root| at 100 ms: Euler 0.393, ZOH 0.320
V = 20 m/s: Euler limit 202.9 ms, |root| at 100 ms: Euler 0.649, ZOH 0.566
V = 5 m/s: steer 0.02857 rad, kinematic 0.02700 rad, e_psi -0.01361 rad, residual 0.000000
V = 10 m/s: steer 0.03329 rad, kinematic 0.02700 rad, e_psi -0.00871 rad, residual 0.000000
V = 20 m/s: steer 0.05215 rad, kinematic 0.02700 rad, e_psi 0.01089 rad, residual 0.000000
B_d at 10 m/s, 20 ms: 0.008379, 0.005353, 0.764892, 0.521815
```

100 ms 간격의 전진 Euler는 5 m/s 이하에서 근의 크기가 1을 넘는다. 1 m/s에서는 한 간격마다 오차가 14배가 되어 예측이 바로 발산한다. 같은 간격에서 ZOH의 근은 모두 1보다 작다. 곡률 0.01 1/m를 돌 때 필요한 조향각은 5 m/s에서 kinematic 값 $$L\kappa_{ref}$$와 6 % 차이지만 20 m/s에서는 거의 두 배다. 방향 오차의 기준값은 속도에 따라 부호까지 바뀐다. 저속에서는 차체가 선회 바깥쪽을, 고속에서는 안쪽을 향한다. 평형 잔차가 0이므로 $$\mathbf z_{ref}$$와 $$\delta_{ff}$$는 2.1절의 식을 만족한다. 마지막 줄의 $$\mathbf B_d$$는 이산화 코드를 새로 짤 때 대조할 값이다.

## 4. LQR과 MPC에서의 사용

### 4.1 LQR

LQR은 이산 모델에 대해 다음 비용을 최소로 하는 상태 되먹임을 구한다.

$$
\begin{aligned}
J&=\sum_{k=0}^{\infty}\left(\tilde{\mathbf{z}}_k^T\mathbf{Q}\tilde{\mathbf{z}}_k+R\tilde\delta_k^2\right)\\[1ex]
\tilde{\mathbf{z}}&=\mathbf{z}-\mathbf{z}_{ref},\quad \tilde\delta=\delta-\delta_{ff}
\end{aligned}
$$

모델에 $$V$$가 들어 있으므로 게인은 속도의 함수다. 여러 속도에서 미리 구해 표로 두고 보간하는 방법이 흔히 쓰인다. 속도가 빠르게 변하는 동안의 안정성은 속도별 해석으로 보장되지 않으므로 따로 확인한다.

### 4.2 MPC

MPC는 같은 모델로 앞의 $$N$$단계를 예측하고 제약을 넣어 푼다. 예측식을 쌓으면 미래 상태 전체가 현재 상태와 입력열의 1차식이 되므로, 2차 비용과 1차 제약을 쓴 문제는 이차 계획법으로 풀린다.

$$
\begin{aligned}
\min_{\delta_0,\dots,\delta_{N-1}}\ &\sum_{k=0}^{N-1}\left(\tilde{\mathbf{z}}_k^T\mathbf{Q}\tilde{\mathbf{z}}_k+R\tilde\delta_k^2\right)\\[1ex]
&\quad+\tilde{\mathbf{z}}_N^T\mathbf{P}\tilde{\mathbf{z}}_N\\[1ex]
\text{s.t.}\quad&\lvert\delta_k\rvert\le\delta_{max}\\[1ex]
&\lvert\delta_k-\delta_{k-1}\rvert\le\dot\delta_{max}\Delta t\\[1ex]
&\lvert\alpha_{f,k}\rvert\le\alpha_{max}
\end{aligned}
$$

마지막 제약은 앞축 slip angle을 선형 타이어가 맞는 범위 안에 묶는다. 이것이 없으면 선형 모델은 조향을 더 꺾을수록 횡력이 끝없이 늘어난다고 예측하므로, 포화한 앞바퀴를 더 꺾는 해가 나올 수 있다. 곡률과 속도가 예측 구간에서 변하면 단계마다 다른 $$\mathbf{A}_{d,k}$$를 쓰는 선형 시변 모델로 바꾼다. 비선형 모델을 쓸 때는 직전 해의 궤적 $$(\bar{\mathbf{z}},\bar\delta)$$ 주위에서 선형화한다.

$$
\begin{aligned}
\dot{\mathbf{z}}\approx{}&\mathbf{f}(\bar{\mathbf{z}},\bar\delta)+\left.\frac{\partial\mathbf{f}}{\partial\mathbf{z}}\right|_{\bar{\mathbf{z}},\bar\delta}(\mathbf{z}-\bar{\mathbf{z}})\\[1ex]
&+\left.\frac{\partial\mathbf{f}}{\partial\delta}\right|_{\bar{\mathbf{z}},\bar\delta}(\delta-\bar\delta)
\end{aligned}
$$

첫 항을 빠뜨리면 평형점이 아닌 궤적 주위에서 상수 오차가 생긴다.

### 4.3 조향 지연

조향 명령의 지연도 모델의 일부다. 한 주기 이상 늦으면 $$\delta_{k-d}$$를 상태에 붙인 확대 모델로 설계하거나, 지연만큼 앞의 상태를 예측해 되먹임한다. 레이스카의 폐루프 시뮬레이션을 비교한 연구(Sagmeister 등)에서는 actuator 지연을 제외한 모델과 14DoF 기준 모델의 차이가 목표 횡가속도를 낮춰도 줄지 않았다. 14DoF 모델은 [14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})에서 다룬다.

## 5. Sideslip angle의 추정

### 5.1 추정 방법의 차이

$$v_y$$는 저가 센서로 직접 측정할 수 없다. 추정 방법은 운동학에 근거한 것과 동역학 모델에 근거한 것으로 나뉜다.

| 항목 | 운동학에 근거한 추정 | 동역학 모델에 근거한 추정 |
| :---: | :---: | :---: |
| 쓰는 값 | 가속도계, 자이로, 바퀴 속도 | 조향각, yaw rate, 횡가속도, bicycle 모델 |
| 타이어 모델 | 필요 없음 | 필요 |
| 오차가 커지는 원인 | 가속도계 편향, 차체 roll, 노면 횡경사 | 타이어가 비선형 영역에 들어갈 때의 모델 오차 |
| $$v_y$$ RMSE, 느린 랩 | 0.22 m/s | 0.21 m/s |
| $$v_y$$ RMSE, 빠른 랩 | 0.36 m/s | 0.29 m/s |
| $$v_y$$ 최대 오차, 빠른 랩 | 2.05 m/s | 1.27 m/s |

_표 5. 두 방법의 차이. 오차는 SUV 한 대의 같은 랩 자료로 비교한 값이다(Viehweger 등). 두 방법 모두 EKF로 구현했고, 운동학 쪽은 중력 성분을 자세로 보정했다._

### 5.2 운동학에 근거한 추정

운동학에 근거한 추정은 가속도계와 자이로의 값을 적분하고, 바퀴 속도로 종방향 속도를 보정한다.

$$
\dot v_y=a_y-rv_x
$$

타이어 모델이 필요 없으므로 타이어가 포화해도 식은 맞는다. 적분하면 가속도계의 편향이 쌓인다. 편향 $$b$$가 시간 $$t$$ 동안 남아 있으면 $$v_y$$ 오차는 $$bt$$다. 차체 roll과 노면 횡경사가 만드는 중력 성분도 같은 방식으로 들어온다.

### 5.3 동역학 모델에 근거한 추정

동역학 모델에 근거한 추정은 bicycle 모델의 예측을 측정값으로 고친다. 상태를 $$\mathbf{x}=[v_y,r]^T$$, 측정을 $$\mathbf{y}=[r,a_y]^T$$, 관측기 게인을 $$\mathbf{L}$$로 놓으면 관측기는 다음과 같다.

$$
\begin{aligned}
\dot{\hat{\mathbf{x}}}&=\mathbf{A}_2\hat{\mathbf{x}}+\mathbf{B}_2\delta\\[1ex]
&\quad+\mathbf{L}\left(\mathbf{y}-\mathbf{C}\hat{\mathbf{x}}-\mathbf{D}\delta\right)
\end{aligned}
$$

$$
\mathbf{C}=\begin{bmatrix}0&1\\ a_{11}&a_{12}+V\end{bmatrix},\quad
\mathbf{D}=\begin{bmatrix}0\\ C_{\alpha f}/m\end{bmatrix}
$$

$$\mathbf{A}_2$$는 2.1절의 $$a_{11}$$, $$a_{12}$$, $$a_{21}$$, $$a_{22}$$로 이루어진 2×2 행렬이고, $$\mathbf{B}_2$$는 $$\mathbf{B}$$의 아래 두 성분이다. $$\mathbf{C}$$의 둘째 행은 $$a_y=\dot v_y+Vr$$를 상태와 조향각으로 나타낸 것이다. 횡가속도에는 조향각이 바로 나타나므로 $$\mathbf{D}$$를 빠뜨리면 조향할 때마다 추정값에 오차가 생긴다.

Yaw rate만 측정하면 $$\mathbf{C}_r=[0\ \ 1]$$이고 관측 가능성 행렬은 다음과 같다.

$$
\begin{bmatrix}\mathbf{C}_r\\ \mathbf{C}_r\mathbf{A}_2\end{bmatrix}=\begin{bmatrix}0&1\\ a_{21}&a_{22}\end{bmatrix}
$$

$$
\det=-a_{21}=\frac{l_fC_{\alpha f}-l_rC_{\alpha r}}{I_zV}
$$

행렬식이 0이 아닌 조건, 곧 $$l_fC_{\alpha f}\neq l_rC_{\alpha r}$$일 때 $$v_y$$를 관측할 수 있다. 두 값이 같은 neutral steer 차량에서는 횡속도가 yaw rate에 영향을 주지 않아 yaw rate로 횡속도를 알 수 없다. 횡가속도를 함께 측정하면 $$a_{11}\neq0$$이라 $$\mathbf{C}$$의 두 행이 서로 독립이므로, 센서 편향이 없는 선형 모델에서는 항상 관측 가능하다.

### 5.4 실차에서 비교한 추정기

Bou Ghosn 등은 Audi A6로 시내와 시험장을 달린 자료에서 extended Kalman filter(EKF)의 예측 모델만 바꿔 가며 비교했다.

| EKF의 모델 | $$v_y$$, 0.5 g 미만 | $$v_y$$, 0.5 g 초과 | Yaw rate, 0.5 g 미만 | Yaw rate, 0.5 g 초과 |
| :---: | :---: | :---: | :---: | :---: |
| 선형 타이어 bicycle | 0.057 | 0.077 | 0.037 | 0.039 |
| Dugoff 타이어 bicycle | 0.043 | 0.054 | 0.029 | 0.031 |
| Pacejka 타이어 bicycle | 0.041 | 0.050 | 0.016 | 0.023 |
| Pacejka 타이어 네 바퀴 | 0.038 | 0.047 | 0.019 | 0.019 |

_표 6. 추정 오차의 평균 절댓값(Bou Ghosn 등, 2025). $$v_y$$는 m/s, yaw rate는 rad/s다. 0.5 g는 주행 기록마다 구한 횡가속도 최댓값의 경계다._

선형 타이어를 비선형 타이어로 바꿀 때 오차가 가장 크게 줄었다. Bicycle을 네 바퀴로 늘린 효과는 그보다 작다. 같은 연구팀이 sideslip angle만 본 다른 논문에서는 동역학 bicycle 모델 EKF의 평균 오차가 시내 주행(최대 0.35 g)에서 3.98 mrad, 최대 0.85 g의 기동에서 9.79 mrad였고, 큰 기동의 순간 오차는 0.081 rad(4.6°)까지 갔다. 신경망으로 모델 오차를 보정한 관측기는 각각 1.76, 4.42 mrad였다.

표 5의 비교에서는 두 방식의 $$v_y$$ RMSE가 느린 랩에서 비슷했고 빠른 랩에서 벌어졌다. 동역학 쪽 필터는 타이어가 비선형 영역에 들어가면 cornering stiffness의 공분산을 키워 모델을 덜 믿게 했다.

두 방법을 섞을 수도 있다. 직진에 가까울 때는 모델로 가속도 적분의 편향을 지우고, yaw rate와 횡가속도의 측정이 모델의 예측에서 벗어나면 운동학 쪽의 비중을 높인다. 위성항법 수신기의 속도 방향과 안테나 두 개로 구한 방위각을 쓰면 sideslip angle을 직접 얻을 수 있으나 갱신 주기와 수신 상태의 영향을 받는다 ([GNSS/INS의 single antenna와 dual antenna 선택]({% post_url 2026-12-26-sensor-12-gnss-dual-antenna %})). 어느 구성이든 센서 시각이 맞아야 한다.

> 추정기의 잔차 $$\mathbf{y}-\mathbf{C}\hat{\mathbf{x}}-\mathbf{D}\delta$$를 기록해 두면 모델의 유효 범위를 벗어난 구간을 찾을 수 있다. 잔차가 조향과 같은 모양으로 커지면 cornering stiffness나 마찰, 일정한 값으로 남으면 센서 편향이나 노면 횡경사를 의심한다.
{: .prompt-tip }

## 6. 확인 순서와 모델 교체 시점

설계에 쓴 모델로 시뮬레이션하면 모델 오차의 영향이 나타나지 않는다. 선형 모델에서 부호, 평형, 폐루프 근을 확인한 다음 비선형 타이어와 load transfer가 있는 모델에 적용하고, 지연, 센서 잡음, 저마찰을 하나씩 더한다. 한꺼번에 넣으면 성능이 나빠진 원인을 가릴 수 없다.

| 신호 | 의심할 원인 | 바꿀 방향 |
| :---: | :---: | :---: |
| 저속에서만 조향이 떨림 | $$1/V$$ 항, Euler 이산화, 지연 | Kinematic 모델로 전환, ZOH |
| 횡가속도가 커질수록 바깥쪽으로 밀림 | $$K_{us}$$의 증가 | 비선형 feedforward, 비선형 single-track |
| 가감속 중 횡오차가 변함 | 종·횡 타이어 힘의 결합, load transfer | 종방향을 포함한 모델 |
| 조향이 큰데 yaw rate가 늘지 않음 | 앞축 포화 | Slip angle 제약, 마찰 추정 |
| Sideslip angle 추정이 천천히 흐름 | 가속도 편향, 노면 횡경사 | 편향을 상태에 추가 |

_표 7. 주행 중 나타나는 신호와 모델을 바꿀 방향._

## 정리

- 실차 5초 예측에서 kinematic 모델의 횡오차는 정상 선회 약 1.5 m/s²의 0.41 m에서 약 6 m/s²의 2.94 m로 커졌다. 선형 동역학 모델은 같은 조건에서 0.06, 0.46 m였다.
- 경로 오차 모델은 $$\dot e_y=Ve_\psi+v_y$$, $$\dot e_\psi=r-V\kappa_{ref}$$를 bicycle 모델에 붙인 4차 선형식이다. 곡선에서 방향 오차의 기준은 0이 아니라 $$-v_{y,ss}/V$$다.
- 전진 Euler 이산화는 저속에서 발산한다. ZOH를 쓰고, 0에 가까운 속도에서는 kinematic 모델로 바꾼다.
- Sideslip angle 추정은 비선형 타이어를 넣을 때 가장 크게 좋아지고, 어떤 모델이든 큰 횡가속도에서 오차가 커진다.

## 참고 자료

- A. J. Aertssen 외, "Short-Horizon Position Accuracy of Single-Track Models: Implications for Motion Planning of Autonomous Vehicles," 2026. [arXiv:2606.14216](https://arxiv.org/abs/2606.14216)
- J. Kong, M. Pfeiffer, G. Schildbach, F. Borrelli, "Kinematic and Dynamic Vehicle Models for Autonomous Driving Control Design," *IEEE Intelligent Vehicles Symposium*, 2015. [doi:10.1109/IVS.2015.7225830](https://doi.org/10.1109/IVS.2015.7225830)
- A. Bou Ghosn, P. Polack, A. de La Fortelle, "Model Validity in Observers: When to Increase the Complexity of Your Model?," 2025. [arXiv:2502.05479](https://arxiv.org/abs/2502.05479)
- A. Bou Ghosn, M. Nolte, P. Polack, A. de La Fortelle, "A Robust Hybrid Observer for Side-slip Angle Estimation," 2023. [arXiv:2306.04117](https://arxiv.org/abs/2306.04117)
- M. Viehweger 외, "Vehicle State and Tyre Force Estimation: Demonstrations and Guidelines," 2019. [공개본](https://lirias.kuleuven.be/retrieve/559407)
- S. Sagmeister 외, "Analyzing the Impact of Simulation Fidelity on the Evaluation of Autonomous Driving Motion Control," 2026. [arXiv:2602.07984](https://arxiv.org/abs/2602.07984)
- R. Rajamani, *Vehicle Dynamics and Control*, 2nd ed., Springer, 2012

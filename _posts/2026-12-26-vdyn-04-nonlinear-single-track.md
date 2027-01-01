---
title: "3DoF Bicycle 모델의 운동방정식과 마찰 한계"
title_only: true
description: "종방향 DoF, 종 load transfer, brush 타이어와 마찰원을 넣은 3DoF single-track 모델을 유도하고, 한계에서 먼저 포화되는 축과 드리프트 평형을 공개된 시험차 파라미터로 확인한다."
date: 2026-12-26 19:27:00 +0900
categories: [차량 동역학, Vehicle 모델]
group: Bicycle 모델
tags: [single-track, friction-limit, phase-plane, drift-equilibrium, load-transfer]
series: vdyn
series_order: 4
math: true
---

> **이 글의 내용**
>
> - **목적**: 마찰 한계를 넣은 비선형 single-track 모델의 식과, 한계에서 축이 포화된 뒤의 평형과 안정성을 설명한다.
> - **대상**: 회피 기동이나 한계 주행의 제어기와 시뮬레이션을 만드는 사람
> - **다루는 내용**
>   1. **모델의 구조와 식**: 선형 모델과의 차이, 종방향 DoF와 마찰 한계를 넣은 3DoF 식
>   2. **먼저 포화되는 축**: 제동과 구동에 따른 축별 횡가속도 한계
>   3. **평형과 안정성**: 위상 평면과 드리프트 평형, 실차 시험
>   4. **구현과 검산**: 공개된 평형값으로 확인하는 코드
>   5. **유효 범위**: 빠진 요소와 필요한 모델
> - **기준 자료**: Hindiyeh(2013)의 시험차 P1 파라미터와 드리프트 평형
{: .prompt-summary }

선형 bicycle 모델에서는 조향각을 두 배로 주면 횡가속도도 두 배가 된다. 실제 타이어의 힘은 $$\mu F_z$$를 넘지 못하므로, 앞축이 먼저 포화되면 차가 선회 바깥으로 밀리고 뒤축이 먼저 포화되면 sideslip angle이 커진다. 회피 기동과 한계 주행은 이 구간에 들어간다.

## 1. 모델의 구조와 식

### 1.1 선형 모델과의 차이

| 항목 | 선형 bicycle | 비선형 single-track |
| :---: | :---: | :---: |
| DoF | 2 | 3 |
| 상태 | $$v_y,\ r$$ | $$v_x,\ v_y,\ r$$ |
| 전진 속도 | 일정한 파라미터 | 상태 |
| 입력 | $$\delta$$ | $$\delta,\ F_{xf},\ F_{xr}$$ |
| Slip angle | 작은 각 근사 | atan2로 계산 |
| 타이어 횡력 | $$C_\alpha\alpha$$ | Brush 모델 |
| 횡력의 상한 | 없음 | $$\sqrt{(\mu F_z)^2-F_x^2}$$ |
| 종 load transfer | 없음 | 있음 |
| 좌우 load transfer | 없음 | 없음 |
| 추가로 필요한 파라미터 | – | $$\mu,\ h$$ |
| 고정 입력의 평형 | 하나 | 여러 개일 수 있음 |
| 유효 범위 | 횡력이 $$\mu F_z$$보다 충분히 작은 구간 | 축이 포화된 구간과 큰 sideslip angle까지 |

_표 1. 선형 bicycle 모델과 비선형 single-track 모델의 차이. $$\mu$$는 마찰계수, $$h$$는 CG 높이다._

선형 모델의 유도와 understeer gradient는 [2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})에서 다룬다.

### 1.2 가정과 상태

- 축마다 바퀴를 하나로 합친다. 좌우 load transfer와 roll은 없다.
- 상태는 전진 속도 $$v_x$$, 횡속도 $$v_y$$, yaw rate $$r$$이다.
- 종력은 축마다 힘으로 준다. 휠 회전을 풀지 않으므로 바퀴 잠김이나 헛돎은 나타나지 않는다.
- 종 load transfer는 가속도를 지연 없이 따라간다. 구름 저항과 공기 저항은 무시한다.

좌표는 x가 전방, y가 좌측이고 yaw rate, 조향각 $$\delta$$, sideslip angle $$\beta=\arctan(v_y/v_x)$$는 반시계 방향이 양이다.

### 1.3 운동방정식

![비선형 single-track 모델의 평면도와 측면도](/assets/img/vdyn-04-nonlinear-single-track/free-body.svg){: width="640" }
_그림 1. 위는 바퀴 좌표계로 나타낸 축별 힘, 아래는 가속할 때의 종 load transfer._

앞타이어의 힘은 조향된 바퀴 좌표계의 값이므로 $$\delta$$만큼 회전해 차체 좌표계의 힘 $$F_{Xf},\ F_{Yf}$$로 바꾼다.

$$
\begin{aligned}
F_{Xf} &= F_{xf}\cos\delta-F_{yf}\sin\delta\\
F_{Yf} &= F_{xf}\sin\delta+F_{yf}\cos\delta
\end{aligned}
$$

운동방정식은 다음과 같다.

$$
\begin{aligned}
m(\dot v_x-rv_y) &= F_{Xf}+F_{xr}\\
m(\dot v_y+rv_x) &= F_{Yf}+F_{yr}\\
I_z\dot r &= l_fF_{Yf}-l_rF_{yr}
\end{aligned}
$$

$$F_{Xf}$$의 $$-F_{yf}\sin\delta$$는 선회 저항이다. 구름 저항이 없어도 선회 중 속도를 유지하려면 구동력이 필요하다.

### 1.4 종 load transfer

CG 높이가 $$h$$이고 종가속도가 $$a_x=\dot v_x-rv_y$$일 때 두 축의 하중은 다음과 같다. 합은 항상 $$mg$$다.

$$
\begin{aligned}
F_{zf}&=\frac{m\,(g\,l_r-a_xh)}{L}\\[1ex]
F_{zr}&=\frac{m\,(g\,l_f+a_xh)}{L}
\end{aligned}
$$

하중은 $$a_x$$에서, $$a_x$$는 타이어 힘에서, 타이어 힘은 하중에서 나오므로 식이 순환한다. 하중, 힘, 가속도를 차례로 갱신하는 고정점 반복으로 푼다. 직전 스텝의 가속도를 쓰면 간단하지만 결과가 적분 간격에 따라 달라진다.

### 1.5 타이어 힘

큰 sideslip을 다루므로 slip angle에 작은 각 근사를 쓰지 않는다.

$$
\begin{aligned}
\alpha_f&=\delta-\operatorname{atan2}(v_y+l_fr,\ v_x)\\[1ex]
\alpha_r&=-\operatorname{atan2}(v_y-l_rr,\ v_x)
\end{aligned}
$$

횡력에는 brush 모델을 쓰고, 상한은 종력이 쓰고 남은 마찰로 낮춘다. Brush 모델의 유도는 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %})에서 다룬다.

$$
\begin{aligned}
F_{y,\max}&=\sqrt{(\mu F_z)^2-F_x^2}\\[1ex]
s&=\min\!\left(\frac{C_\alpha\lvert\tan\alpha\rvert}{3F_{y,\max}},\,1\right)\\[1ex]
F_y&=F_{y,\max}\left[1-(1-s)^3\right]
\end{aligned}
$$

$$F_y$$의 부호는 $$\alpha$$를 따른다. 종력 지령이 $$\mu F_z$$를 넘으면 $$\mu F_z$$로 자른다.

## 2. 먼저 포화되는 축

### 2.1 축별 횡가속도 한계

정상 선회에서 두 축은 $$F_{yf}=(l_r/L)ma_y$$, $$F_{yr}=(l_f/L)ma_y$$를 나눠 맡는다(작은 조향각). 축이 낼 수 있는 최대 횡력에서 역산하면 축마다 버틸 수 있는 횡가속도가 나온다.

$$
\begin{aligned}
a_{y,f}^{\max}&=\frac{L}{m\,l_r}\sqrt{(\mu F_{zf})^2-F_{xf}^2}\\[1ex]
a_{y,r}^{\max}&=\frac{L}{m\,l_f}\sqrt{(\mu F_{zr})^2-F_{xr}^2}
\end{aligned}
$$

두 값 가운데 작은 쪽의 축이 먼저 포화된다.

### 2.2 제동과 구동의 영향

제동과 구동은 축 하중과 남은 마찰을 함께 바꾼다.

| 조건 | 앞축 하중 | 앞축 종력 | 뒤축 하중 | 뒤축 종력 | 먼저 포화되는 축 |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 종력 없음 | 정적 하중 | 없음 | 정적 하중 | 없음 | 두 축이 같음 |
| 제동, 하중에 비례한 배분 | 증가 | 제동 | 감소 | 제동 | 뒤축 |
| 제동, 앞축만 | 증가 | 제동 | 감소 | 없음 | 제동력이 작으면 뒤축, 크면 앞축 |
| 전륜 구동 가속 | 감소 | 구동 | 증가 | 없음 | 앞축 |
| 후륜 구동 가속 | 감소 | 없음 | 증가 | 구동 | 구동력이 작으면 앞축, 크면 뒤축 |

_표 2. 종력에 따라 먼저 포화되는 축. 2.1의 식에 종 load transfer를 넣어 비교했다._

실차의 제동에서는 제동력 배분과 ABS에 따라 순서가 바뀔 수 있다.

종력이 없으면 두 축의 한계가 똑같이 $$\mu g$$이고, 이 값은 CG 위치나 cornering stiffness와 무관하다. 그래서 $$K_{us}$$가 양수인 차라도 한계에서 앞이 먼저 밀린다는 보장은 없다. 실제 차의 순서는 좌우 load transfer를 앞뒤가 나눠 맡는 비율에 크게 좌우되는데 이 모델에는 그 항이 없다. 한계에서의 understeer, oversteer를 판정하려면 네 바퀴 모델이 필요하다. 네 바퀴 평면 모델은 [휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})에서 다룬다.

## 3. 평형과 안정성

### 3.1 위상 평면

속도와 조향각을 고정하면 상태가 $$(\beta,r)$$ 둘로 줄어 평면에 거동을 그릴 수 있다. Hindiyeh(2013)는 뒤축의 마찰계수를 조금 낮춘 2상태 모델로 8 m/s에서 이 평면을 분석했다.

| 조향각 | 평형의 수 | 안정한 평형 | 드리프트 평형 |
| :---: | :---: | :---: | :---: |
| 0° | 3 | 직진 | 좌선회, 우선회 |
| −5° | 3 | 우선회 | 좌선회, 우선회 |
| −15° | 1 | 없음 | 좌선회 |

_표 3. 8 m/s에서 조향각에 따른 평형. 뒤축 마찰계수는 0.53, 앞축은 0.55다. 출처: Hindiyeh(2013) 3.1절._

드리프트 평형에서는 뒤축이 포화되어 있고, 세 조향각 모두에서 saddle point다. 우측 조향을 키우면 안정한 평형과 우선회 드리프트 평형이 가까워지다가 함께 사라진다.

Saddle로 들어가는 궤적이 안정 영역의 경계다. 이 선을 넘으면 조향을 고정한 채로는 정상 주행으로 돌아오지 못한다. 자세 제어의 개입 기준을 $$\beta$$와 $$r$$의 영역으로 정하는 근거가 되지만, 영역의 크기는 마찰계수에 따라 달라지고 $$\beta$$는 추정해야 하는 값이다.

### 3.2 드리프트 평형

종방향 식까지 넣고 구동력을 미지수로 두면 큰 sideslip을 유지하는 정상 선회 해를 구할 수 있다. $$v_x$$와 $$\delta$$를 정하고 $$\dot v_x=\dot v_y=\dot r=0$$을 풀어 $$(v_y,\ r,\ F_{xr})$$을 찾는다. 뒤축이 포화된 상태에서는 구동력이 뒤축 횡력을 정한다.

$$
F_{yr}=\sqrt{(\mu F_{zr})^2-F_{xr}^2}
$$

구동력을 늘리면 뒤축 횡력이 줄어 뒤가 바깥으로 더 밀린다. 드리프트 중에는 조향각과 구동력이 모두 횡운동을 제어하는 입력이 된다.

### 3.3 실차 시험

Hindiyeh는 시험차 P1에서 드리프트 평형을 목표로 제어기를 시험했다. P1은 뒷바퀴를 전기 모터로 굴리는 steer-by-wire 차량이고, 노면은 아스팔트 위에 자갈이 덮인 곳이다.

| 구분 | 항목 | 기호 | 값 |
| :---: | :---: | :---: | :---: |
| 차량 | 질량 | $$m$$ | 1724 kg |
| | Yaw 관성 | $$I_z$$ | 1300 kg·m² |
| | CG에서 앞축까지의 거리 | $$l_f$$ | 1.35 m |
| | CG에서 뒤축까지의 거리 | $$l_r$$ | 1.15 m |
| | 앞축 cornering stiffness | $$C_{\alpha f}$$ | 120,000 N/rad |
| | 뒤축 cornering stiffness | $$C_{\alpha r}$$ | 175,000 N/rad |
| | 마찰계수 | $$\mu$$ | 0.55 |
| 목표 평형 | 전진 속도 | $$v_x$$ | 8 m/s |
| | 조향각 | $$\delta$$ | −12° |
| | 뒤축 구동력 | $$F_{xr}$$ | 2293 N |
| | Sideslip angle | $$\beta$$ | −20.44° |
| | Yaw rate | $$r$$ | 0.600 rad/s |

_표 4. P1의 파라미터와 드리프트 시험의 목표 평형. 출처: Hindiyeh(2013) Table 2.2, Table 4.3, 3.2.2절._

왼쪽으로 도는데 조향은 오른쪽인 counter steer 상태다. 논문이 이 평형에서 구한 선형 모델의 극은 −9.742, 2.774, 0.1371 1/s로, 양수인 극이 둘이라 입력을 고정하면 유지되지 않는다. 조향과 구동력을 함께 쓰는 제어기로는 안전 운전자가 시험을 끝낼 때까지 30 s 넘게 드리프트를 유지했고, $$\beta$$의 오차가 3~5°를 넘는 일은 드물었다. 저자는 큰 편차의 주된 원인을 노면 마찰의 변화로 설명한다.

조향만 쓴 제어기의 목표는 $$\beta=-27.7^\circ$$였다. 이 시험에서는 상태가 목표 근처로 여러 번 돌아왔지만, 끝에는 yaw rate가 크게 떨어지며 드리프트에서 빠져나왔다. 드리프트 중에는 앞축도 거의 포화되어 있어 조향으로 앞축 횡력을 줄일 수는 있어도 더 늘리기 어렵다.

## 4. 구현과 검산

### 4.1 계산 코드

3.3의 평형을 상태 미분 함수에 넣으면 세 미분값이 0에 가까워야 한다. P1의 CG 높이는 논문 표에 없으므로 load transfer는 제외했다. 논문의 모델도 이 항을 쓰지 않는다.

**Python**

```python
from __future__ import annotations

import math

G, M, IZ = 9.81, 1724.0, 1300.0
LF, LR = 1.35, 1.15
CF, CR, MU = 120000.0, 175000.0, 0.55
FZF = M * G * LR / (LF + LR)
FZR = M * G * LF / (LF + LR)


def brush(alpha: float, stiffness: float, limit: float) -> float:
    """횡력 [N]. limit은 종력이 쓰고 남은 마찰 한계."""
    s = min(stiffness * abs(math.tan(alpha)) / (3.0 * max(limit, 1.0)), 1.0)
    return math.copysign(limit * (1.0 - (1.0 - s) ** 3), alpha)


def derivatives(vx: float, vy: float, r: float, steer: float, fxr: float) -> tuple[float, float, float]:
    """후륜 구동 single-track 모델의 (dvx, dvy, dr)."""
    drive = max(-MU * FZR, min(fxr, MU * FZR))
    alpha_f = steer - math.atan2(vy + LF * r, vx)
    alpha_r = -math.atan2(vy - LR * r, vx)
    fyf = brush(alpha_f, CF, MU * FZF)
    fyr = brush(alpha_r, CR, math.sqrt((MU * FZR) ** 2 - drive**2))
    ax = (drive - fyf * math.sin(steer)) / M
    ay = (fyf * math.cos(steer) + fyr) / M
    return ax + r * vy, ay - r * vx, (LF * fyf * math.cos(steer) - LR * fyr) / IZ


VX, R = 8.0, 0.600
VY = VX * math.tan(math.radians(-20.44))
STEER, FXR = math.radians(-12.0), 2293.0
print("case dvx dvy dr")
for name, fxr in (("paper", FXR), ("+10%", 1.1 * FXR), ("-10%", 0.9 * FXR)):
    d = derivatives(VX, VY, R, STEER, fxr)
    print(f"{name} {d[0]:.3f} {d[1]:.3f} {d[2]:.3f}")
print(f"lateral acceleration {R * VX:.2f} m/s^2, limit {MU * G:.2f} m/s^2")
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
#include <string_view>

namespace single_track {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t gravity{9.81};
constexpr float64_t deg_to_rad{3.14159265358979323846 / 180.0};
constexpr float64_t mass{1724.0};
constexpr float64_t inertia{1300.0};
constexpr float64_t l_f{1.35};
constexpr float64_t l_r{1.15};
constexpr float64_t c_f{120000.0};
constexpr float64_t c_r{175000.0};
constexpr float64_t mu{0.55};
constexpr float64_t f_zf{(mass * gravity * l_r) / (l_f + l_r)};
constexpr float64_t f_zr{(mass * gravity * l_f) / (l_f + l_r)};

struct State {
  float64_t vx{0.0};
  float64_t vy{0.0};
  float64_t r{0.0};
};

struct Case {
  std::string_view name{};
  float64_t scale{1.0};
};

// 횡력 [N]. limit은 종력이 쓰고 남은 마찰 한계.
[[nodiscard]] inline float64_t brush(const float64_t alpha, const float64_t stiffness,
                                     const float64_t limit) noexcept {
  const float64_t s{
      std::min((stiffness * std::abs(std::tan(alpha))) / (3.0 * std::max(limit, 1.0)), 1.0)};
  const float64_t rest{1.0 - s};
  return std::copysign(limit * (1.0 - (rest * rest * rest)), alpha);
}

// 후륜 구동 single-track 모델의 상태 미분.
[[nodiscard]] inline State derivatives(const State& x, const float64_t steer,
                                       const float64_t fxr) noexcept {
  constexpr float64_t rear_limit{mu * f_zr};
  const float64_t drive{std::clamp(fxr, -rear_limit, rear_limit)};
  const float64_t alpha_f{steer - std::atan2(x.vy + (l_f * x.r), x.vx)};
  const float64_t alpha_r{-std::atan2(x.vy - (l_r * x.r), x.vx)};
  const float64_t fyf{brush(alpha_f, c_f, mu * f_zf)};
  const float64_t fyr{brush(alpha_r, c_r, std::sqrt((rear_limit * rear_limit) - (drive * drive)))};
  const float64_t ax{(drive - (fyf * std::sin(steer))) / mass};
  const float64_t ay{((fyf * std::cos(steer)) + fyr) / mass};
  return State{ax + (x.r * x.vy), ay - (x.r * x.vx),
               ((l_f * fyf * std::cos(steer)) - (l_r * fyr)) / inertia};
}

inline void run() {
  constexpr std::array<Case, 3U> cases{Case{"paper", 1.0}, Case{"+10%", 1.1}, Case{"-10%", 0.9}};
  constexpr float64_t vx{8.0};
  constexpr float64_t yaw_rate{0.600};
  constexpr float64_t drive{2293.0};
  const State x{vx, vx * std::tan(-20.44 * deg_to_rad), yaw_rate};
  std::cout << std::fixed << std::setprecision(3) << "case dvx dvy dr\n";
  for (const Case& c : cases) {
    const State d{derivatives(x, -12.0 * deg_to_rad, c.scale * drive)};
    std::cout << c.name << ' ' << d.vx << ' ' << d.vy << ' ' << d.r << '\n';
  }
  std::cout << std::setprecision(2) << "lateral acceleration " << (yaw_rate * vx)
            << " m/s^2, limit " << (mu * gravity) << " m/s^2\n";
}

}  // namespace single_track

int main() {
  try {
    single_track::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

### 4.2 결과와 검산

두 프로그램의 출력은 같다. 미분값의 단위는 m/s², m/s², rad/s²다.

```text
case dvx dvy dr
paper 0.000 -0.048 -0.086
+10% 0.133 -0.120 0.024
-10% -0.133 0.016 -0.184
lateral acceleration 4.80 m/s^2, limit 5.40 m/s^2
```

논문의 평형값을 넣은 첫 행은 완전히 0이 아니다. 논문은 평형을 풀 때 $$\cos\delta\approx1$$로 놓았고 이 코드는 그대로 두었기 때문이다. $$\cos\delta=1$$로 바꿔 같은 식을 풀면 $$\beta=-20.44^\circ$$, $$r=0.600$$ rad/s, $$F_{xr}=2293$$ N으로 논문과 같다. 논문의 sideslip 식 $$\dot\beta=(F_{yf}+F_{yr})/(mv_x)-r$$을 써서 이 평형에서 선형화하면 극도 −9.742, 2.774, 0.1371 1/s로 같게 나온다. $$\cos\delta$$를 그대로 두고 풀면 평형은 $$\beta=-20.61^\circ$$, $$F_{xr}=2301$$ N이 된다.

구동력을 10 % 늘리면 뒤축 횡력이 줄어 $$\dot r$$이 양의 쪽으로, 10 % 줄이면 음의 쪽으로 움직인다. 3.2의 식에서 예상한 방향과 같다. 이 값은 공개 파라미터를 식에 넣은 계산이며 시험에서 측정한 가속도가 아니다.

평형을 직접 찾을 때는 이 함수를 비선형 방정식 해석기에 넣는다. 같은 입력에 보통의 선회, saddle, 드리프트 해가 함께 있을 수 있어 해석기는 초기값에 가까운 해로 간다. 조향각을 조금씩 바꾸며 직전 해를 초기값으로 넘기면 한 갈래를 따라갈 수 있다. 그 밖에 직진 정속에서 하중 합이 $$mg$$인지, 작은 조향에서 yaw rate가 선형 모델의 $$V/(L+K_{us}V^2)$$와 같은지 확인한다.

## 5. 유효 범위

| 상황 | 이 모델의 한계 | 필요한 모델 | 관련 글 |
| :---: | --- | :---: | :---: |
| 한계에서 먼저 포화되는 축의 판정 | 좌우 load transfer와 roll stiffness 배분이 없음 | 네 바퀴 평면 모델 | [휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %}) |
| ABS, traction control, 좌우 제동력 차이 | 휠 회전과 바퀴별 힘이 없음 | 휠 회전을 포함한 모델 | [휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %}) |
| 급조향 직후의 하중 변화 | Roll의 과도 응답이 없음 | Roll DoF를 넣은 모델 | [Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %}) |
| 정지 부근 | 속도가 0이면 slip angle이 정의되지 않음 | Kinematic 모델 | [Kinematic bicycle 모델의 유도와 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %}) |

_표 5. 비선형 single-track 모델로 다룰 수 없는 상황과 필요한 모델._

종력이 없을 때 두 축의 한계가 같으므로 앞뒤 마찰계수가 조금만 달라도 먼저 포화되는 축이 바뀐다. 3.1의 2상태 해석에서도 앞 0.55, 뒤 0.53이라는 작은 차이가 뒤축을 먼저 포화시켰다. 한계 근처를 계산할 때는 $$\mu$$를 바꿔 가며 먼저 포화되는 축이 달라지는지 확인한다.

## 정리

- 종방향 DoF, 종 load transfer, 비선형 타이어, 마찰원을 넣으면 마찰 한계가 있는 3DoF 모델이 된다.
- 종력이 없을 때 두 축의 한계는 똑같이 $$\mu g$$다. 하중에 비례해 배분한 제동에서는 뒤축, 전륜 구동 가속에서는 앞축이 먼저 포화된다.
- 드리프트 평형은 존재하지만 조향과 구동력을 고정하면 불안정하다. P1 시험에서는 두 입력을 함께 쓴 제어기가 30 s 넘게 유지했다.
- 공개된 평형값을 상태 미분 함수에 넣어 보면 구현의 부호와 단위 오류를 찾을 수 있다.

## 참고 자료

- R. Y. Hindiyeh, *Dynamics and Control of Drifting in Automobiles*, Ph.D. dissertation, Stanford University, 2013. <https://ddl.stanford.edu/publications/thesis/dynamics-and-control-drifting-automobiles>
- H. B. Pacejka, *Tire and Vehicle Dynamics*, 3rd ed., Butterworth-Heinemann, 2012 (타이어 모델을 더 볼 책)

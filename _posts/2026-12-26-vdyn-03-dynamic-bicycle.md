---
title: "2DoF Bicycle 모델의 운동방정식과 understeer gradient"
title_only: true
description: "횡속도와 yaw rate 두 상태를 갖는 선형 bicycle 모델을 유도하고, understeer gradient와 안정성 조건, 실차 정상 선회 시험값과 도로 주행 데이터 검증 결과를 정리한다."
date: 2026-12-26 19:26:00 +0900
categories: [차량 동역학, Vehicle 모델]
group: Bicycle 모델
tags: [dynamic-bicycle, understeer-gradient, characteristic-speed, yaw-rate, cornering-stiffness]
series: vdyn
series_order: 3
math: true
---

> **이 글의 내용**
>
> - **목적**: 2DoF 선형 bicycle 모델의 식과 understeer gradient, 모델을 쓸 수 있는 범위를 설명한다.
> - **대상**: 차선 유지 제어기나 yaw rate 기준값을 설계하는 사람
> - **다루는 내용**
>   1. **운동방정식**: 가정과 2DoF 식
>   2. **조종 특성**: Understeer gradient로 정해지는 gain과 안정성
>   3. **실차에서 구한 값**: 정상 선회 시험과 도로 주행 데이터의 결과
>   4. **구현과 검산**: 행렬과 정상상태 식을 대조하는 코드
>   5. **유효 범위**: 다른 모델로 바꿀 조건
> - **기준 자료**: Plank(2007)의 정상 선회 시험, Hernandez Vicente 등(2021)의 도로 주행 데이터, Hindiyeh(2013)의 시험차 파라미터
{: .prompt-summary }

정상 선회의 조향각과 yaw rate 기준값은 앞뒤 축의 cornering stiffness에 따라 달라진다. 3.1의 시험에서는 같은 차의 cornering stiffness가 선회 방향에 따라 1.7~1.8배 다르게 나왔다. 계산에 넣은 값이 어떤 시험에서 나왔는지 알아야 모델의 결과를 해석할 수 있다.

## 1. 운동방정식

### 1.1 가정과 좌표

- 전진 속도 $$V$$는 일정하고, 구동과 제동이 횡운동에 영향을 주지 않는다.
- 좌우 바퀴를 축마다 하나로 합친다. Roll과 pitch, 좌우 load transfer는 없다.
- 조향각과 slip angle이 작고, 횡력은 slip angle에 비례한다.

좌표는 x가 전방, y가 좌측이고 yaw rate $$r$$, 조향각 $$\delta$$, sideslip angle $$\beta\approx v_y/V$$는 반시계 방향이 양이다. 파라미터는 질량 $$m$$, yaw 관성 $$I_z$$, CG에서 앞축과 뒤축까지의 거리 $$l_f, l_r$$, 축당 cornering stiffness $$C_{\alpha f}, C_{\alpha r}$$의 여섯 개다.

### 1.2 2DoF 식

![2DoF bicycle 모델의 자유 물체도](/assets/img/vdyn-03-dynamic-bicycle/free-body.svg){: width="680" }
_그림 1. 좌선회 중의 힘과 slip angle. 고속 선회에서는 CG의 속도가 바깥쪽을 향해 β가 음이 된다._

차체 좌표계가 yaw rate $$r$$로 회전하므로 횡가속도는 $$a_y=\dot v_y+Vr$$이다. 횡방향과 yaw의 운동방정식, 두 축의 slip angle은 다음과 같다.

$$
\begin{aligned}
m(\dot v_y+Vr)&=C_{\alpha f}\alpha_f+C_{\alpha r}\alpha_r\\[1ex]
I_z\dot r&=l_fC_{\alpha f}\alpha_f-l_rC_{\alpha r}\alpha_r
\end{aligned}
$$

$$
\begin{aligned}
\alpha_f&=\delta-\frac{v_y+l_fr}{V}\\[1ex]
\alpha_r&=-\frac{v_y-l_rr}{V}
\end{aligned}
$$

상태를 $$x=[v_y,\ r]^T$$로 놓고 정리하면 $$\dot x=Ax+B\delta$$가 된다. $$k=l_fC_{\alpha f}-l_rC_{\alpha r}$$로 줄여 쓴다.

$$
A=\begin{bmatrix}
-\dfrac{C_{\alpha f}+C_{\alpha r}}{mV} & -V-\dfrac{k}{mV}\\[2ex]
-\dfrac{k}{I_zV} & -\dfrac{l_f^2C_{\alpha f}+l_r^2C_{\alpha r}}{I_zV}
\end{bmatrix}
$$

$$
B=\begin{bmatrix}\dfrac{C_{\alpha f}}{m}\\[2ex]\dfrac{l_fC_{\alpha f}}{I_z}\end{bmatrix}
$$

대각항은 타이어가 횡운동과 yaw를 감쇠시키는 크기이며 속도에 반비례한다. $$V$$로 나누므로 정지 부근에서는 쓸 수 없고, 저속에서는 kinematic 모델로 전환한다. Kinematic 모델은 [Kinematic bicycle 모델의 유도와 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %})에서 다룬다.

## 2. 조종 특성

조종 특성은 understeer gradient $$K_{us}$$의 부호에 따라 셋으로 나뉜다.

| 항목 | Understeer | Neutral | Oversteer |
| :---: | :---: | :---: | :---: |
| $$K_{us}$$ | 양 | 0 | 음 |
| 정상 선회의 조향각 | $$L/R_c$$보다 큼 | $$L/R_c$$ | $$L/R_c$$보다 작음 |
| Yaw rate gain | $$V_{ch}$$에서 최대, neutral의 절반 | $$V/L$$ | $$V_{cr}$$에서 무한대 |
| 조향을 고정했을 때의 안정성 | 모든 속도에서 안정 | 모든 속도에서 안정 | $$V_{cr}$$ 위에서 발산 |

_표 1. $$K_{us}$$의 부호에 따른 조종 특성. $$L=l_f+l_r$$은 축거, $$R_c$$는 선회 반경, $$V_{ch}$$는 characteristic speed, $$V_{cr}$$은 critical speed다._

### 2.1 Understeer gradient

정상 선회에서는 $$\dot v_y=\dot r=0$$이고 $$a_y=V^2/R_c$$다. 모멘트 평형에서 두 축은 $$F_{yf}=(l_r/L)ma_y$$, $$F_{yr}=(l_f/L)ma_y$$를 나눠 맡고, 두 slip angle의 차이에서는 $$v_y$$가 사라져 $$\alpha_f-\alpha_r=\delta-L/R_c$$가 남는다. 둘을 합치면 정상 선회에 필요한 조향각이 나온다.

$$
\begin{aligned}
\delta&=\frac{L}{R_c}+K_{us}a_y\\[1ex]
K_{us}&=\frac{m}{L}\left(\frac{l_r}{C_{\alpha f}}-\frac{l_f}{C_{\alpha r}}\right)
\end{aligned}
$$

첫 항은 kinematic 모델의 조향각이고, 둘째 항은 앞뒤 slip angle의 차이만큼 더하거나 빼는 조향각이다. $$K_{us}$$가 양이면 understeer, 음이면 oversteer다. 문헌에서는 $$K_{us}g$$를 rad/g나 °/g로 적은 값이 많으므로 옮길 때 단위를 확인한다.

### 2.2 Yaw rate gain과 sideslip angle

정상 선회의 조향각 식에 $$1/R_c=r/V$$를 넣으면 yaw rate gain이 나온다.

$$
\left.\frac{r}{\delta}\right|_{ss}=\frac{V}{L+K_{us}V^2}
$$

$$
V_{ch}=\sqrt{\frac{L}{K_{us}}},\qquad V_{cr}=\sqrt{-\frac{L}{K_{us}}}
$$

Understeer 차량의 gain은 characteristic speed $$V_{ch}$$에서 최대가 되고, 이때 값은 neutral 차량의 절반이다. Oversteer 차량은 critical speed $$V_{cr}$$에서 gain이 무한대가 된다.

![속도에 따른 yaw rate gain의 모양](/assets/img/vdyn-03-dynamic-bicycle/gain-shape.svg){: width="680" }
_그림 2. 정상상태 식을 그린 것이다. 두 축은 $$V_0=\sqrt{L/\lvert K_{us}\rvert}$$로 정규화했다._

Sideslip angle은 뒤축의 slip angle에서 구한다.

$$
\beta_{ss}=\frac{1}{R_c}\left(l_r-\frac{l_f\,mV^2}{L\,C_{\alpha r}}\right)
$$

저속에서는 선회 방향과 같은 부호이고, 괄호가 0이 되는 속도를 넘으면 반대가 된다. 이 속도는 안정성과 관계가 없다. 안정성은 2.3의 조건으로 판정한다.

### 2.3 고속 안정성

특성방정식 $$s^2+2\zeta\omega_ns+\omega_n^2=0$$의 계수는 $$A$$의 행렬식과 대각합에서 나온다.

$$
\omega_n^2=\frac{C_{\alpha f}C_{\alpha r}L^2}{mI_zV^2}\left(1+\frac{K_{us}V^2}{L}\right)
$$

$$
2\zeta\omega_n=\frac{C_{\alpha f}+C_{\alpha r}}{mV}+\frac{l_f^2C_{\alpha f}+l_r^2C_{\alpha r}}{I_zV}
$$

감쇠 항은 항상 양수이므로 안정성은 $$\omega_n^2$$의 부호로 정해진다. $$K_{us}\ge0$$이면 모든 속도에서 안정하고, $$K_{us}<0$$이면 $$V_{cr}$$ 위에서 조향을 고정한 채로는 발산한다. 운전자나 제어기가 조향으로 되먹임하면 그 위에서도 달릴 수 있지만 여유가 준다.

안정한 차도 속도가 오르면 감쇠 항이 $$1/V$$로 줄어 응답이 더 오래 흔들린다. 정상상태 식으로 만든 yaw rate 기준값을 고속에서 그대로 쓰면 과도 구간에서 실제와 어긋나므로, 기준값에 이 2차계의 지연을 함께 넣는다.

## 3. 실차에서 구한 값

### 3.1 정상 선회 시험

Plank(2007)은 2007년형 Chevrolet Malibu로 반경 30.5 m 원을 5~30 mph 정속으로 돌며 조향각과 횡가속도를 측정했다. 7.5 mph와 12.5 mph 시험은 데이터 수집 문제로 빠졌고, 질량 1570 kg은 공차 중량에 탑승자와 장비의 무게를 더한 추정값이다. 조향각을 횡가속도에 대해 그린 직선의 기울기가 $$K_{us}g$$다. 뒤축 cornering stiffness는 속도를 천천히 올리며 sideslip angle이 0이 되는 순간을 찾아 구했다. 2.2의 식에서 $$\beta_{ss}=0$$으로 놓으면 미지수가 뒤축 cornering stiffness 하나만 남는다. $$V_{\beta=0}$$은 이때의 속도다.

$$
C_{\alpha r}=\frac{m\,l_f}{L}\,\frac{V_{\beta=0}^2}{l_r}
$$

| 항목 | 시계 방향 | 반시계 방향 |
| --- | :---: | :---: |
| Understeer gradient | 0.0643 rad/g | 0.0494 rad/g |
| Sideslip이 0인 속도 | 6.953 m/s | 9.433 m/s |
| 뒤축 cornering stiffness | 17,263 N/rad | 31,774 N/rad |
| 앞축 cornering stiffness(조향각으로 계산) | 22,234 N/rad | 37,870 N/rad |

_표 2. Malibu의 정상 선회 시험 결과. Cornering stiffness는 축당 값이고 부호는 이 글의 규약에 맞췄다. 출처: Plank(2007) 4장._

Understeer gradient도 좌우가 30 % 다르다. 저자는 무게가 왼쪽에 51.7 % 실린 것을 원인으로 들며 시험 오차가 아닐 수 있다고 보았다. Cornering stiffness는 차이가 더 커서 1.7~1.8배다. 계산식이 속도의 제곱에 비례하므로 sideslip이 0인 속도를 5 % 잘못 읽으면 cornering stiffness는 약 10 % 틀린다. 반시계 방향의 값은 끊긴 yaw 데이터를 외삽해 구했다. 저자는 다른 차와 타이어의 자료에 비해 값이 작다는 점을 들어, 이 cornering stiffness가 부정확할 가능성이 매우 크다고 결론지었다.

정상 선회 시험으로는 $$K_{us}$$를 먼저 정하고, 좌우를 따로 측정해 평균한다. 정상 선회의 조향각과 yaw rate만으로는 $$C_{\alpha f}$$와 $$C_{\alpha r}$$을 나눌 수 없다. 같은 $$K_{us}$$를 주는 두 cornering stiffness의 조합이 무수히 많기 때문이다. 나누려면 정확한 sideslip angle이나 과도 응답이 필요하다. 시험과 추정 방법은 [차량 모델 파라미터 추정과 시험 검증]({% post_url 2026-12-26-vdyn-13-parameter-id %})에서 다룬다.

### 3.2 도로 주행 데이터

Hernandez Vicente 등(2021)은 Lancia Delta로 이탈리아 공도를 108 km 달린 데이터로 모델을 비교했다. 2501 s 구간으로 파라미터를 추정하고, 추정에 쓰지 않은 2383 s 구간으로 yaw rate를 검증했다.

| 횡방향 모델 | Fit [%] | 설명한 분산 [%] |
| --- | :---: | :---: |
| 선형 물리 모델(cornering stiffness 2개와 기준 속도 추정) | 62.5 | 86.1 |
| 비선형 물리 모델(Magic Formula) | 43.0 | 66.7 |
| 데이터로 맞춘 2차 state-space 모델 | 63.5 | 86.8 |

_표 3. 검증 구간의 yaw rate 예측 결과. Fit은 100이면 완전히 일치, 0이면 평균값으로 예측한 것과 같다. 출처: Hernandez Vicente 등(2021) Table I._

비선형 물리 모델의 fit은 선형 물리 모델보다 19.5 %p 낮았다. 저자들은 초기값을 1000번 바꿔 최적화했지만, 차량 정보가 부족한 상태에서 비선형 파라미터를 제대로 찾기 어려웠다고 설명한다. 일상 주행처럼 횡가속도가 크지 않은 데이터에는 포화 구간의 정보가 적다. 이런 데이터로 추정할 때는 선형 모델부터 맞추고, 비선형 파라미터는 큰 횡가속도의 시험 데이터가 있을 때 추가한다.

## 4. 구현과 검산

### 4.1 계산 코드

코드의 첫 부분은 Malibu의 시험값에서 $$K_{us}$$와 뒤축 cornering stiffness를 다시 계산한다. 둘째 부분은 Stanford의 시험차 P1에 대해 공개된 파라미터(Hindiyeh, 2013, Table 2.2. 자갈 노면에서 축별 횡력을 맞춘 값)를 행렬에 넣고, 정상상태 gain을 행렬로 푼 값과 식으로 구한 값을 비교한다.

**Python**

```python
from __future__ import annotations

import math
from dataclasses import dataclass

G = 9.81


@dataclass(frozen=True)
class Vehicle:
    m: float
    iz: float
    lf: float
    lr: float
    cf: float  # 축당 cornering stiffness [N/rad]
    cr: float


def matrices(p: Vehicle, v: float) -> tuple[list[list[float]], list[float]]:
    """x = [v_y, r], u = delta."""
    k = p.lf * p.cf - p.lr * p.cr
    a = [[-(p.cf + p.cr) / (p.m * v), -v - k / (p.m * v)],
         [-k / (p.iz * v), -(p.lf**2 * p.cf + p.lr**2 * p.cr) / (p.iz * v)]]
    return a, [p.cf / p.m, p.lf * p.cf / p.iz]


# 1) Malibu 정상 선회 시험 (Plank, 2007)
WHEELBASE, L_R, REAR_MASS = 2.737, 1.686, 602.0  # m, m, 뒤축이 받치는 질량 kg
kus = 0.5 * (0.0643 + 0.0494) / G
print(f"Kus {math.degrees(kus) * G:.2f} deg/g, Vch {math.sqrt(WHEELBASE / kus):.1f} m/s")
for speed in (6.953, 9.433):
    print(f"Cr {REAR_MASS * speed**2 / L_R:.0f} N/rad")

# 2) P1의 정상상태 gain과 특성근 (Hindiyeh, 2013)
P1 = Vehicle(1724.0, 1300.0, 1.35, 1.15, 120000.0, 175000.0)
base = P1.lf + P1.lr
kus = P1.m / base * (P1.lr / P1.cf - P1.lf / P1.cr)
print("V gain(matrix) gain(formula) wn zeta")
for v in (10.0, 20.0):
    a, b = matrices(P1, v)
    det = a[0][0] * a[1][1] - a[0][1] * a[1][0]
    gain = (a[1][0] * b[0] - a[0][0] * b[1]) / det
    wn = math.sqrt(det)
    zeta = -(a[0][0] + a[1][1]) / (2.0 * wn)
    print(f"{v:.0f} {gain:.3f} {v / (base + kus * v * v):.3f} {wn:.2f} {zeta:.2f}")
```

**C++17**

```cpp
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace bicycle {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t gravity{9.81};
constexpr float64_t rad_to_deg{180.0 / 3.14159265358979323846};

struct Vehicle {
  float64_t m{0.0};
  float64_t iz{0.0};
  float64_t lf{0.0};
  float64_t lr{0.0};
  float64_t cf{0.0};  // 축당 cornering stiffness [N/rad]
  float64_t cr{0.0};
};

struct Model {
  float64_t a11{0.0};
  float64_t a12{0.0};
  float64_t a21{0.0};
  float64_t a22{0.0};
  float64_t b1{0.0};
  float64_t b2{0.0};
};

// x = [v_y, r], u = delta.
[[nodiscard]] inline Model matrices(const Vehicle& p, const float64_t v) noexcept {
  const float64_t k{(p.lf * p.cf) - (p.lr * p.cr)};
  const float64_t damping{(p.lf * p.lf * p.cf) + (p.lr * p.lr * p.cr)};
  return Model{-(p.cf + p.cr) / (p.m * v), -v - (k / (p.m * v)), -k / (p.iz * v),
               -damping / (p.iz * v),      p.cf / p.m,           (p.lf * p.cf) / p.iz};
}

// Malibu 정상 선회 시험 (Plank, 2007)
inline void malibu() {
  constexpr float64_t wheelbase{2.737};
  constexpr float64_t l_r{1.686};
  constexpr float64_t rear_mass{602.0};  // 뒤축이 받치는 질량 [kg]
  constexpr std::array<float64_t, 2U> speeds{6.953, 9.433};
  constexpr float64_t kus{(0.5 * (0.0643 + 0.0494)) / gravity};
  std::cout << std::fixed << std::setprecision(2) << "Kus " << (kus * rad_to_deg * gravity)
            << " deg/g, Vch " << std::setprecision(1) << std::sqrt(wheelbase / kus) << " m/s\n";
  for (const float64_t speed : speeds) {
    std::cout << std::setprecision(0) << "Cr " << ((rear_mass * speed * speed) / l_r) << " N/rad\n";
  }
}

// P1의 정상상태 gain과 특성근 (Hindiyeh, 2013)
inline void p1() {
  constexpr Vehicle p{1724.0, 1300.0, 1.35, 1.15, 120000.0, 175000.0};
  constexpr std::array<float64_t, 2U> speeds{10.0, 20.0};
  constexpr float64_t base{p.lf + p.lr};
  constexpr float64_t kus{(p.m / base) * ((p.lr / p.cf) - (p.lf / p.cr))};
  std::cout << "V gain(matrix) gain(formula) wn zeta\n";
  for (const float64_t v : speeds) {
    const Model s{matrices(p, v)};
    const float64_t det{(s.a11 * s.a22) - (s.a12 * s.a21)};
    const float64_t gain{((s.a21 * s.b1) - (s.a11 * s.b2)) / det};
    const float64_t wn{std::sqrt(det)};
    const float64_t zeta{-(s.a11 + s.a22) / (2.0 * wn)};
    std::cout << std::setprecision(0) << v << std::setprecision(3) << ' ' << gain << ' '
              << (v / (base + (kus * v * v))) << std::setprecision(2) << ' ' << wn << ' ' << zeta
              << '\n';
  }
}

inline void run() {
  malibu();
  p1();
}

}  // namespace bicycle

int main() {
  try {
    bicycle::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

### 4.2 결과와 검산

두 프로그램의 출력은 같다.

```text
Kus 3.26 deg/g, Vch 21.7 m/s
Cr 17262 N/rad
Cr 31772 N/rad
V gain(matrix) gain(formula) wn zeta
10 3.804 3.804 24.82 1.04
20 6.632 6.632 13.29 0.97
```

뒤축 cornering stiffness는 논문의 값과 2 N/rad 안에서 맞는다. P1의 두 gain이 같으므로 행렬과 정상상태 식이 서로 어긋나지 않는다. P1의 숫자는 공개 파라미터를 식에 넣은 계산이고, 그 속도에서 측정한 응답이 아니다.

구현을 바꾸면 극단 조건도 확인한다. $$l_f=l_r$$, $$C_{\alpha f}=C_{\alpha r}$$이면 $$K_{us}=0$$이어야 하고, 아주 낮은 속도에서 $$r/\delta$$는 $$V/L$$로 수렴해 kinematic 모델과 같아져야 한다.

### 4.3 자주 틀리는 부분

- 바퀴당 cornering stiffness를 축당 값 자리에 넣으면 understeer 부호는 그대로인데 $$K_{us}$$가 두 배가 된다.
- 핸들 각을 $$\delta$$에 넣으면 gain이 조향비만큼 틀린다. $$\delta$$는 앞바퀴 각이다.
- 타이어 시험기에서 측정한 cornering stiffness를 그대로 넣으면 실차의 $$K_{us}$$와 맞지 않는다. 실차 값에는 조향계 compliance, roll steer, load transfer의 영향이 섞여 있어, 이 모델의 cornering stiffness는 그 효과를 모두 합친 유효값이다.

## 5. 유효 범위

이 모델에는 마찰 한계가 없다. 예측한 축 횡력이 $$\mu F_z$$에 가까우면 결과를 쓰지 않는다. Brush 모델과 비교하면 선형 횡력은 $$1/(1-s+s^2/3)$$배이고, $$s=C_\alpha\tan\alpha/(3\mu F_z)$$다. $$s=0.1$$이면 brush 모델의 횡력은 $$\mu F_z$$의 27 %이고, 선형 횡력은 이보다 11 % 크다. Brush 식의 유도는 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %})에서 다룬다.

| 상황 | 필요한 모델 | 관련 글 |
| --- | :---: | :---: |
| 횡가속도가 타이어의 선형 구간을 벗어남 | 비선형 single-track | [비선형 single-track 모델과 마찰 한계]({% post_url 2026-12-26-vdyn-04-nonlinear-single-track %}) |
| 제동이나 가속을 하며 선회 | 종방향 DoF와 combined slip | [비선형 single-track 모델과 마찰 한계]({% post_url 2026-12-26-vdyn-04-nonlinear-single-track %}) |
| Roll angle, 바퀴 하중, 전복 여유가 필요함 | Yaw-roll 모델 | [Yaw-roll 모델과 rollover 지표]({% post_url 2026-12-26-vdyn-05-yaw-roll %}) |

_표 4. 2DoF 모델을 다른 모델로 바꾸는 조건._

이 모델을 경로 추종 제어기와 추정기에 넣는 방법은 [제어기와 상태 추정기용 차량 모델]({% post_url 2026-12-26-vdyn-14-control-estimation %})에서 다룬다.

## 정리

- 정상 선회의 조향각은 $$\delta=L/R_c+K_{us}a_y$$이고, $$K_{us}$$의 부호가 고속 안정성을 정한다.
- Malibu 시험에서 $$K_{us}$$는 좌우 30 %, cornering stiffness는 1.7~1.8배 차이가 났다. 정상 선회 시험으로는 $$K_{us}$$부터 정한다.
- 도로 주행 데이터의 검증 구간에서 선형 물리 모델은 yaw rate 분산의 86 %, 비선형 물리 모델은 67 %를 설명했다.
- 마찰 한계가 없으므로 횡력이 $$\mu F_z$$에 가까운 영역에는 쓰지 않는다.

## 참고 자료

- D. J. Plank, "Vehicle to Vehicle Comparison of Tire and Chassis Dynamics," honors thesis, The Pennsylvania State University, 2007. <https://www.me.psu.edu/toboldlygo/Publications/Theses/2007_Plank_Honors.pdf>
- B. A. Hernandez Vicente, S. S. James, S. R. Anderson, "Linear System Identification Versus Physical Modeling of Lateral-Longitudinal Vehicle Dynamics," *IEEE Transactions on Control Systems Technology*, 29(3), 1380-1387, 2021. <https://eprints.whiterose.ac.uk/id/eprint/163604/>
- R. Y. Hindiyeh, *Dynamics and Control of Drifting in Automobiles*, Ph.D. dissertation, Stanford University, 2013. <https://ddl.stanford.edu/publications/thesis/dynamics-and-control-drifting-automobiles>
- R. Rajamani, *Vehicle Dynamics and Control*, 2nd ed., Springer, 2012 (유도를 더 볼 책)

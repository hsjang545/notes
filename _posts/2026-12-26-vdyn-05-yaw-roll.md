---
title: "Yaw-roll 모델의 운동방정식과 rollover 지표"
title_only: true
description: "Roll DoF를 더한 3DoF 모델에서 roll gradient와 축별 load transfer, LTR, 정적 전복 한계를 유도하고, NHTSA의 tilt table 시험값과 SSF를 비교한다."
date: 2026-12-26 19:28:00 +0900
categories: [차량 동역학, Roll과 승차감]
tags: [yaw-roll-model, roll-axis, load-transfer, ltr, ssf, rollover]
series: vdyn
series_order: 5
math: true
---

> **이 글의 내용**
>
> - **목적**: Yaw-roll 모델의 식과 전복 지표(SSF, roll을 넣은 정적 한계, tilt table 시험값)의 차이를 설명한다.
> - **대상**: 전복 위험을 평가하거나 roll angle과 바퀴 하중을 계산하는 사람
> - **다루는 내용**
>   1. **권장 지표와 이유**: 상황별로 쓸 전복 지표와 지표의 차이
>   2. **Yaw-roll 모델**: Roll을 더한 3DoF 식과 축별 load transfer
>   3. **전복 지표의 유도**: LTR, SSF, roll을 넣은 정적 한계의 식
>   4. **Tilt table 시험**: NHTSA 12개 차종의 시험값과 SSF
>   5. **구현과 검산**: 공개 파라미터로 지표를 계산하는 코드
>   6. **유효 범위**: 정적 지표와 모델에 빠진 것
> - **기준 자료**: NHTSA의 rollover 공고와 tilt table 시험값, CommonRoad vehicle models 3.0.2의 차량 파라미터
{: .prompt-summary }

SSF(Static Stability Factor)는 윤거와 CG 높이만으로 전복 한계를 계산하는 지표다. 차체가 기울면서 생기는 효과가 들어 있지 않아 실제 한계보다 높게 나온다.

## 1. 권장 지표와 이유

**SSF는 차종 사이의 큰 경향을 비교할 때만 쓰고, 실제 전복 한계로 쓰지 않는다. 차량 제원으로 평지 한계를 계산할 때는 roll을 넣은 정적 한계를, 비슷한 차의 우열을 가릴 때는 tilt table 시험값(Tilt Table Ratio, TTR)을 쓴다.** SSF에는 차체의 roll과 타이어 변형이 들어 있지 않다. NHTSA의 12개 차종 시험에서 TTR은 SSF보다 8~18 % 낮았다(4.1절).

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| :---: | :---: | --- |
| 차종 사이의 큰 경향을 비교 | SSF | 윤거와 CG 높이만으로 구한다. 12개 차종에서 TTR과의 결정계수가 0.90이다 |
| 비슷한 차의 우열을 판정 | TTR | SSF의 순서가 시험에서 바뀌는 차종이 있다 |
| 차량 제원으로 평지 한계를 계산 | Roll을 넣은 정적 한계 | 차체가 기울어 한계가 낮아지는 몫이 들어 있다 |
| 바퀴가 뜨기까지의 여유를 계산 | LTR | 한쪽 두 바퀴의 하중이 모두 사라지면 크기가 1이다 |
| 급조향이나 연석 걸림을 평가 | 주행 시험이나 과도 응답을 푸는 모델 | 정적 지표에는 이런 상황이 없다 |

_표 1. 상황별 지표. LTR은 load transfer ratio다._

LTR은 전복 한계가 아니라 주행 중 좌우 하중이 얼마나 치우쳤는지를 나타내는 값이다. LTR의 크기가 1이 되는 횡가속도가 정적 한계다.

### 1.2 SSF로 충분한 경우

윤거와 CG 높이만 알고 승용차와 SUV처럼 차이가 큰 차종을 비교할 때는 SSF로 충분하다. 비슷한 차 둘의 순서는 SSF로 가리지 않는다. 4.1절의 시험에서 Caravan은 SSF가 C1500보다 크지만 TTR은 더 작았다.

### 1.3 항목별 차이

| 항목 | SSF | Roll을 넣은 정적 한계 | Tilt Table Ratio(TTR) |
| :---: | :---: | :---: | :---: |
| 뜻 | 강체 차량이 전복되기 시작하는 횡가속도 / g | Roll을 고려해 안쪽 바퀴가 뜨는 횡가속도 / g | 기울인 판에서 위쪽 바퀴가 뜨는 각의 tangent |
| 구하는 방법 | 계산 | 계산 | 실차 시험 |
| 필요한 값 | 윤거, CG 높이 | 윤거, 질량, roll axis와 CG 높이, roll stiffness | 시험할 차량과 tilt table |
| 차체의 roll | 없음 | 있음 | 있음 |
| 타이어 변형 | 없음 | 없음 | 있음 |
| 연석 걸림, 급조향의 overshoot | 없음 | 없음 | 없음 |
| SSF와의 차이 | 기준 | 11 % 낮음(BMW 320i 계산) | 8~18 % 낮음(12개 차종 시험) |

_표 2. 정적 전복 지표의 차이. 계산은 5장, 시험은 4장에 있다._

## 2. Yaw-roll 모델

### 2.1 구조와 가정

차량을 현가 위의 sprung mass $$m_s$$와 바퀴 쪽의 unsprung mass로 나눈다. Unsprung mass는 평면 운동만 하고, sprung mass는 앞뒤 roll center를 이은 roll axis를 중심으로 기운다.

![Yaw-roll 모델의 구조와 작용하는 힘](/assets/img/vdyn-05-yaw-roll/structure.svg){: width="820" }
_그림 1. Sprung mass의 CG는 roll axis 위로 $$h_s$$만큼 떨어져 있다. 좌선회에서 차체는 우측으로 기울고 이때의 roll angle이 양이다. Unsprung mass의 관성력은 그림에서 생략했다._

좌표는 ISO 8855를 따라 x가 전방, y가 좌측, z가 위쪽이고 yaw rate $$r$$과 조향각 $$\delta$$는 반시계 방향이 양이다. Roll angle $$\phi$$는 x축 오른손 방향이 양이므로 좌선회에서 횡가속도와 roll angle이 모두 양이다.

- 전진 속도 $$V$$는 일정하고, 조향각과 slip angle, roll angle은 작다.
- 타이어는 선형이며 마찰 한계가 없다.
- Roll axis는 움직이지 않고 수평으로 본다. CG 위치에서의 높이를 $$h_{ra}$$로 두고, 앞뒤 roll center 높이의 차이는 load transfer 분배에만 쓴다.
- Sprung mass와 unsprung mass의 CG는 앞뒤로 같은 위치에 있고, sprung mass의 관성곱 $$I_{xz}$$는 0이다.
- 타이어의 수직 변형, roll steer, camber 변화는 무시한다.

축의 roll stiffness는 바퀴 위치의 스프링 강성 $$k_s$$와 안티롤바의 몫을 합한 값이다. 차체가 $$\phi$$만큼 기울면 한쪽 스프링이 $$t\phi/2$$만큼 변형되므로 $$K_{\phi i}=\tfrac12k_{s,i}t_i^2+K_{arb,i}$$이고, 감쇠도 같은 꼴이다. 타이어의 수직 강성까지 직렬로 포함한 값을 쓰는 자료도 있으므로 정의를 확인하고 옮긴다.

### 2.2 운동방정식

Roll axis 위의 기준점이 갖는 횡속도를 $$v_y$$, roll rate를 $$p=\dot\phi$$라 하자. 차체가 기울면 sprung mass의 CG는 y 방향으로 $$-h_s\phi$$만큼 옮겨 가므로 두 질량의 횡가속도가 다르다.

$$
a_{yu}=\dot v_y+Vr,\qquad a_{ys}=\dot v_y+Vr-h_s\dot p
$$

횡방향, yaw, roll의 운동방정식은 차례로 다음과 같다. $$K_\phi, C_\phi$$는 앞뒤 축의 합, $$I_{xs}$$는 sprung mass의 CG에 대한 roll 관성이다.

$$
\begin{aligned}
&m(\dot v_y+Vr)-m_sh_s\dot p = F_{yf}+F_{yr}\\
&I_z\dot r = l_fF_{yf}-l_rF_{yr}\\
&(I_{xs}+m_sh_s^2)\dot p-m_sh_s(\dot v_y+Vr)\\
&\qquad = (m_sgh_s-K_\phi)\,\phi-C_\phi p
\end{aligned}
$$

셋째 식의 $$m_sgh_s\phi$$는 기운 차체의 무게가 기울기를 더 키우는 항으로, 스프링 강성을 $$m_sgh_s$$만큼 깎는 것과 같다. 타이어 힘은 $$F_y=C_\alpha\alpha$$이고, unsprung mass가 기울지 않으므로 slip angle에 $$p$$는 들어가지 않는다. Slip angle의 식은 [2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})에서 다룬다.

상태를 $$[v_y,\ r,\ p,\ \phi]^T$$로 놓으면 질량 행렬에 $$-m_sh_s$$가 대칭으로 나타나 횡운동과 roll을 묶는다. $$h_s=0$$이면 2DoF 모델과 독립된 roll 진동계로 나뉜다. 구현한 질량 행렬이 대칭이 아니면 부호가 틀린 것이다.

### 2.3 Roll gradient

정상 선회에서는 $$\dot p=p=0$$이므로 셋째 식에서 roll angle과 횡가속도의 비가 바로 나온다.

$$
\frac{\phi}{a_y}=\frac{m_sh_s}{K_\phi-m_sgh_s}
$$

횡방향과 yaw의 정상상태 식에는 $$\phi$$가 없다. 따라서 이 모델의 정상상태 yaw rate는 2DoF 모델과 같고, roll은 과도 구간에만 영향을 준다. 정상 선회의 roll angle만 필요하면 2DoF 모델의 횡가속도에 roll gradient를 곱하면 된다. 실제 차에서는 roll steer와 하중에 따른 cornering stiffness 변화 때문에 정상상태도 달라진다.

### 2.4 축별 load transfer

축 $$i$$의 바깥쪽 바퀴 하중이 $$\Delta F_{z,i}$$만큼 늘고 안쪽이 그만큼 줄면, 두 바퀴가 만드는 모멘트는 $$\Delta F_{z,i}t_i$$다. 이 모멘트는 세 경로로 전달된다.

$$
\begin{aligned}
\Delta F_{z,i}\,t_i&=m_{si}h_{ri}a_{ys}+2m_{ui}h_ua_{yu}\\
&\quad+K_{\phi i}\phi+C_{\phi i}p
\end{aligned}
$$

$$t_i$$는 축 $$i$$의 윤거, $$m_{si}$$는 그 축이 받치는 sprung mass, $$h_{ri}$$는 roll center 높이, $$m_{ui}$$와 $$h_u$$는 바퀴 하나의 unsprung mass와 그 CG 높이다. 첫 항은 roll center를 지나는 힘으로, 링크를 통해 바로 전달된다. 둘째 항은 unsprung mass의 관성력이다. 스프링과 댐퍼의 몫인 $$K_{\phi i}\phi+C_{\phi i}p$$는 차체가 기울어야 생긴다. 앞뒤 축의 횡가속도는 yaw 각가속도 $$\dot r$$만큼 다르지만 이 차이는 무시한다.

정상상태에서 두 축을 더하면 앞뒤 분배와 관계없는 식이 남는다.

$$
\sum_i\Delta F_{z,i}\,t_i=m h a_y+m_sgh_s\phi
$$

첫 항은 차를 강체로 본 모멘트, 둘째 항은 차체가 기울어 CG가 바깥으로 옮겨 간 몫이다. Roll stiffness의 합 $$K_\phi$$를 그대로 두고 앞뒤 배분만 바꾸면 어느 축이 더 받는지가 달라질 뿐 이 합은 변하지 않는다. 분배는 비선형 타이어에서 understeer 특성을 바꾸지만 이 모델은 타이어가 선형이라 그 효과가 나타나지 않는다. 네 바퀴를 따로 두는 모델은 [휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})에서 다룬다.

## 3. 전복 지표의 유도

### 3.1 LTR

Load transfer ratio(LTR)는 좌우 하중의 차이를 전체 하중으로 나눈 값이다. 아래 부호에서는 좌선회가 양이고, 한쪽 두 바퀴의 하중이 모두 사라지면 크기가 1이다.

$$
\mathrm{LTR}=\frac{F_{z,R}-F_{z,L}}{F_{z,R}+F_{z,L}}
$$

$$F_{z,R}$$와 $$F_{z,L}$$은 각각 우측 두 바퀴와 좌측 두 바퀴의 하중 합이다.

### 3.2 SSF

차체와 현가가 전혀 기울지 않는다고 보고 2.4절의 모멘트 합에 $$\phi=0$$, LTR = 1을 넣으면 횡가속도 한계가 Static Stability Factor(SSF)가 된다. $$t$$는 앞뒤 평균 윤거다.

$$
\left.\frac{a_y}{g}\right|_{\text{강체}}=\frac{t}{2h}=\mathrm{SSF}
$$

NHTSA도 SSF를 윤거의 절반을 CG 높이로 나눈 값으로 정의하고, 현가 움직임과 타이어 변형이 없는 강체 차량이 전복되기 시작하는 횡가속도라고 설명한다.

### 3.3 Roll을 넣은 정적 한계

Roll을 넣으면 CG가 바깥으로 옮겨 가 한계가 낮아진다. 안쪽 앞뒤 바퀴가 함께 뜬다고 보면 다음과 같다. $$m_u$$는 네 바퀴의 unsprung mass 합이다.

$$
\begin{aligned}
\frac{a_{y,\lim}}{g}&=\frac{m\,t}{2D}\\
D&=m_sh_{ra}+m_uh_u+\frac{m_sh_sK_\phi}{K_\phi-m_sgh_s}
\end{aligned}
$$

$$K_\phi\to\infty$$이면 $$D$$가 $$mh$$가 되어 SSF로 돌아간다. Roll stiffness가 낮고 $$h_s$$가 큰 차일수록 SSF와의 차이가 커진다.

## 4. Tilt table 시험

### 4.1 12개 차종의 결과

Tilt table 시험은 차를 판 위에 세우고 옆으로 기울여 위쪽 바퀴가 판에서 뜨는 각을 측정한다. 그 각의 tangent가 Tilt Table Ratio(TTR)다. Heydinger 등(1999)은 NHTSA의 전복 시험에 쓴 12개 차종의 TTR과 SSF를 함께 발표했다.

| 차량 | TTR | SSF | TTR/SSF |
| :---: | :---: | :---: | :---: |
| 1998 Metro | 1.13 | 1.29 | 0.88 |
| 1998 Neon | 1.27 | 1.44 | 0.88 |
| 1998 Lumina | 1.12 | 1.34 | 0.84 |
| 1998 S10 | 1.05 | 1.14 | 0.92 |
| 1997 Ranger | 0.92 | 1.07 | 0.86 |
| 1998 C1500 | 1.07 | 1.22 | 0.88 |
| 1998 Tracker | 1.01 | 1.13 | 0.89 |
| 1998 Explorer | 0.90 | 1.06 | 0.85 |
| 1998 Tahoe | 0.97 | 1.12 | 0.87 |
| 1998 Caravan | 1.02 | 1.24 | 0.82 |
| 1998 Astro | 0.97 | 1.12 | 0.87 |
| 1998 Club Wagon | 0.99 | 1.11 | 0.89 |

_표 3. 12개 차종의 TTR과 SSF(Heydinger et al., SAE 1999-01-1336, Table 4). 마지막 열은 두 값을 나눈 것이다._

![12개 차종의 SSF와 tilt table ratio](/assets/img/vdyn-05-yaw-roll/ttr-ssf.svg){: width="720" }
_그림 2. 표 3의 값을 SSF 순서로 그린 것이다._

모든 차에서 TTR이 SSF보다 8~18 % 낮고, 평균은 13 %다. NHTSA도 2000년 공고에서 현가의 움직임 때문에 TTR이 SSF보다 약 10~15 % 낮아진다고 설명한다. 표 3의 두 값을 직선으로 맞춘 결정계수는 0.90이라 차종 사이의 큰 경향은 SSF로도 드러난다. 개별 순서는 바뀐다. SSF는 Caravan 1.24, C1500 1.22인데 TTR은 1.02와 1.07이다.

### 4.2 판 위와 평지의 차이

TTR도 평지 선회의 한계와 같지 않다. 각이 $$\theta$$인 판 위에서는 바퀴를 누르는 힘이 $$mg\cos\theta$$로 줄고, 차체를 더 기울이는 중력 항도 같은 비율로 작아진다. 같은 모델로 판 위의 평형을 풀면 다음 식이 된다.

$$
\begin{aligned}
\tan\theta&=\frac{m\,t}{2D_\theta}\\
D_\theta&=m_sh_{ra}+m_uh_u\\
&\quad+\frac{m_sh_sK_\phi}{K_\phi-m_sgh_s\cos\theta}
\end{aligned}
$$

$$\cos\theta<1$$이므로 이 모델에서 TTR은 평지 한계보다 크다. 5장의 차량에서는 TTR이 1.110, 평지 한계가 1.068이다.

## 5. 구현과 검산

### 5.1 계산 코드

CommonRoad vehicle models 패키지(3.0.2)의 2번 차량 파라미터를 식에 넣는다. 파일에는 BMW 320i의 값이라고 적혀 있다. Roll center 높이가 앞뒤 모두 0으로 되어 있어 $$h_{ra}=0$$이고, unsprung mass의 CG 높이는 $$h_u=(mh-m_sh_s)/m_u$$로 구했다. 이 패키지에서는 안티롤바 계수가 음수일 때 roll stiffness를 더하므로 부호를 바꿔 넣었다.

**Python**

```python
from __future__ import annotations

import math

G = 9.81
M, M_S, M_U = 1093.2952, 965.7108, 63.7922  # 총질량, sprung, 축 하나의 unsprung [kg]
H, H_S = 0.574869, 0.613730  # 총 CG, sprung CG 높이 [m]. roll axis는 지면
K_SF, K_SR = 24453.138, 19635.505  # 바퀴당 스프링 강성 [N/m]
ARB_F, ARB_R = 6914.882, 2643.601  # 안티롤바 [N m/rad]
T_F, T_R = 1.38684, 1.36398  # 윤거 [m]

k_f = 0.5 * K_SF * T_F**2 + ARB_F
k_r = 0.5 * K_SR * T_R**2 + ARB_R
k = k_f + k_r
h_u = (M * H - M_S * H_S) / (2.0 * M_U)
sag = M_S * G * H_S
gradient = M_S * H_S / (k - sag)  # rad/(m/s^2)

# 횡가속도 1 m/s^2의 정상상태
front = (M_U * h_u + k_f * gradient) / T_F
rear = (M_U * h_u + k_r * gradient) / T_R
ltr_per_g = 2.0 * (front + rear) * G / (M * G)

track = 0.5 * (T_F + T_R)
ssf = track / (2.0 * H)


def limit(cosine: float) -> float:
    """안쪽 바퀴가 뜨는 횡가속도 / g. 평지는 cosine = 1."""
    return M * track / 2.0 / (2.0 * M_U * h_u + M_S * H_S * k / (k - sag * cosine))


ttr = ssf
for _ in range(30):
    ttr = limit(1.0 / math.sqrt(1.0 + ttr * ttr))

print(f"roll stiffness {k_f:.0f} + {k_r:.0f} N m/rad")
print(f"roll gradient {math.degrees(gradient) * G:.2f} deg/g")
print(f"load transfer front {front:.1f} N, rear {rear:.1f} N per m/s^2")
print(f"moment {front * T_F + rear * T_R:.2f} = {M * H + sag * gradient:.2f} N m")
print(f"LTR {ltr_per_g:.3f} per g")
print(f"SSF {ssf:.3f}, flat limit {limit(1.0):.3f}, TTR {ttr:.3f}")
```

**C++17**

```cpp
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace yaw_roll {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t gravity{9.81};
constexpr float64_t rad_to_deg{180.0 / 3.14159265358979323846};
constexpr float64_t m{1093.2952};  // 총질량 [kg]
constexpr float64_t m_s{965.7108};
constexpr float64_t m_u{63.7922};  // 축 하나의 unsprung mass
constexpr float64_t h{0.574869};   // CG 높이 [m]. roll axis는 지면
constexpr float64_t h_s{0.613730};
constexpr float64_t t_f{1.38684};
constexpr float64_t t_r{1.36398};
constexpr float64_t k_f{(0.5 * 24453.138 * t_f * t_f) + 6914.882};  // 스프링 + 안티롤바 [N m/rad]
constexpr float64_t k_r{(0.5 * 19635.505 * t_r * t_r) + 2643.601};
constexpr float64_t k{k_f + k_r};
constexpr float64_t h_u{((m * h) - (m_s * h_s)) / (2.0 * m_u)};
constexpr float64_t sag{m_s * gravity * h_s};
constexpr float64_t gradient{(m_s * h_s) / (k - sag)};  // rad/(m/s^2)
constexpr float64_t track{0.5 * (t_f + t_r)};
constexpr float64_t ssf{track / (2.0 * h)};

// 안쪽 바퀴가 뜨는 횡가속도 / g. 평지는 cosine = 1.
[[nodiscard]] constexpr float64_t limit(const float64_t cosine) noexcept {
  return ((m * track) / 2.0) / ((2.0 * m_u * h_u) + ((m_s * h_s * k) / (k - (sag * cosine))));
}

[[nodiscard]] inline float64_t tilt_table_ratio() noexcept {
  float64_t ttr{ssf};
  for (std::int32_t i{0}; i < 30; ++i) {
    ttr = limit(1.0 / std::sqrt(1.0 + (ttr * ttr)));
  }
  return ttr;
}

inline void run() {
  // 횡가속도 1 m/s^2의 정상상태
  constexpr float64_t front{((m_u * h_u) + (k_f * gradient)) / t_f};
  constexpr float64_t rear{((m_u * h_u) + (k_r * gradient)) / t_r};
  constexpr float64_t ltr_per_g{(2.0 * (front + rear) * gravity) / (m * gravity)};

  std::cout << std::fixed << std::setprecision(0) << "roll stiffness " << k_f << " + " << k_r
            << " N m/rad\n";
  std::cout << std::setprecision(2) << "roll gradient " << (gradient * rad_to_deg * gravity)
            << " deg/g\n";
  std::cout << std::setprecision(1) << "load transfer front " << front << " N, rear " << rear
            << " N per m/s^2\n";
  std::cout << std::setprecision(2) << "moment " << ((front * t_f) + (rear * t_r)) << " = "
            << ((m * h) + (sag * gradient)) << " N m\n";
  std::cout << std::setprecision(3) << "LTR " << ltr_per_g << " per g\n";
  std::cout << "SSF " << ssf << ", flat limit " << limit(1.0) << ", TTR " << tilt_table_ratio()
            << '\n';
}

}  // namespace yaw_roll

int main() {
  try {
    yaw_roll::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

### 5.2 결과와 검산

Python과 C++의 출력은 같다.

```text
roll stiffness 30431 + 20909 N m/rad
roll gradient 7.32 deg/g
load transfer front 298.6 N, rear 212.7 N per m/s^2
moment 704.20 = 704.20 N m
LTR 0.935 per g
SSF 1.196, flat limit 1.068, TTR 1.110
```

공개 파라미터를 식에 넣은 계산이다. 축별 모멘트의 합이 $$mh+m_sgh_s\phi$$와 같으므로 분배 식에 빠진 항은 없다. 이 차의 평지 한계는 SSF보다 11 % 낮고, 계산한 TTR은 SSF보다 7 % 낮다.

## 6. 유효 범위

정적 한계가 노면 마찰계수보다 크면 평탄한 노면에서 천천히 횡가속도를 올릴 때 차는 넘어지기 전에 미끄러진다. 이런 차도 전복할 수 있다. 연석이나 노면 밖의 흙에 바퀴가 걸리면 마찰보다 큰 횡력이 생기고, 좌우로 급하게 꺾으면 roll의 overshoot가 더해진다. 정적 지표에는 이런 상황이 없으며, NHTSA의 전복 등급도 2004년형부터 SSF에 fishhook 주행 시험 결과를 함께 쓴다.

LTR 계산은 바퀴가 뜨기 직전까지만 맞는다. 한 축의 안쪽 바퀴가 먼저 뜨면 그 축은 roll moment를 더 받지 못해 나머지가 다른 축으로 넘어간다. 바퀴가 뜬 뒤의 움직임을 푸는 모델은 [14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})에서 다룬다.

시험에서 측정한 roll gradient로 $$K_\phi$$를 역산하면 타이어의 수직 변형까지 포함된 값이 나온다. 여기에 타이어 강성을 다시 직렬로 넣으면 같은 변형을 두 번 세게 된다.

| 필요한 계산 | 빠진 항 | 사용할 모델 |
| :---: | :---: | :---: |
| 한계 근처의 앞뒤 분배 효과 | 하중에 따라 변하는 비선형 타이어 | 네 바퀴 평면 모델 ([휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})) |
| 급조향에서의 roll과 바퀴 하중 | 비선형 타이어와 roll의 연성 | Roll을 포함한 8DoF 모델 ([Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %})) |
| 노면 요철, 바퀴가 뜬 뒤 | Unsprung mass의 상하 운동 | 14DoF 모델 ([14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})) |

_표 4. 이 모델에 빠진 항과 사용할 모델._

## 정리

- 정상상태 roll gradient는 $$m_sh_s/(K_\phi-m_sgh_s)$$이고, 선형 타이어에서는 roll이 정상상태 yaw rate를 바꾸지 않는다.
- 두 축의 load transfer 모멘트 합은 $$mha_y+m_sgh_s\phi$$다. Roll stiffness 배분은 이 합을 앞뒤로 나누기만 한다.
- NHTSA의 12개 차종에서 tilt table로 측정한 값은 SSF보다 8~18 % 낮았다.
- Roll을 넣은 정적 한계도 연석 걸림이나 급조향의 과도 응답은 포함하지 않는다.

## 참고 자료

- G. J. Heydinger et al., "Measured Vehicle Inertial Parameters - NHTSA's Data Through November 1998," SAE 1999-01-1336. <https://saemobilus.sae.org/papers/measured-vehicle-inertial-parameters-nhtsas-data-november-1998-1999-01-1336>
- NHTSA, "Rollover Prevention," *Federal Register* 65, 34998, 2000-06-01 (SSF와 TTR의 정의). <https://www.govinfo.gov/content/pkg/FR-2000-06-01/html/00-13443.htm>
- NHTSA, "New Car Assessment Program; Rollover Resistance," *Federal Register* 68, 59250, 2003-10-14 (주행 시험의 결합). <https://www.govinfo.gov/content/pkg/FR-2003-10-14/html/03-25360.htm>
- CommonRoad vehicle models 3.0.2, `parameters_vehicle2.yaml`. <https://pypi.org/project/commonroad-vehicle-models/>
- R. Rajamani, *Vehicle Dynamics and Control*, 2nd ed., Springer, 2012 (유도를 더 볼 책)

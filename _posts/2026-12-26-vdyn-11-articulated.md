---
title: "Tractor-trailer 모델의 운동방정식과 lateral 안정성"
title_only: true
description: "굴절각을 상태로 넣은 견인차-트레일러 선형 모델을 유도해 snaking과 jackknife를 구분하고, 후진 기구학 계산과 실차에서 측정한 굴절각·rearward amplification을 정리한다."
date: 2026-12-26 19:33:00 +0900
categories: [차량 동역학, Vehicle 모델]
group: 트레일러 모델
tags: [vehicle-dynamics, trailer, articulated-vehicle, snaking, jackknife, rearward-amplification, hitch-angle]
series: vdyn
series_order: 11
math: true
---

> **이 글의 내용**
>
> - **목적**: 견인차와 트레일러에서 snaking, jackknife, 후진 중 접힘이 생기는 조건과 후진 조향의 한계를 설명한다.
> - **대상**: 트레일러 안정화나 후진 보조 제어기를 만드는 사람
> - **다루는 내용**
>   1. **불안정의 종류**: 굴절각의 정의와 세 가지 불안정의 비교
>   2. **선형 모델**: 굴절각을 상태로 넣은 식의 유도
>   3. **전진 주행의 안정성**: jackknife와 snaking이 시작되는 조건
>   4. **실차 시험 결과**: 제어 방식별 굴절각과 rearward amplification
>   5. **후진 기구학**: 평형 조향각과 후진 거리에 따른 굴절각
>   6. **유효 범위와 한계**: 선형 모델로 다룰 수 없는 조건
> - **기준 자료**: ISO 9815, Zanchetta 등의 실차 시험(2019), 대형 트럭 조합의 rearward amplification 측정(Fancher와 Winkler 1992, Sweatman 2002)
{: .prompt-summary }

트레일러를 끄는 차량은 조향을 멈춘 뒤에도 트레일러가 좌우로 흔들리거나 견인차와 트레일러가 꺾여 접힐 수 있다. 차체를 하나로 본 모델에는 굴절각이 없어 이 현상과 후진 조향의 한계를 계산할 수 없다.

## 1. 불안정의 종류

### 1.1 굴절각

견인차와 트레일러는 수직축 힌지 하나로 연결된다. 승용차의 볼 커플링과 대형 트랙터의 커플러(fifth wheel)는 구조가 다르지만, 수평면에서는 둘 다 힘은 전달하고 yaw moment는 전달하지 않는 연결로 볼 수 있다. 견인차의 yaw angle을 $$\psi_1$$, 트레일러의 yaw angle을 $$\psi_2$$라고 하면 굴절각(hitch angle)은

$$
\gamma=\psi_1-\psi_2
$$

이다. 좌선회의 정상상태에서는 견인차가 먼저 돌아가 있으므로 대개 양이다.

### 1.2 Snaking, jackknife, 후진의 비교

전진 주행의 불안정은 두 가지다. Snaking은 트레일러가 좌우로 왕복하며 진폭이 커지는 현상이고, jackknife는 굴절각이 한쪽으로만 커져 견인차와 트레일러가 접히는 현상이다. Snaking은 진동하는 특성근, jackknife는 실근의 불안정에 대응하므로 선형 모델에서 구분된다. 후진할 때는 속도와 관계없이 굴절각이 벌어진다.

| 항목 | Snaking | Jackknife | 후진 중 접힘 |
| :---: | :---: | --- | :---: |
| 모양 | 좌우로 왕복하며 진폭이 커짐 | 굴절각이 한쪽으로만 커짐 | 굴절각이 한쪽으로만 커짐 |
| 나타나는 식 | 선형 모델의 진동근 | 선형 모델의 실근 | 저속 기구학 |
| 시작 조건 | 감쇠비가 속도와 함께 줄어 0이 됨 | $$K_1<0$$이고 속도가 $$\sqrt{-L_1/K_1}$$을 넘음 | 속도와 관계없음 |
| 악화시키는 조건 | 높은 속도, 뒤에 실은 짐, 큰 yaw 관성 | 견인차 뒷바퀴의 잠김이나 큰 미끄러짐 | 짧은 $$L_2$$, 큰 굴절각 |
| 트레일러 yaw 관성의 영향 | 있음 | 임계 속도에는 없음 | 없음 |
| 자세한 설명 | 3.2절 | 3.1절 | 5장 |

_표 1. 세 가지 불안정의 차이. $$L_1$$은 견인차의 축거, $$K_1$$은 견인차의 understeer gradient, $$L_2$$는 힌지에서 트레일러 축까지의 거리다._

## 2. 선형 모델

### 2.1 모델과 가정

![견인차와 트레일러의 기하와 횡력](/assets/img/vdyn-11-articulated/structure.svg){: width="820" }
_그림 1. 굴절각이 양인 상태. $$l_h$$는 견인차 무게중심에서 뒤쪽 힌지까지의 거리이고, 힌지가 뒤축보다 뒤에 있으면 $$l_h>l_r$$이다. 타이어는 축마다 하나로 묶어 그렸다._

좌표는 ISO 8855를 따른다. x는 전방, y는 좌측이고 조향각 $$\delta$$, yaw rate $$r_1,r_2$$, 굴절각은 반시계 방향이 양이다.

- 속도 $$V$$는 일정하고 구동·제동력은 없다.
- 조향각, slip angle, 굴절각이 작다.
- 축마다 좌우 바퀴를 하나로 묶고 횡력은 slip angle에 비례한다. Load transfer와 roll은 무시한다.
- 트레일러의 축이 여러 개면 대표 위치의 축 하나로 묶는다.
- 힌지에는 마찰, 유격, 감쇠가 없다.

상태는 견인차 횡속도 $$v_{y1}$$, 두 yaw rate $$r_1$$, $$r_2$$, 굴절각 $$\gamma$$의 넷이다.

### 2.2 운동방정식의 유도

트레일러 무게중심의 횡속도는 힌지에서 두 차체의 속도가 같다는 조건에서 나온다. 힌지의 횡속도를 견인차 좌표로 쓰면 $$v_{y1}-l_hr_1$$이다. 이것을 $$\gamma$$만큼 돌아간 트레일러 좌표로 옮기면 전진 속도의 횡방향 성분 $$V\gamma$$가 더해지고, 힌지에서 $$a_2$$만큼 뒤에 있는 무게중심에서는 $$a_2r_2$$가 빠진다.

$$
v_{y2}=v_{y1}-l_hr_1+V\gamma-a_2r_2
$$

두 무게중심의 횡가속도는 $$a_{y1}=\dot v_{y1}+Vr_1$$, $$a_{y2}=\dot v_{y2}+Vr_2$$다. $$\dot\gamma=r_1-r_2$$를 넣으면 둘째 식은

$$
a_{y2}=\dot v_{y1}-l_h\dot r_1-a_2\dot r_2+Vr_1
$$

이 된다. $$V(r_1-r_2)$$와 $$Vr_2$$가 합쳐져 $$Vr_1$$만 남는다.

힌지가 견인차에 주는 횡력을 $$F_h$$라고 하면 두 차체의 식은 다음과 같다.

$$
\begin{aligned}
m_1a_{y1}&=F_{yf}+F_{yr}+F_h\\
I_1\dot r_1&=l_fF_{yf}-l_rF_{yr}-l_hF_h\\
m_2a_{y2}&=F_{yt}-F_h\\
I_2\dot r_2&=-a_2F_h-b_2F_{yt}
\end{aligned}
$$

트레일러의 횡방향 식에서 $$F_h=F_{yt}-m_2a_{y2}$$를 구해 나머지에 넣으면 힌지력이 사라진다. $$L_2=a_2+b_2$$로 쓰면

$$
\mathbf{M}\begin{bmatrix}\dot v_{y1}\\ \dot r_1\\ \dot r_2\end{bmatrix}=\mathbf{f}
$$

$$
\mathbf{f}=\begin{bmatrix}F_{yf}+F_{yr}+F_{yt}-(m_1+m_2)Vr_1\\ l_fF_{yf}-l_rF_{yr}-l_hF_{yt}+m_2l_hVr_1\\ -L_2F_{yt}+m_2a_2Vr_1\end{bmatrix}
$$

$$
\mathbf{M}=\begin{bmatrix}m_1+m_2&-m_2l_h&-m_2a_2\\ -m_2l_h&I_1+m_2l_h^2&m_2l_ha_2\\ -m_2a_2&m_2l_ha_2&I_2+m_2a_2^2\end{bmatrix}
$$

이고, 여기에 $$\dot\gamma=r_1-r_2$$를 더하면 네 식이 된다. 축의 횡력은 $$F_y=C\alpha$$이며 slip angle은 다음과 같다. Cornering stiffness $$C_f$$, $$C_r$$, $$C_t$$는 축당 값이다.

$$
\begin{aligned}
\alpha_f&=\delta-\frac{v_{y1}+l_fr_1}{V}\\[1ex]
\alpha_r&=-\frac{v_{y1}-l_rr_1}{V}\\[1ex]
\alpha_t&=-\gamma-\frac{v_{y1}-l_hr_1-L_2r_2}{V}
\end{aligned}
$$

$$\alpha_t$$에는 $$\gamma$$가 음의 부호로 그대로 들어 있다. 트레일러가 견인차와 나란하지 않으면 yaw rate가 없어도 트레일러 타이어에 slip angle이 생기고, 그 횡력이 트레일러를 다시 견인차 뒤로 정렬시킨다. 트레일러의 질량과 yaw 관성을 0으로 두면 셋째 식에서 $$F_{yt}=0$$이 되고, 나머지 두 식은 [2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})의 2DoF bicycle 모델과 같다.

## 3. 전진 주행의 안정성

### 3.1 정상 선회와 jackknife

정상상태에서는 $$r_1=r_2=r$$이다. 트레일러의 yaw moment 균형 $$a_2F_h=-b_2F_{yt}$$를 횡방향 식에 넣으면 $$F_h=-m_2a_yb_2/L_2$$이고, 이 힘을 포함해 견인차의 축 횡력을 구하면 축마다 정하중에 비례하는 값 $$F_{y,i}=N_ia_y/g$$가 된다. $$N_f$$, $$N_r$$, $$N_t$$는 트레일러가 힌지를 누르는 무게까지 넣은 정적 축 하중이다. 따라서 yaw rate 이득은 bicycle 모델과 같은 꼴이다.

$$
\begin{aligned}
\frac{r}{\delta}&=\frac{V}{L_1+K_1V^2}\\[1ex]
K_1&=\frac{1}{g}\left(\frac{N_f}{C_f}-\frac{N_r}{C_r}\right)
\end{aligned}
$$

$$L_1=l_f+l_r$$은 견인차의 축거다. 승용차가 트레일러를 끌면 힌지가 뒤축보다 뒤에서 눌리므로 앞축 하중은 줄고 뒤축 하중은 늘어난다. $$K_1$$이 작아져 견인차 자체가 oversteer 쪽으로 옮겨 간다. $$K_1$$이 음수가 되면 분모가 0이 되는 속도

$$
V_{cr}=\sqrt{-\frac{L_1}{K_1}}
$$

에서 실근이 0을 넘고, 그 위에서는 굴절각이 한쪽으로 발산한다. 이것이 선형 모델의 jackknife다. 이 속도에는 트레일러의 yaw 관성이 들어 있지 않다. 트레일러는 견인차 뒤축에 얹는 하중을 통해 영향을 준다.

Jackknife는 제동 중이나 미끄러운 노면에서 일어나기 쉽다. 견인차 뒷바퀴가 잠기거나 크게 미끄러지면 마찰을 종방향으로 다 써서 횡력을 거의 내지 못한다. 선형 모델에서는 $$C_r$$이 크게 줄어든 상태다. 트레일러 바퀴가 잠기면 $$C_t$$가 줄어 트레일러가 바깥으로 흘러 나가는 trailer swing이 된다.

정상상태 굴절각은 slip angle 식에서 나온다. $$R_c=V/r$$은 선회 반경이다.

$$
\gamma=\frac{L_2+l_h-l_r}{R_c}+\frac{1}{g}\left(\frac{N_r}{C_r}-\frac{N_t}{C_t}\right)a_y
$$

첫 항은 저속에서 기하로 정해지는 굴절각이고, 둘째 항은 견인차 뒤축과 트레일러 축의 slip angle 차이다.

### 3.2 Snaking

Snaking은 진동근의 감쇠비가 속도와 함께 줄어 0이 되는 현상이다. 간단한 임계 속도 식은 없으므로 2.2절의 상태 행렬을 속도별로 만들어 특성근을 구한다. 임계 속도 아래라도 감쇠비가 작으면 횡풍이나 반복된 조향으로 진폭이 쌓인다.

운전자가 바꿀 수 있는 것은 속도와 짐의 위치다. 짐을 뒤에 실으면 무게중심이 뒤로 가서 힌지를 누르는 하중이 줄고, 끝에 실린 짐은 yaw 관성도 키운다. 힌지 하중의 허용 범위는 견인차와 커플링의 규격이 따로 정한다. 승용차와 트레일러 조합의 감쇠를 측정하는 시험은 ISO 9815에 정해져 있다. 여러 속도로 직진하면서 조향 펄스를 한 번 주어 yaw 진동을 일으키고, 조향을 고정한 채 진동이 줄어드는 정도를 측정한다.

## 4. 실차 시험 결과

### 4.1 제어 방식에 따른 굴절각

Zanchetta 등은 바퀴마다 모터가 있는 전기 Range Rover Evoque 시제차로 두 트레일러를 끌며 torque vectoring의 효과를 시험했다. 견인차는 2290 kg, 축거 2.660 m이고 뒤축에서 힌지까지는 0.850 m다. 트레일러 A는 1400 kg, B는 1000 kg이다. 제어는 세 가지로 나눴다. 제어 없음(Passive), 견인차의 yaw rate만 제어(YR), yaw rate 제어에 굴절각을 더한 것(YR + HA)이다.

| 시험 | Passive | YR | YR + HA |
| --- | :---: | :---: | :---: |
| 단일 사인(70 km/h, 조향 휠 50°, 3 s), 굴절각 최댓값 | 28.02° | 31.82° | 10.65° |
| 사인 sweep(90 km/h에서 시작, 20°), 도달한 최고 주파수 | 0.5 Hz | 0.6 Hz | 1.1 Hz |
| 0.67 Hz 연속 사인(90 km/h에서 시작, 20°) | 중단 | 중단 | 완료 |
| 장애물 회피(트레일러 B), 통과한 최대 진입 속도 | –(49 km/h에서 콘 접촉) | 49 km/h | 50, 52 km/h(설정 두 가지) |

_표 2. Lommel 시험장의 실차 결과(Zanchetta 등). 앞의 세 시험은 트레일러 A다. 시험 조건의 50°와 20°는 조향 휠 각이고, 1.1 Hz는 불안정이 아니라 시험로 길이 때문에 멈춘 값이다._

견인차의 yaw rate만 제어했을 때 굴절각은 제어가 없을 때보다 줄지 않았다. 횡가속도 최댓값이 8 m/s²인 이 시험에서 견인차는 목표 yaw rate를 거의 따라갔고, YR 제어가 개입할 오차가 작았다. 트레일러의 흔들림을 줄이려면 트레일러의 운동도 되먹임해야 한다. 이 시험은 측정한 굴절각을 썼다. 굴절각 센서 없이 견인차 yaw rate의 예측값과 측정값 차이에서 0.5~2 Hz의 진동 성분을 걸러 흔들림을 감지하고 제동을 거는 방식도 있다. 사인 sweep에서는 Passive가 약 0.5 Hz, YR이 약 0.6 Hz에서 공진했다.

### 4.2 Rearward amplification

안정한 조합이라도 뒤 트레일러의 횡가속도는 견인차보다 클 수 있다. 두 횡가속도의 비를 rearward amplification(RA)이라고 한다. RA가 크면 급한 차로 변경에서 견인차보다 마지막 트레일러가 먼저 미끄러지거나 넘어질 수 있다.

| 조합과 조건 | RA | 출처 |
| --- | :---: | :---: |
| Western double, 88 km/h 경로 추종(0.15 g, 주기 2.5 s) | 2.0 | Fancher, Winkler |
| A-train triple, 85 km/h | 2.5 | Fancher, Winkler |
| 같은 차량을 C-dolly로 연결 | 1.8 | Fancher, Winkler |
| B-double 도로 주행, 전달함수의 최댓값(0.8 Hz) | 2.85 | Sweatman |
| 같은 B-double의 표준 차로 변경 시험(0.4 Hz) | 1.11 | Sweatman |

_표 3. 대형 트럭 조합에서 측정한 RA._

RA는 조향 주파수에 따라 달라지므로 시험 조건 없이 숫자만 비교할 수 없다. Sweatman의 B-double은 표준 시험의 주파수에서는 1.11이지만 도로 주행 자료로 구한 전달함수의 최댓값은 0.8 Hz에서 나왔다. 운전자의 조향은 주로 0.2~0.6 Hz에 있으므로 전달함수의 최댓값만으로 위험을 판단하지는 않는다. Fancher와 Winkler는 횡가속도 진폭을 0.15 g보다 낮추면 측정한 RA가 커지는 경향이 있다고 적었다. 타이어의 영향도 커서, 2.0인 Western double에 cornering stiffness가 5/7 수준인 bias ply 타이어를 끼우면 2.3을 넘을 수 있다고 추정했다.

## 5. 후진 기구학

### 5.1 굴절각의 변화와 평형 조향각

저속에서는 타이어 slip을 무시하고 바퀴가 향한 방향으로만 구른다고 본다. 견인차 뒤축의 속도를 $$v$$(후진이면 음)라고 하고 뒤축에서 힌지까지의 거리를 $$d=l_h-l_r$$로 쓰면

$$
r_1=\frac{v\tan\delta}{L_1},\qquad
r_2=\frac{v\sin\gamma-d\,r_1\cos\gamma}{L_2}
$$

$$
\begin{aligned}
\dot\gamma&=r_1-r_2\\[1ex]
&=\frac{v\tan\delta}{L_1}\left(1+\frac{d}{L_2}\cos\gamma\right)-\frac{v}{L_2}\sin\gamma
\end{aligned}
$$

이다. 직진 근처에서 선형화하면

$$
\dot\gamma\approx\frac{v}{L_1}\left(1+\frac{d}{L_2}\right)\delta-\frac{v}{L_2}\gamma
$$

이므로 특성근은 $$-v/L_2$$다. 전진($$v>0$$)하면 음수여서 안정하고, 후진($$v<0$$)하면 속도의 크기와 관계없이 양수여서 불안정하다. $$\delta=0$$으로 두고 이동 거리 $$s$$(전진이 양)로 적분하면 닫힌 식이 나온다.

$$
\tan\frac{\gamma(s)}{2}=\tan\frac{\gamma_0}{2}\,e^{-s/L_2}
$$

작은 굴절각은 $$L_2$$만큼 전진할 때마다 약 $$1/e$$로 줄고, $$L_2$$만큼 후진할 때마다 약 $$e$$배로 커진다. 커지는 정도가 시간이 아니라 거리로 정해지므로 천천히 후진해도 불안정하고, 속도를 낮추면 반응할 시간만 늘어난다. $$L_2$$가 짧을수록 같은 거리에서 굴절각이 더 빨리 커진다.

굴절각을 일정하게 유지하는 조향각은 $$\dot\gamma=0$$에서 구한다.

$$
\tan\delta^*=\frac{L_1\sin\gamma}{L_2+d\cos\gamma}
$$

조향각을 $$\delta^*$$로 고정한 채 굴절각이 조금 벗어났을 때의 특성근은

$$
\left.\frac{\partial\dot\gamma}{\partial\gamma}\right|_{\delta^*}=-\frac{v}{L_2}\,\frac{d+L_2\cos\gamma}{L_2+d\cos\gamma}
$$

이다. $$d\ge0$$이면 90°보다 작은 굴절각에서 분수가 양수이므로, 후진 중에는 $$\delta^*$$를 유지해도 작은 오차가 커진다. 후진 제어에는 굴절각 되먹임이 필요하다. 양의 굴절각을 후진하면서 줄이려면 $$\delta^*$$보다 더 꺾어야 한다. $$\delta^*$$가 차량의 최대 조향각에 이르는 굴절각이 한계다. 이보다 접히면 끝까지 꺾어도 굴절각이 계속 커지므로 전진해서 펴야 한다.

### 5.2 계산 코드

아래 프로그램은 표 2의 차량과 두 트레일러 치수를 5.1절의 식에 넣는다. 힌지에 실리는 정하중 $$m_2gb_2/L_2$$, 반경 20 m 원을 돌 때의 굴절각, 평형 조향각, 조향을 0으로 두고 5 m 후진했을 때의 굴절각을 구한다. 굴절각은 원의 기하로 따로 구한 값과, 후진 결과는 RK4로 적분한 값과 비교한다.

```python
"""견인차-트레일러의 저속 기구학. 치수는 Zanchetta 등(2019)의 표 1."""
import math

L1, D = 2.660, 0.850  # 축거, 뒤축에서 힌지까지 [m]
TRAILERS = (("A", 1400.0, 2.666, 2.800), ("B", 1000.0, 1.961, 2.300))  # 질량, 힌지-무게중심, 힌지-축


def rate(gamma, steer, l2):
    """이동 거리 1 m당 굴절각 변화 [rad/m]. 전진이 양."""
    return (math.tan(steer) / L1 * (1.0 + (D / l2 * math.cos(gamma)))) - (math.sin(gamma) / l2)


def travel(gamma, steer, l2, distance, steps=1000):
    h = distance / steps
    for _ in range(steps):
        k1 = rate(gamma, steer, l2)
        k2 = rate(gamma + (h * k1 / 2), steer, l2)
        k3 = rate(gamma + (h * k2 / 2), steer, l2)
        k4 = rate(gamma + (h * k3), steer, l2)
        gamma += h * (k1 + (2 * k2) + (2 * k3) + k4) / 6
    return gamma


def hold_steer(gamma, l2):
    return math.atan(L1 * math.sin(gamma) / (l2 + (D * math.cos(gamma))))


for name, mass, a2, l2 in TRAILERS:
    print(f"trailer {name}: hitch load {mass * (l2 - a2) / l2:.1f} kg")
    radius = 20.0
    circle = math.atan(D / radius) + math.atan(l2 / math.sqrt((radius**2) + (D**2) - (l2**2)))
    settled = travel(0.0, math.atan(L1 / radius), l2, 60.0)
    print(f"  R = 20 m: {math.degrees(circle):.3f} deg, integrated {math.degrees(settled):.3f} deg")
    angles = (10.0, 30.0, 60.0)
    text = ", ".join(f"{math.degrees(hold_steer(math.radians(a), l2)):.2f}" for a in angles)
    print(f"  hold steer at 10, 30, 60 deg: {text} deg")
    start = math.radians(2.0)
    closed = 2.0 * math.atan(math.tan(start / 2) * math.exp(5.0 / l2))
    print(f"  reverse 5 m from 2 deg: {math.degrees(closed):.3f} deg, "
          f"integrated {math.degrees(travel(start, 0.0, l2, -5.0)):.3f} deg")
```

{% raw %}
```cpp
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace trailer {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t));
static_assert(std::numeric_limits<float64_t>::is_iec559);

constexpr float64_t wheelbase{2.660};
constexpr float64_t overhang{0.850};
constexpr float64_t to_deg{180.0 / 3.14159265358979323846};

struct Trailer {
  const char* name;
  float64_t mass;
  float64_t a2;
  float64_t l2;
};

constexpr std::array<Trailer, 2U> trailers{
    {{"A", 1400.0, 2.666, 2.800}, {"B", 1000.0, 1.961, 2.300}}};

// 이동 거리 1 m당 굴절각 변화 [rad/m]. 전진이 양.
[[nodiscard]] inline float64_t rate(const float64_t gamma, const float64_t steer, const float64_t l2) {
  const float64_t tractor{(std::tan(steer) / wheelbase) *
                          (1.0 + ((overhang / l2) * std::cos(gamma)))};
  return tractor - (std::sin(gamma) / l2);
}

[[nodiscard]] inline float64_t travel(const float64_t start, const float64_t steer, const float64_t l2,
                               const float64_t distance) {
  constexpr std::int32_t steps{1000};
  const float64_t h{distance / static_cast<float64_t>(steps)};
  float64_t gamma{start};
  for (std::int32_t n{0}; n < steps; ++n) {
    const float64_t k1{rate(gamma, steer, l2)};
    const float64_t k2{rate(gamma + ((h * k1) / 2.0), steer, l2)};
    const float64_t k3{rate(gamma + ((h * k2) / 2.0), steer, l2)};
    const float64_t k4{rate(gamma + (h * k3), steer, l2)};
    gamma += (h * (((k1 + (2.0 * k2)) + (2.0 * k3)) + k4)) / 6.0;
  }
  return gamma;
}

[[nodiscard]] inline float64_t hold_steer(const float64_t gamma, const float64_t l2) {
  return std::atan((wheelbase * std::sin(gamma)) / (l2 + (overhang * std::cos(gamma))));
}

inline void report(const Trailer& unit) {
  constexpr float64_t radius{20.0};
  constexpr float64_t start{2.0 / to_deg};
  constexpr std::array<float64_t, 3U> angles{10.0, 30.0, 60.0};
  const float64_t l2{unit.l2};
  std::cout << std::fixed << std::setprecision(1) << "trailer " << unit.name << ": hitch load "
            << ((unit.mass * (l2 - unit.a2)) / l2) << " kg\n"
            << std::setprecision(3);
  const float64_t reach{std::sqrt(((radius * radius) + (overhang * overhang)) - (l2 * l2))};
  const float64_t circle{std::atan(overhang / radius) + std::atan(l2 / reach)};
  const float64_t settled{travel(0.0, std::atan(wheelbase / radius), l2, 60.0)};
  std::cout << "  R = 20 m: " << (circle * to_deg) << " deg, integrated " << (settled * to_deg)
            << " deg\n"
            << std::setprecision(2);
  const char* separator{"  hold steer at 10, 30, 60 deg: "};
  for (const float64_t angle : angles) {
    std::cout << separator << (hold_steer(angle / to_deg, l2) * to_deg);
    separator = ", ";
  }
  const float64_t closed{2.0 * std::atan(std::tan(start / 2.0) * std::exp(5.0 / l2))};
  std::cout << " deg\n"
            << std::setprecision(3) << "  reverse 5 m from 2 deg: " << (closed * to_deg)
            << " deg, integrated " << (travel(start, 0.0, l2, -5.0) * to_deg) << " deg\n";
}

}  // namespace trailer

int main() {
  std::int32_t status{0};
  try {
    for (const trailer::Trailer& unit : trailer::trailers) {
      trailer::report(unit);
    }
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

C++ 코드는 MISRA C++:2023을 참고해 썼고 출력은 Python과 같다.

```text
trailer A: hitch load 67.0 kg
  R = 20 m: 10.474 deg, integrated 10.474 deg
  hold steer at 10, 30, 60 deg: 7.24, 20.61, 35.54 deg
  reverse 5 m from 2 deg: 11.886 deg, integrated 11.886 deg
trailer B: hitch load 147.4 kg
  R = 20 m: 9.031 deg, integrated 9.031 deg
  hold steer at 10, 30, 60 deg: 8.38, 23.66, 40.21 deg
  reverse 5 m from 2 deg: 17.451 deg, integrated 17.451 deg
```

원의 기하로 구한 굴절각과 식을 적분한 값이 같으므로 $$\dot\gamma$$ 식의 부호와 $$d$$의 방향이 맞다. 굴절각 2°에서 조향을 0으로 둔 채 5 m만 후진하면 A는 11.9°, B는 17.5°까지 벌어진다. 굴절각 30°를 유지하는 데 필요한 조향각은 A가 20.6°, B가 23.7°다. 견인차의 최대 조향각을 이 식의 $$\delta^*$$에 넣어 굴절각의 한계를 구하고, 후진 제어기의 경로와 조향을 그보다 안쪽으로 제한한다.

> 굴절각의 부호는 문헌과 센서마다 다르다. $$\psi_2-\psi_1$$로 정의한 식을 섞어 쓰면 후진 제어기의 되먹임의 부호가 반대가 된다. 좌선회로 전진할 때 센서 값이 양인지부터 확인한다.
{: .prompt-warning }

## 6. 유효 범위와 한계

선형 모델은 직진 근처의 안정성과 작은 조향에 대한 응답을 나타낸다. 표 4의 조건에서는 결과를 그대로 쓸 수 없다.

| 조건 | 빠진 것 | 필요한 모델 |
| :---: | :---: | :---: |
| 제동·구동 중의 jackknife | 타이어의 종·횡 힘 결합, 바퀴 잠김 | 두 차체에 바퀴 회전과 combined slip을 넣은 모델 ([휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})) |
| 굴절각이 큰 상태 | $$\sin\gamma$$, $$\cos\gamma$$, 타이어 포화 | 비선형 평면 모델 |
| 트레일러의 전복 | Roll, load transfer, 커플러의 roll stiffness | Roll을 포함한 굴절 차량 모델 ([Yaw-roll 모델과 rollover 지표]({% post_url 2026-12-26-vdyn-05-yaw-roll %})) |
| 진폭이 일정하게 유지되는 snaking | 힌지의 마찰과 유격, 타이어의 비선형성 | 마찰과 유격을 넣은 비선형 모델 |
| 여러 축의 저속 선회 | 축 사이에서 서로 끌리는 타이어 힘 | 축을 따로 둔 모델 |

_표 4. 선형 모델을 벗어나는 조건과 필요한 모델._

표 2의 28°나 31°처럼 큰 굴절각은 이미 선형 범위 밖이다. 임계 속도도 적재 상태와 타이어 공기압에 따라 달라지므로 한 적재 조건의 계산값을 그 조합의 고정된 값으로 쓰지 않는다.

## 정리

- 굴절각을 넣은 선형 모델의 상태는 견인차 횡속도, 두 yaw rate, 굴절각의 네 개다.
- Snaking은 진동근, jackknife는 실근의 불안정이다. 선형 모델의 jackknife 속도는 $$\sqrt{-L_1/K_1}$$이다.
- 실차 시험에서 견인차의 yaw rate만 목표에 맞추면 굴절각이 줄지 않았고, 굴절각을 함께 되먹임하자 최댓값이 28.02°에서 10.65°로 줄었다.
- Rearward amplification은 조향 주파수와 횡가속도 진폭을 함께 적어야 비교할 수 있다.
- 후진은 속도와 관계없이 불안정하고, 굴절각은 $$L_2$$만큼 후진할 때마다 약 $$e$$배로 커진다.

## 참고 자료

- M. Zanchetta, D. Tavernini, A. Sorniotti 외, "Trailer control through vehicle yaw moment control: Theoretical analysis and experimental assessment," *Mechatronics*, 64, 102282, 2019. [공개본](https://shura.shu.ac.uk/25224/)
- P. S. Fancher, C. B. Winkler, "A methodology for measuring rearward amplification," 1992. [원문](https://hvttforum.org/wp-content/uploads/2019/11/A-methodology-for-measuring-rearward-amplification-Fancher-.pdf)
- P. F. Sweatman, "Putting the Driver in the Vehicle Performance Equation with On-Road Testing," 2002. [원문](https://hvttforum.org/wp-content/uploads/2019/11/Pu1ting-The-Driver-In-The-Vehicle-Performance-Equation-With-On-Road-Testing-Sweatman.pdf)
- ISO 9815, *Road vehicles — Passenger-car and trailer combinations — Lateral stability test*

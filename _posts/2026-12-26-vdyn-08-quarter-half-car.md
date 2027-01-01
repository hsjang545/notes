---
title: "Quarter, half, full car 승차감 모델의 운동방정식"
title_only: true
description: "노면 입력에 대한 차체와 바퀴의 상하 운동방정식, quarter·half·full car의 차이, 고유진동수와 불변점 계산, four-post 시험에서 확인된 모델의 한계."
date: 2026-12-26 19:31:00 +0900
categories: [차량 동역학, Roll과 승차감]
tags: [vehicle-dynamics, quarter-car, half-car, full-car, ride-comfort, suspension, iso-8608, anti-roll-bar]
series: vdyn
series_order: 8
math: true
---

> **이 글의 내용**
>
> - **목적**: Quarter, half, full car 모델의 운동방정식과 차이, 상황에 맞는 모델을 설명한다.
> - **대상**: 센서 장착부의 진동을 예측하거나 스프링과 댐퍼를 고르는 사람
> - **다루는 내용**
>   1. **권장 모델과 공통 가정**: 상황별 모델과 이유, 세 모델의 차이
>   2. **Quarter car**: 고유진동수, 전달함수, 불변점
>   3. **노면 입력**: 노면 스펙트럼과 속도의 관계
>   4. **Half car와 full car**: pitch, roll, 안티롤바가 더해진 식
>   5. **고유진동수 계산**: 공개 파라미터를 넣은 계산 코드와 결과
>   6. **시험 결과와 유효 범위**: four-post 시험과의 차이, 모델이 맞지 않는 조건
> - **기준 자료**: ISO 8608, CommonRoad가 공개한 BMW 320i 파라미터, Oxford Brookes University의 four-post 시험 논문 두 편
{: .prompt-summary }

차체에 단 센서가 흔들리는 주파수를 구하거나 스프링과 댐퍼를 고르려면 노면에서 차체까지의 상하 운동을 풀어야 한다. 바퀴 하나만 떼어 낸 quarter car, 앞뒤를 이은 half car, 네 바퀴를 모두 넣은 full car는 계산하는 운동이 다르다.

## 1. 권장 모델과 공통 가정

**스프링과 댐퍼를 고를 때는 quarter car를 쓴다. 앞뒤 위치별 진동이나 pitch를 보려면 half car, 좌우가 다른 노면이나 안티롤바의 영향을 보려면 full car를 쓴다.** Quarter car에는 pitch와 roll이 없고 half car에는 roll이 없다.

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| --- | :---: | --- |
| 스프링과 댐퍼를 고른다 | Quarter car | 차체와 바퀴의 두 모드와 전달함수로 절충을 볼 수 있다 |
| 앞뒤 위치별 진동이나 pitch를 본다 | Half car | 뒷바퀴가 같은 노면을 늦게 지나는 효과가 들어간다 |
| 좌우가 다른 노면이나 안티롤바를 본다 | Full car | Roll과 좌우 현가의 연결은 이 모델에만 있다 |
| 평탄한 노면에서 roll의 과도 응답을 본다 | 8DoF ([Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %})) | 노면이 아니라 선회가 입력이다 |
| 선회나 제동 중에 요철을 밟는다 | 14DoF ([14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})) | Load transfer와 타이어 수평력이 필요하다 |

_표 1. 상황에 따른 모델._

선회나 제동이 입력이면 세 모델 모두 맞지 않으므로 표의 아래 두 줄처럼 다른 모델을 쓴다. Full car를 쓰더라도 roll 결과는 따로 확인한다. 바퀴를 유압으로 흔드는 four-post 시험에서 pitch와 상하는 대체로 맞았지만 roll은 차이가 컸다(6.1절).

### 1.2 세 모델의 차이

| 구분 | 항목 | Quarter car | Half car(pitch) | Full car |
| :---: | :---: | :---: | :---: | :---: |
| 구조 | DoF | 2: 차체 상하, 바퀴 상하 | 4: 차체 상하·pitch, 앞뒤 바퀴 상하 | 7: 차체 상하·pitch·roll, 네 바퀴 상하 |
| | 노면 입력 | 바퀴 하나의 노면 높이 | 앞뒤 높이. 뒤는 $$L/V$$만큼 늦음 | 네 바퀴의 높이. 좌우 차이를 포함 |
| 해석 | 볼 수 있는 것 | 고유진동수, 댐퍼와 스프링의 절충, 바퀴 하중 변동 | 앞뒤 시간차에 의한 pitch, 앞뒤 위치별 진동 | 좌우가 다른 노면의 roll, 안티롤바의 영향 |
| | 나타내지 못하는 운동 | Pitch, roll | Roll | 선회, 제동 |
| 계산 예 | 차체 모드 | 1.42 Hz | 1.42, 1.44 Hz | 1.42, 1.44, 2.30 Hz |
| | 바퀴 모드 | 12.06 Hz | 11.90, 12.06 Hz | 11.90, 11.99, 12.06, 12.31 Hz |

_표 2. 세 모델의 차이. 계산 예는 BMW 320i의 공개 파라미터를 넣은 5장의 결과로, 측정값이 아니다. Quarter car는 앞바퀴이고, half car는 full car의 모드에서 roll 쪽 셋을 제외한 값이다._

Full car의 DoF는 일곱이다. 종·횡·yaw와 바퀴 회전을 푸는 7DoF 평면 모델 ([휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %}))과는 다른 모델이다.

### 1.3 공통 가정

차량이 일정한 속도로 직진한다고 보고 노면 높이를 입력으로 넣는다. 세 모델의 공통 가정은 다음과 같다.

- 스프링, 댐퍼, 타이어는 선형이다. 스토퍼, 마찰, 타이어 감쇠는 없다.
- 스프링과 댐퍼 값은 바퀴 위치로 환산한 것이다. 스프링이 다른 위치에 달려 있으면 레버비의 제곱을 곱한다.
- 타이어는 점 접촉하고 노면에서 떨어지지 않는다.
- 변위는 모두 정적 평형을 기준으로 한다. 그래서 중력과 정적 스프링력은 상하 식에 남지 않는다.
- 차체가 기울 때 무게중심이 옆으로 옮겨 가며 생기는 중력 모멘트와, 바퀴 질량이 차체와 함께 옆으로 움직이는 관성은 무시한다. 두 효과를 넣은 14DoF 모델에서는 같은 파라미터의 roll 고유진동수가 2.30 Hz에서 2.19 Hz로 낮아진다 ([14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})).

좌표축과 roll, pitch의 방향은 [Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %})과 같은 ISO 8855를 따른다. $$m_u$$, $$k_s$$, $$c_s$$, $$k_t$$는 모두 바퀴 하나의 값이고, 안티롤바 강성 $$K_{arb}$$만 축당 값이다. 현가의 변위는 늘어나는 쪽이 양이어서, 바퀴 상승량을 쓰는 [14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %})의 $$s_i$$와 부호가 반대다.

## 2. Quarter car

### 2.1 운동방정식

![Quarter car와 pitch half car의 구조](/assets/img/vdyn-08-quarter-half-car/structure.svg){: width="820" }
_그림 1. 변위는 모두 위쪽이 양이다. Half car는 차량의 좌우 한쪽만 나타낸다._

차체 변위를 $$z_s$$, 바퀴 변위를 $$z_u$$, 노면 높이를 $$z_r$$, 현가의 늘어남을 $$d=z_s-z_u$$라고 하면 운동방정식은 다음과 같다. $$m_s^q$$는 바퀴 하나가 받치는 sprung mass로, 앞바퀴는 $$m_sl_r/(2L)$$이다.

$$
\begin{aligned}
m_s^q\ddot z_s&=-k_sd-c_s\dot d\\
m_u\ddot z_u&=k_sd+c_s\dot d-k_t(z_u-z_r)
\end{aligned}
$$

### 2.2 고유진동수

감쇠를 제외하고 특성방정식을 세우면

$$
\begin{aligned}
&m_s^qm_u\omega^4-\left[m_s^q(k_s+k_t)+m_uk_s\right]\omega^2\\
&\quad+k_sk_t=0
\end{aligned}
$$

이다. $$k_t\gg k_s$$, $$m_s^q\gg m_u$$이므로 두 모드의 근삿값을 따로 구할 수 있다. 낮은 쪽은 차체가 직렬로 연결된 두 스프링 위에서 흔들리는 모드이고, 높은 쪽은 차체가 멈춘 채 바퀴만 두 스프링 사이에서 튀는 모드(wheel hop)다.

$$
\omega_s\approx\sqrt{\frac{1}{m_s^q}\frac{k_sk_t}{k_s+k_t}},\quad
\omega_u\approx\sqrt{\frac{k_s+k_t}{m_u}}
$$

### 2.3 전달함수와 불변점

노면 변위에 대한 응답은 분모가 모두 같다.

$$
\begin{aligned}
D(s)&=(m_s^qs^2+c_ss+k_s)\\
&\quad\times(m_us^2+c_ss+k_s+k_t)\\
&\quad-(c_ss+k_s)^2
\end{aligned}
$$

$$
\begin{aligned}
\frac{Z_s}{Z_r}&=\frac{k_t(c_ss+k_s)}{D(s)}\\
\frac{Z_u}{Z_r}&=\frac{k_t(m_s^qs^2+c_ss+k_s)}{D(s)}
\end{aligned}
$$

승차감은 차체 가속도 $$s^2Z_s$$, 필요한 스트로크는 현가 변위 $$Z_s-Z_u$$, 접지성은 타이어 변형 $$Z_u-Z_r$$로 본다.

![감쇠를 바꿨을 때 quarter car의 세 전달함수](/assets/img/vdyn-08-quarter-half-car/damping.svg){: width="860" }
_그림 2. BMW 320i 앞바퀴의 공개 파라미터를 위 식에 넣어 그린 것. 흰 점은 스프링과 댐퍼를 어떻게 바꿔도 지나는 불변점이다._

댐퍼를 키우면 두 공진의 현가 변위와 차체 공진의 가속도는 줄지만, 두 공진 사이와 wheel hop 위쪽의 차체 가속도는 커진다. 댐퍼가 바퀴의 빠른 움직임을 차체로 전달하기 때문이다. 센서 장착부의 진동을 줄이려고 댐퍼만 키우면 수 Hz 대역의 진동은 늘어난다.

불변점은 두 운동방정식을 더하면 나온다. 현가력이 사라지고 $$m_s^q\ddot z_s+m_u\ddot z_u=-k_t(z_u-z_r)$$가 남는다. $$\omega^2=k_t/m_u$$에서는 $$z_u$$의 계수가 0이 되어 $$\lvert\ddot z_s/z_r\rvert=k_t/m_s^q$$이고, $$\omega^2=k_t/(m_s^q+m_u)$$에서는 현가 변위의 크기가 $$\lvert z_r\rvert(m_s^q+m_u)/m_s^q$$로 고정된다. 두 값에는 $$k_s$$와 $$c_s$$가 없다. 전달함수를 구현한 뒤 $$c_s$$와 $$k_s$$를 바꿔도 이 두 값이 그대로인지 확인하면 검산이 된다.

## 3. 노면 입력

### 3.1 스펙트럼과 응답의 분산

ISO 8608 방식은 노면 높이를 공간 주파수 $$n$$(cycle/m)에 대한 PSD로 나타내고 로그 축의 직선으로 근사한다. 기준 공간 주파수는 $$n_0=0.1$$ cycle/m이고, 노면 등급은 기울기(waviness) $$w=2$$를 기준으로 나눈다.

$$
G_d(n)=G_d(n_0)\left(\frac{n}{n_0}\right)^{-w}
$$

속도 $$V$$로 달리면 $$f=nV$$이므로 $$G_d(f)=G_d(n)/V$$이고, $$w=2$$이면 노면의 상하 속도 스펙트럼은 $$G_v=(2\pi)^2G_d(n_0)n_0^2V$$로 주파수와 무관한 상수가 된다. 이 입력에서는 응답의 분산이 닫힌 식으로 풀린다. $$M=m_s^q+m_u$$라고 쓰면

$$
\begin{aligned}
\sigma_{\ddot z_s}^2&=\frac{G_v}{4}\left[\frac{Mk_s^2}{(m_s^q)^2c_s}+\frac{k_tc_s}{(m_s^q)^2}\right]\\
\sigma_{z_s-z_u}^2&=\frac{G_v}{4}\frac{M}{c_s}
\end{aligned}
$$

이다. $$G_v\propto V$$이므로 응답의 실효값은 속도의 제곱근에 비례한다. 현가 변위는 스프링 강성과 무관하고, 가속도를 가장 작게 하는 감쇠는 $$c_s=k_s\sqrt{M/k_t}$$다. $$G_d$$와 $$G_v$$는 양의 주파수만 쓰는 단측 스펙트럼이다. 양측 스펙트럼은 두 배로 바꿔 넣는다.

### 3.2 지배적인 파장이 있는 노면

3.1절의 직선을 따르지 않는 노면도 있다. Žuraulis 등은 자갈길 160 m 구간을 정비 이틀 뒤(PS-1), 3주 뒤(PS-2), 다시 정비하기 직전의 가장 나쁜 상태(PS-3)에서 측정했다. PS-3에서는 약 0.5 m(2 cycle/m)의 짧은 파장이 지배적이었다. 빨래판 모양의 요철(corrugation)이다. 그런데 80 km/h 기준 IRI(국제 평탄성 지수)는 PS-1이 6.33, PS-2가 7.28, PS-3이 5.51 m/km로, 가장 나쁜 상태가 가장 낮게 나왔다.

파장이 정해져 있으면 $$f=nV$$로 입력 주파수를 구한다. 0.5 m 파장은 20 km/h에서 11.1 Hz, 30 km/h에서 16.7 Hz의 입력이 되어 승용차의 wheel hop 대역에 들어간다. 같은 식으로 wheel hop과 겹치는 속도를 계산해 피할 수 있다.

## 4. Half car와 full car

### 4.1 Half car

Sprung mass 무게중심의 상하 변위를 $$z$$, pitch를 $$\theta$$로 두면, 무게중심에서 앞쪽으로 $$x_i$$만큼 떨어진 차체 점의 변위는 $$z_i=z-x_i\theta$$다. ISO 8855의 y축은 좌측을 향하므로 앞이 내려가는 방향이 $$\theta$$의 양이다. 현가력을 $$F_i=k_{si}d_i+c_{si}\dot d_i$$라고 하면 차량 한쪽의 식은 다음과 같다.

$$
\begin{aligned}
\tfrac12m_s\ddot z&=-F_f-F_r\\
\tfrac12I_{ys}\ddot\theta&=l_fF_f-l_rF_r\\
m_{ui}\ddot z_{ui}&=F_i-k_t(z_{ui}-z_{ri})\qquad(i=f,\ r)
\end{aligned}
$$

앞뒤가 얼마나 묶이는지는 $$I_{ys}/(m_sl_fl_r)$$로 가늠한다. 이 비가 1이면 앞 현가 위의 차체 점과 뒤 현가 위의 점이 서로 영향을 주지 않아 half car는 quarter car 두 개로 나뉜다. 5장의 계산에 쓴 BMW 320i의 공개 파라미터로는 0.986이다. 1에 가까우므로 quarter car의 결과를 그 바퀴 위의 차체 점에 쓸 수 있다. 차체 중앙의 진동은 앞뒤 응답을 합쳐 따로 구한다.

뒷바퀴는 앞바퀴가 지난 노면을 $$\tau=L/V$$ 뒤에 지난다. 주파수 $$f$$ 성분에서 앞뒤 입력의 평균은 주로 상하 운동을, 차이의 절반은 주로 pitch를 일으키고 그 크기는 각각 다음과 같다.

$$
\begin{aligned}
\left|\frac{1+e^{-j2\pi f\tau}}{2}\right|&=|\cos\pi f\tau|\\
\left|\frac{1-e^{-j2\pi f\tau}}{2}\right|&=|\sin\pi f\tau|
\end{aligned}
$$

노면 파장이 축거의 두 배이면 앞뒤 입력이 반대가 되어 pitch가 커지고, 파장이 축거와 같으면 앞뒤가 함께 움직여 상하가 커진다. 앞뒤에 같은 입력을 넣거나 서로 무관한 무작위 노면을 넣으면 이 관계가 사라져 pitch 결과가 틀린다.

### 4.2 Full car

![Full car 승차감 모델의 구조](/assets/img/vdyn-08-quarter-half-car/full-car.svg){: width="760" }
_그림 3. 차체는 강체 하나, 바퀴는 상하로만 움직이는 질량 넷이다. 안티롤바는 같은 축의 좌우 바퀴를 묶는다._

Roll $$\phi$$를 더하면 바퀴 $$i$$ 위의 차체 점은 $$z_i=z-x_i\theta+y_i\phi$$이고 현가의 늘어남은 $$d_i=z_i-z_{ui}$$다. 안티롤바는 좌우 현가의 늘어남이 다를 때만 비틀린다. 상대 roll angle을 $$(d_L-d_R)/t$$로 보고 강성을 $$K_{arb}$$라고 하면 현가력은 다음과 같다. 위쪽 부호가 좌측 바퀴다.

$$
F_i=k_{si}d_i+c_{si}\dot d_i\pm\frac{K_{arb}}{t^2}(d_L-d_R)
$$

좌표를 $$\mathbf q=[z,\ \theta,\ \phi,\ z_{u,FL},\ z_{u,FR},\ z_{u,RL},\ z_{u,RR}]^T$$로 묶고 늘어남을 $$\mathbf d=\mathbf J\mathbf q$$, 안티롤바의 비틀림을 $$\boldsymbol\varphi=\mathbf A\mathbf q$$로 쓴다.

$$
\mathbf J=\begin{bmatrix}
1&-l_f&\tfrac{t_f}{2}&-1&0&0&0\\
1&-l_f&-\tfrac{t_f}{2}&0&-1&0&0\\
1&l_r&\tfrac{t_r}{2}&0&0&-1&0\\
1&l_r&-\tfrac{t_r}{2}&0&0&0&-1
\end{bmatrix}
$$

$$
\mathbf A=\begin{bmatrix}(\mathbf J_{FL}-\mathbf J_{FR})/t_f\\(\mathbf J_{RL}-\mathbf J_{RR})/t_r\end{bmatrix}
$$

$$
\mathbf M\ddot{\mathbf q}+\mathbf C\dot{\mathbf q}+\mathbf K\mathbf q=\mathbf G\mathbf z_r
$$

$$
\begin{aligned}
\mathbf C&=\mathbf J^T\mathrm{diag}(c_{si})\mathbf J\\
\mathbf K&=\mathbf J^T\mathrm{diag}(k_{si})\mathbf J\\
&+\mathbf A^T\mathrm{diag}(K_{arb,f},K_{arb,r})\mathbf A\\
&+\mathrm{diag}(0,0,0,k_t,k_t,k_t,k_t)
\end{aligned}
$$

$$\mathbf M=\mathrm{diag}(m_s,I_{ys},I_{xs},m_{uf},m_{uf},m_{ur},m_{ur})$$이고, $$\mathbf G$$는 위의 세 행이 0이고 아래 네 행이 $$k_t\mathbf I$$다. 7×7 행렬을 손으로 전개하지 않고 이렇게 조립하면 부호를 정하는 곳이 $$z_i$$의 정의 하나로 줄고 결과도 대칭이 된다. 좌측 두 바퀴만 남기고 roll 열을 제외한 뒤 $$m_s$$와 $$I_{ys}$$를 절반으로 두면 half car의 식이 된다.

좌우 현가와 질량이 같으면 일곱 모드는 half car의 네 모드와 roll 쪽 세 모드로 나뉜다. 안티롤바는 roll 쪽 식에만 있으므로 상하와 pitch 모드에는 영향을 주지 않는다. 대신 강성만 늘고 댐퍼는 그대로이므로 roll의 감쇠비가 떨어지고, 한쪽 바퀴가 밟은 요철이 반대쪽 바퀴로 전달된다.

> 안티롤바 강성은 정의를 확인하고 넣는다. 여기의 $$K_{arb}$$는 축의 상대 roll angle에 대한 모멘트[N m/rad]다. 바퀴 위치의 강성[N/m]으로 바꾸면 한쪽만 움직일 때 $$K_{arb}/t^2$$, 좌우를 반대로 움직일 때 $$2K_{arb}/t^2$$로 두 배 차이가 난다.
{: .prompt-warning }

노면 입력에서 앞뒤는 $$L/V$$의 지연으로 묶고, 좌우는 긴 파장에서는 거의 같고 짧은 파장에서는 서로 무관한 관계로 둔다. 좌우에 같은 노면을 넣으면 roll은 0이다.

## 5. 고유진동수 계산

CommonRoad 문서가 공개한 BMW 320i의 파라미터를 4.2절의 행렬에 넣어 고유진동수를 구한다. 이 자료의 보조 roll stiffness(축당 6915, 2644 N m/rad)를 $$K_{arb}$$로 썼다. 코드는 quarter car의 근사식과 불변점, 안티롤바를 제외했을 때 바뀌는 모드를 확인한다. 출력은 공개 파라미터를 식에 넣은 계산이며 측정값이 아니다.

```python
"""Quarter car의 고유진동수·불변점과 full car의 일곱 고유진동수. BMW 320i 공개 파라미터."""
import math

import numpy as np

M_S, I_YS, I_XS, M_U = 965.71, 1565.8, 207.27, 31.896  # kg, kg m^2, M_U는 바퀴당
L_F, L_R, T_F, T_R = 1.1562, 1.4227, 1.3868, 1.3640  # m
K_S, C_SF, K_T = (24453.138, 19635.505), 1786.2, 158294.1  # 스프링(앞, 뒤), 앞 댐퍼, 타이어
K_ARB = (6914.882, 2643.601)  # N m/rad, 축당


def quarter_modes(m_s, k_s):
    """비감쇠 고유진동수 [Hz]: 정확한 해 2개와 근사 2개."""
    a, b, c = m_s * M_U, (m_s * (k_s + K_T)) + (M_U * k_s), k_s * K_T
    root = math.sqrt((b * b) - (4 * a * c))
    exact = [math.sqrt((b + sign * root) / (2 * a)) for sign in (-1, 1)]
    approx = [math.sqrt(k_s * K_T / (k_s + K_T) / m_s), math.sqrt((k_s + K_T) / M_U)]
    return [w / (2 * math.pi) for w in exact + approx]


def body_gain(m_s, k_s, c_s, w):
    """노면 변위에 대한 차체 가속도의 크기 [1/s^2]."""
    s = 1j * w
    b = (c_s * s) + k_s
    d = (((m_s * s * s) + b) * ((M_U * s * s) + b + K_T)) - (b * b)
    return abs(s * s * K_T * b / d)


def full_modes(arb):
    """비감쇠 고유진동수 [Hz]와 노면·바퀴·차체를 한 평면처럼 함께 움직였을 때의 잔차."""
    x, y = (L_F, L_F, -L_R, -L_R), (T_F / 2, -T_F / 2, T_R / 2, -T_R / 2)
    j = np.array([[1.0, -x[i], y[i]] + [-1.0 if n == i else 0.0 for n in range(4)] for i in range(4)])
    a = np.array([(j[0] - j[1]) / T_F, (j[2] - j[3]) / T_R])
    k = j.T @ np.diag([K_S[0], K_S[0], K_S[1], K_S[1]]) @ j
    k += a.T @ np.diag([arb * K_ARB[0], arb * K_ARB[1]]) @ a
    k += np.diag([0.0] * 3 + [K_T] * 4)
    m = np.sqrt([M_S, I_YS, I_XS] + [M_U] * 4)
    plane = [1.0 - (0.1 * x[i]) + (0.2 * y[i]) for i in range(4)]  # 상하 1, pitch 0.1, roll 0.2
    lift = k @ np.array([1.0, 0.1, 0.2] + plane) - np.array([0.0] * 3 + [K_T * z for z in plane])
    return np.sqrt(np.linalg.eigvalsh(k / np.outer(m, m))) / (2 * math.pi), np.abs(lift).max()


m_q = M_S * L_R / (2 * (L_F + L_R))
print("quarter: " + ", ".join(f"{f:.2f}" for f in quarter_modes(m_q, K_S[0])) + " Hz")
w = math.sqrt(K_T / M_U)
for scale in (0.5, 1.0, 2.0):
    print(f"c_s x {scale:.1f}: {body_gain(m_q, K_S[0], scale * C_SF, w):.1f} 1/s^2")
print(f"k_t/m_s = {K_T / m_q:.1f} 1/s^2 at {w / (2 * math.pi):.2f} Hz")
print(f"best c_s = {K_S[0] * math.sqrt((m_q + M_U) / K_T):.0f} N s/m")
print(f"I_ys/(m_s l_f l_r) = {I_YS / (M_S * L_F * L_R):.3f}")
for arb in (0.0, 1.0):
    modes, residual = full_modes(arb)
    print(f"arb x {arb:.0f}: " + ", ".join(f"{f:.2f}" for f in modes) + f" Hz, residual {residual:.3f}")
```

{% raw %}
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

namespace ride {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t));
static_assert(std::numeric_limits<float64_t>::is_iec559);

constexpr std::size_t dof{7U};
using Row = std::array<float64_t, dof>;
using Matrix = std::array<Row, dof>;

constexpr float64_t pi{3.14159265358979323846};
constexpr float64_t m_s{965.71};
constexpr float64_t i_ys{1565.8};
constexpr float64_t i_xs{207.27};
constexpr float64_t m_u{31.896};
constexpr float64_t l_f{1.1562};
constexpr float64_t l_r{1.4227};
constexpr float64_t t_f{1.3868};
constexpr float64_t t_r{1.3640};
constexpr float64_t k_sf{24453.138};
constexpr float64_t k_sr{19635.505};
constexpr float64_t c_sf{1786.2};
constexpr float64_t k_t{158294.1};
constexpr float64_t arb_f{6914.882};
constexpr float64_t arb_r{2643.601};

struct FullModes {
  Row hz{};
  float64_t residual{0.0};
};

[[nodiscard]] inline std::array<float64_t, 4U> quarter_modes(const float64_t mass, const float64_t k_s) {
  const float64_t a{mass * m_u};
  const float64_t b{(mass * (k_s + k_t)) + (m_u * k_s)};
  const float64_t c{k_s * k_t};
  const float64_t root{std::sqrt((b * b) - (4.0 * a * c))};
  const std::array<float64_t, 4U> w2{(b - root) / (2.0 * a), (b + root) / (2.0 * a),
                                     ((k_s * k_t) / (k_s + k_t)) / mass, (k_s + k_t) / m_u};
  std::array<float64_t, 4U> hz{};
  for (std::size_t i{0U}; i < hz.size(); ++i) {
    hz.at(i) = std::sqrt(w2.at(i)) / (2.0 * pi);
  }
  return hz;
}

[[nodiscard]] inline float64_t body_gain(const float64_t mass, const float64_t k_s, const float64_t c_s,
                                  const float64_t w) {
  const std::complex<float64_t> s{0.0, w};
  const std::complex<float64_t> b{(c_s * s) + k_s};
  const std::complex<float64_t> d{(((mass * (s * s)) + b) * (((m_u * (s * s)) + b) + k_t)) - (b * b)};
  return std::abs(((s * s) * (k_t * b)) / d);
}

// k += gain * v * v^T
inline void add_outer(Matrix& k, const Row& v, const float64_t gain) {
  for (std::size_t r{0U}; r < dof; ++r) {
    for (std::size_t c{0U}; c < dof; ++c) {
      k.at(r).at(c) += gain * v.at(r) * v.at(c);
    }
  }
}

[[nodiscard]] inline Matrix stiffness(const float64_t arb) {
  constexpr std::array<Row, 4U> j{{{1.0, -l_f, t_f / 2.0, -1.0, 0.0, 0.0, 0.0},
                                   {1.0, -l_f, -t_f / 2.0, 0.0, -1.0, 0.0, 0.0},
                                   {1.0, l_r, t_r / 2.0, 0.0, 0.0, -1.0, 0.0},
                                   {1.0, l_r, -t_r / 2.0, 0.0, 0.0, 0.0, -1.0}}};
  Row a_f{};
  Row a_r{};
  for (std::size_t c{0U}; c < dof; ++c) {
    a_f.at(c) = (j.at(0U).at(c) - j.at(1U).at(c)) / t_f;
    a_r.at(c) = (j.at(2U).at(c) - j.at(3U).at(c)) / t_r;
  }
  Matrix k{};
  for (std::size_t i{0U}; i < j.size(); ++i) {
    add_outer(k, j.at(i), (i < 2U) ? k_sf : k_sr);
    k.at(i + 3U).at(i + 3U) += k_t;
  }
  add_outer(k, a_f, arb * arb_f);
  add_outer(k, a_r, arb * arb_r);
  return k;
}

// 대칭 행렬의 고유값: Jacobi 회전을 정해진 횟수만큼 반복한다.
[[nodiscard]] inline Row eigenvalues(const Matrix& input) {
  constexpr std::int32_t sweeps{12};
  Matrix a{input};
  for (std::int32_t n{0}; n < sweeps; ++n) {
    for (std::size_t p{0U}; p < (dof - 1U); ++p) {
      for (std::size_t q{p + 1U}; q < dof; ++q) {
        const float64_t angle{
            0.5 * std::atan2(2.0 * a.at(p).at(q), a.at(q).at(q) - a.at(p).at(p))};
        const float64_t c{std::cos(angle)};
        const float64_t s{std::sin(angle)};
        for (Row& row : a) {
          const float64_t x{row.at(p)};
          const float64_t y{row.at(q)};
          row.at(p) = (c * x) - (s * y);
          row.at(q) = (s * x) + (c * y);
        }
        for (std::size_t i{0U}; i < dof; ++i) {
          const float64_t x{a.at(p).at(i)};
          const float64_t y{a.at(q).at(i)};
          a.at(p).at(i) = (c * x) - (s * y);
          a.at(q).at(i) = (s * x) + (c * y);
        }
      }
    }
  }
  Row value{};
  for (std::size_t i{0U}; i < dof; ++i) {
    value.at(i) = a.at(i).at(i);
  }
  std::sort(value.begin(), value.end());
  return value;
}

[[nodiscard]] inline FullModes full_modes(const float64_t arb) {
  constexpr Row mass{m_s, i_ys, i_xs, m_u, m_u, m_u, m_u};
  // 상하 1, pitch 0.1, roll 0.2로 노면·바퀴·차체를 한 평면처럼 함께 움직인다.
  constexpr Row plane{1.0,
                      0.1,
                      0.2,
                      (1.0 - (0.1 * l_f)) + (0.1 * t_f),
                      (1.0 - (0.1 * l_f)) - (0.1 * t_f),
                      (1.0 + (0.1 * l_r)) + (0.1 * t_r),
                      (1.0 + (0.1 * l_r)) - (0.1 * t_r)};
  Matrix k{stiffness(arb)};
  FullModes out{};
  for (std::size_t r{0U}; r < dof; ++r) {
    float64_t force{(r < 3U) ? 0.0 : (-k_t * plane.at(r))};
    for (std::size_t c{0U}; c < dof; ++c) {
      force += k.at(r).at(c) * plane.at(c);
    }
    out.residual = std::max(out.residual, std::abs(force));
    for (std::size_t c{0U}; c < dof; ++c) {
      k.at(r).at(c) /= std::sqrt(mass.at(r) * mass.at(c));
    }
  }
  out.hz = eigenvalues(k);
  for (float64_t& value : out.hz) {
    value = std::sqrt(value) / (2.0 * pi);
  }
  return out;
}

}  // namespace ride

int main() {
  std::int32_t status{0};
  try {
    constexpr ride::float64_t m_q{(ride::m_s * ride::l_r) / (2.0 * (ride::l_f + ride::l_r))};
    std::cout << std::fixed << std::setprecision(2) << "quarter:";
    const char* separator{" "};
    for (const ride::float64_t hz : ride::quarter_modes(m_q, ride::k_sf)) {
      std::cout << separator << hz;
      separator = ", ";
    }
    std::cout << " Hz\n" << std::setprecision(1);
    const ride::float64_t w{std::sqrt(ride::k_t / ride::m_u)};
    constexpr std::array<ride::float64_t, 3U> scales{0.5, 1.0, 2.0};
    for (const ride::float64_t scale : scales) {
      std::cout << "c_s x " << scale << ": "
                << ride::body_gain(m_q, ride::k_sf, scale * ride::c_sf, w) << " 1/s^2\n";
    }
    std::cout << "k_t/m_s = " << (ride::k_t / m_q) << " 1/s^2 at " << std::setprecision(2)
              << (w / (2.0 * ride::pi)) << " Hz\n"
              << std::setprecision(0) << "best c_s = "
              << (ride::k_sf * std::sqrt((m_q + ride::m_u) / ride::k_t)) << " N s/m\n"
              << std::setprecision(3) << "I_ys/(m_s l_f l_r) = "
              << (ride::i_ys / (ride::m_s * ride::l_f * ride::l_r)) << '\n';
    constexpr std::array<ride::float64_t, 2U> arbs{0.0, 1.0};
    for (const ride::float64_t arb : arbs) {
      const ride::FullModes modes{ride::full_modes(arb)};
      std::cout << std::setprecision(0) << "arb x " << arb << ':' << std::setprecision(2);
      separator = " ";
      for (const ride::float64_t hz : modes.hz) {
        std::cout << separator << hz;
        separator = ", ";
      }
      std::cout << " Hz, residual " << std::setprecision(3) << modes.residual << '\n';
    }
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

C++ 코드는 MISRA C++:2023을 참고해 썼고 외부 라이브러리 없이 Jacobi 회전으로 고유값을 구한다. 출력은 Python과 같다.

```text
quarter: 1.42, 12.06, 1.42, 12.05 Hz
c_s x 0.5: 594.2 1/s^2
c_s x 1.0: 594.2 1/s^2
c_s x 2.0: 594.2 1/s^2
k_t/m_s = 594.2 1/s^2 at 11.21 Hz
best c_s = 1061 N s/m
I_ys/(m_s l_f l_r) = 0.986
arb x 0: 1.42, 1.44, 2.11, 11.90, 11.90, 12.06, 12.06 Hz, residual 0.000
arb x 1: 1.42, 1.44, 2.30, 11.90, 11.99, 12.06, 12.31 Hz, residual 0.000
```

근사식은 차체 1.42 Hz, wheel hop 12.05 Hz로 정확한 해와 0.02 Hz 안에서 같다. 댐퍼를 0.5배와 2배로 바꿔도 11.21 Hz의 가속도 비는 594.2 1/s²로 고정됐다. 백색 속도 입력에서 가속도를 가장 작게 하는 감쇠는 1061 N s/m로, 공개된 앞 댐퍼 값 1786 N s/m보다 작다. 현가 변위의 분산은 감쇠에 반비례하므로, 스트로크까지 줄이려면 가속도만 보고 정한 값보다 큰 감쇠가 필요하다.

Full car에서 안티롤바를 제외하면 roll 모드가 2.30 Hz에서 2.11 Hz로, 좌우 바퀴가 반대로 움직이는 두 모드가 12.31, 11.99 Hz에서 12.06, 11.90 Hz로 내려간다. 상하와 pitch가 만드는 나머지 네 모드는 그대로다. 마지막 잔차는 노면, 바퀴, 차체를 한 평면처럼 함께 올리고 기울였을 때 남는 힘과 모멘트다. 스프링, 안티롤바, 타이어가 늘어나지 않으므로 0이어야 하고, $$\mathbf J$$의 pitch나 roll 부호가 틀리면 0이 되지 않는다.

## 6. 시험 결과와 유효 범위

### 6.1 Four-post 시험

Thite 등은 승용차의 뒤쪽 한 모서리를 단단한 틀에 고정해 시험대에 얹고, 최대 50 Hz까지 바퀴 허브의 전달률을 측정했다. 차체 쪽을 고정했으므로 wheel hop을 보는 시험이다. 저자들은 댐퍼 위쪽의 고무 마운트(top mount)를 댐퍼와 직렬인 스프링으로 넣은 모델을 썼고 시험과 잘 맞았다. 댐퍼를 키울수록 wheel hop 공진 주파수가 올라갔고, 감쇠비는 최댓값을 지난 뒤 다시 줄었다. 2.1절의 식처럼 스프링과 댐퍼를 병렬로만 연결하고 차체를 고정하면 감쇠비가 댐퍼에 비례해 계속 커지므로, 직렬 스프링이 없는 모델로는 이 결과를 설명할 수 없다.

Bennett의 학위 논문은 2007년형 Honda Civic을 four-post 시험대에 올려 full car 7DoF 모델의 파라미터를 추정했다. 이 모델도 댐퍼에 top mount를 직렬로 넣었다.

| 파라미터 | 앞 | 뒤 |
| :---: | :---: | :---: |
| Unsprung mass(바퀴당) | 38.47 kg | 38.1 kg |
| 스프링 | 51.7 N/mm | 22.89 N/mm |
| 댐퍼 | 3.662 N s/mm | 2.452 N s/mm |
| Top mount | 1059 N/mm | 1857 N/mm |
| 타이어 수직 강성 | 248 N/mm | 226 N/mm |

_표 3. 16인치 바퀴를 단 Honda Civic의 추정값(Bennett의 표 6-4, set-up 1). Sprung mass는 1150 kg, pitch와 roll 관성은 1612, 330 kg m²다._

17인치 바퀴로 바꾸면 추정값은 앞 unsprung mass가 42.7 kg, 앞 타이어 강성이 314 N/mm로 늘었다. 16인치 바퀴에서 시험과 모델의 응답을 비교한 결과는 다음과 같다.

- 뒤쪽은 차체 가속도의 저주파 응답과 바퀴 허브 가속도가 잘 맞았다. 높은 주파수에서는 모델에 없는 차체 진동 때문에 어긋났다.
- 앞쪽 차체 모드(1.7 Hz)에서는 현가 동강성의 위상이 실측 약 54°, 모델 37°였다. 실제 감쇠가 모델보다 컸다. 논문은 현가 스트로크가 짧아 범프 스토퍼에 자주 닿는 점을 가능한 원인으로 들었다. 1~4 Hz 자료만으로 다시 맞춘 앞 스프링은 32.6 N/mm, 댐퍼는 4.708 N s/mm, top mount는 384.5 N/mm였고, 이 값을 넣자 앞 차체 가속도의 일치가 크게 좋아졌다.
- Pitch는 다시 맞춘 값으로 대체로 맞았고 높은 주파수에서 차이가 났다.
- Roll은 다시 맞춘 값으로도 차이가 컸다. 바퀴가 구르지 않는 시험대에서는 타이어의 횡변형과 패드 마찰이 roll 응답에 섞인다.

같은 차에서도 어느 주파수 구간에 맞추느냐에 따라 앞 스프링 추정값이 51.7에서 32.6 N/mm로 바뀐다. 파라미터를 인용할 때는 추정에 쓴 주파수 구간과 진폭을 함께 확인해야 한다.

### 6.2 유효 범위와 한계

- 현가 변위의 실효값이 스토퍼까지 남은 거리의 1/3을 넘거나 동적 하중의 실효값이 정하중의 1/3을 넘으면, 정규분포의 3배 범위에서 스토퍼 접촉이나 바퀴 들림이 섞이기 시작한다.
- 실제 댐퍼는 압축과 인장의 특성이 다르고 속도에 따라 기울기가 바뀐다. 과속방지턱처럼 큰 입력에는 이 모델의 감쇠를 그대로 쓸 수 없다.
- 점 접촉으로 둔 타이어는 접지 길이보다 짧은 파장의 요철을 실제보다 크게 전달한다. ISO 8608은 이 효과를 들어 일반 도로 측정의 공간 주파수 상한으로 10 cycle/m를 권한다.
- 가속도의 실효값을 승차감 지표로 쓰려면 ISO 2631-1의 주파수 가중을 먼저 적용한다.
- 선회나 제동 중의 요철은 다루지 못한다. 이런 상황에는 14DoF 모델 ([14DoF 차량 모델의 구성과 운동방정식]({% post_url 2026-12-26-vdyn-10-14dof %}))을, 평탄한 노면의 roll 과도 응답에는 8DoF 모델 ([Roll을 포함한 8DoF 차량 모델]({% post_url 2026-12-26-vdyn-07-8dof %}))을 쓴다.

## 정리

- 고유진동수와 댐퍼 절충은 quarter car, 앞뒤 시간차와 pitch는 half car, 좌우가 다른 노면과 안티롤바는 full car로 본다.
- Quarter car의 두 불변점은 스프링과 댐퍼에 무관하므로 구현 검산에 쓴다.
- Full car의 행렬은 $$z_i=z-x_i\theta+y_i\phi$$에서 만든 $$\mathbf J$$로 조립한다. 좌우가 대칭이면 half car의 네 모드가 그대로 들어 있다.
- Four-post 시험에서 pitch와 상하는 대체로 맞고 roll은 어긋났다. 스프링과 댐퍼의 추정값은 추정에 쓴 주파수 구간에 따라 달라졌다.
- 노면에 지배적인 파장이 있으면 $$f=nV$$로 wheel hop과 겹치는 속도를 구한다.

## 참고 자료

- A. N. Thite 외, "Experimentally validated dynamic results of a relaxation-type quarter car suspension with an adjustable damper," *Journal of Low Frequency Noise, Vibration and Active Control*, 36(2), 148–159, 2017. [doi:10.1177/0263092317711989](https://doi.org/10.1177/0263092317711989), [공개본](https://radar.brookes.ac.uk/radar/items/83afa3c4-6b65-4d2e-bf2f-d79717dfbeb1/1/)
- L. J. Bennett, "Ride and Handling Assessment of Vehicles Using Four-Post Rig Testing and Simulation," PhD thesis, Oxford Brookes University, 2012. [공개본](https://radar.brookes.ac.uk/radar/items/7fc3dce7-8da4-4362-a5dc-df16a19c1683/1/)
- V. Žuraulis 외, "Variability of Gravel Pavement Roughness: An Analysis of the Impact on Vehicle Dynamic Response and Driving Comfort," *Applied Sciences*, 11(16), 7582, 2021. [doi:10.3390/app11167582](https://doi.org/10.3390/app11167582)
- ISO 8608:1995, *Mechanical vibration — Road surface profiles — Reporting of measured data*. [공개된 미리보기](https://cdn.standards.iteh.ai/samples/15913/fbb1e4873dcb496981fc00f750e59125/ISO-8608-1995.pdf)
- M. Althoff, G. Würsching, *CommonRoad: Vehicle Models*. [문서와 파라미터](https://github.com/dawsonc/commonroad-vehicle-models)
- CommonRoad vehicle models 3.0.2, `parameters_vehicle2.yaml`. [배포 페이지](https://pypi.org/project/commonroad-vehicle-models/)

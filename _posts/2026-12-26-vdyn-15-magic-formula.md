---
title: "Magic Formula 타이어 모델의 식과 계수"
title_only: true
description: "Magic Formula의 기본식과 B, C, D, E 계수의 의미, 정점과 극한의 유도, 하중·camber·combined slip 식, 판과 단위의 차이, .tir 파일, 시험 데이터에 맞추는 방법과 Python·C++ 구현."
date: 2026-12-26 20:30:00 +0900
categories: [차량 동역학, 타이어 모델]
tags: [magic-formula, pacejka, pac2002, tire-model, combined-slip, tir-file, curve-fitting]
series: vdyn
series_order: 15
math: true
---

> **이 글의 내용**
>
> - **목적**: Magic Formula의 식과 계수가 곡선에 미치는 영향, 계수를 정하고 구현하는 방법을 설명한다.
> - **대상**: 타이어 계수 파일(.tir)을 읽어 힘을 계산하거나 시험 데이터에 계수를 맞추는 차량 제어 개발자
> - **다루는 내용**
>   1. **사용 조건과 권장 판**: 필요한 데이터와 고를 판
>   2. **기본식과 계수**: B, C, D, E의 역할과 정점, 극한의 유도
>   3. **힘과 모멘트**: 하중과 camber를 넣은 종력, 횡력, 복원 모멘트와 combined slip
>   4. **판과 계수 파일**: 판마다 다른 단위와 부호, .tir 파일의 항목
>   5. **시험 데이터에 맞추기**: 초깃값, 최소제곱, 데이터로 정해지지 않는 계수
>   6. **구현과 적용 범위**: 계산 코드와 검산, 적용할 수 없는 조건
> - **기준 자료**: MF-Tyre 6.1 식(Besselink 등, 2010), PAC2002 형식의 공개 계수 파일, 자전거 타이어 시험 데이터(Dell'Orto 등, 2023)
{: .prompt-summary }

Magic Formula는 타이어 시험에서 얻은 slip과 힘의 곡선을 사인과 아크탄젠트로 나타낸 경험식이다. 식 자체는 짧지만 계수 이름, 단위, 부호가 판마다 달라, 계수 파일의 값을 다른 판의 식에 넣으면 곡선 모양은 비슷해도 값이 틀린 힘이 나온다.

## 1. 사용 조건과 권장 판

**정점을 지난 slip까지 시험한 데이터나 그 데이터로 만든 .tir 파일이 있을 때 쓴다. .tir 파일이 있으면 파일에 적힌 판의 식을 그대로 구현하고, 계수를 새로 맞출 때는 MF-Tyre 6.1 식을 쓴다.** 6.1은 식 전체가 논문으로 공개되어 있다. 공기압을 바꾼 시험이 없으면 공기압 계수를 0으로 두면 된다.

| 가진 데이터 | 권장 | 이유 |
| --- | :---: | --- |
| .tir 파일 | 파일에 적힌 판의 식 | 계수는 그 식에 맞춘 값이라 다른 식에 넣으면 힘이 달라진다 |
| 하중, slip, camber를 바꾼 시험 데이터 | MF-Tyre 6.1 | 식이 공개되어 있고 camber stiffness가 독립된 계수다 |
| 정점에 이르지 않은 시험 데이터 | 시험 범위 안에서만 MF, 그 밖은 brush | C, D, E를 정할 수 없다(5.3절) |
| Cornering stiffness와 마찰계수 | Brush | 형상 계수 C, E의 근거가 없다 |
| 정지 부근이나 빠른 slip 변화가 중요 | MF에 과도 모델을 추가 | MF는 정상상태의 힘이다(6.4절) |

_표 1. 가진 데이터에 따른 권장 모델과 판._

Brush 모델의 유도와 relaxation length는 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %})에서 다룬다.

## 2. 기본식과 계수

### 2.1 기본식

모든 판이 같은 기본식을 쓴다. $$X$$는 slip angle 또는 slip ratio, $$Y$$는 횡력 또는 종력이다.

$$
\begin{aligned}
y(x) &= D\sin(C\arctan\Phi)\\
\Phi &= Bx-E\,(Bx-\arctan Bx)\\
x &= X+S_H\\
Y(X) &= y(x)+S_V
\end{aligned}
$$

![Magic Formula 곡선과 계수](/assets/img/vdyn-15-magic-formula/base-curve.svg){: width="680" }
_그림 1. 기본식의 곡선과 계수. 형상을 보이기 위해 offset을 크게 그렸다._

| 기호 | 이름 | 곡선에서의 의미 |
| :---: | :---: | --- |
| $$D$$ | Peak factor | 정점의 높이. $$\mu F_z$$에 해당한다 |
| $$C$$ | Shape factor | 큰 slip에서의 극한. $$C>1$$이어야 정점이 생긴다 |
| $$B$$ | Stiffness factor | 가로축의 배율. 단위는 slip의 역수다 |
| $$E$$ | Curvature factor | 정점 부근의 모양과 정점의 위치. $$E\le1$$이어야 한다 |
| $$BCD$$ | Slip stiffness | 원점의 기울기. 횡력이면 cornering stiffness다 |
| $$S_H$$, $$S_V$$ | Horizontal, vertical shift | Ply steer, conicity, camber가 만드는 offset |

_표 2. 기본식의 계수._

원점 기울기는 $$x\to0$$에서 $$\Phi\approx Bx$$, $$y\approx DC\,Bx$$이므로 $$BCD$$다. 실제 계수 파일은 $$B$$를 싣지 않고 기울기 $$K$$를 실은 뒤 $$B=K/(CD)$$로 계산한다. 그래서 $$C$$나 $$D$$를 바꿔도 cornering stiffness는 그대로다.

### 2.2 정점의 위치

$$C>1$$, $$E<1$$일 때 $$\Phi$$는 $$x$$에 대해 단조 증가한다.

$$
\frac{d\Phi}{dx}=B\left(1-E\,\frac{B^2x^2}{1+B^2x^2}\right)>0
$$

따라서 $$y$$는 사인의 인자가 $$\pi/2$$가 되는 곳에서 한 번 최대가 된다. 정점의 slip을 $$x_m$$이라 하면

$$
\begin{aligned}
C\arctan\Phi(x_m) &= \frac{\pi}{2}\\
\Phi(x_m) &= \tan\frac{\pi}{2C}
\end{aligned}
$$

이고, 이를 $$E$$에 대해 풀면 측정한 정점의 위치에서 $$E$$를 구하는 식이 된다.

$$
E=\frac{Bx_m-\tan\dfrac{\pi}{2C}}{Bx_m-\arctan Bx_m}
$$

$$C$$와 $$E$$를 고정하면 $$Bx_m$$은 상수다. $$B=K/(CD)$$이므로 $$K$$가 같을 때 정점의 slip은 $$D$$에 비례한다. 마찰계수가 절반이면 정점의 slip도 절반이 된다.

### 2.3 큰 slip의 극한

$$E<1$$이면 $$x\to\infty$$에서 $$\Phi\to\infty$$이므로 힘은 다음 값에 다가간다.

$$
y_a=D\sin\frac{\pi C}{2}
$$

$$1<C<2$$일 때 정점 이후의 값 $$y_a$$를 알면 $$C$$를 구할 수 있다.

$$
C=2-\frac{2}{\pi}\arcsin\frac{y_a}{D}
$$

$$E=1$$이면 $$\Phi$$가 $$\pi/2$$에서 멈춰 극한이 달라진다. $$E>1$$이면 $$\Phi$$가 다시 줄어 큰 slip에서 힘의 부호까지 바뀐다. $$E$$를 하중의 함수로 계산하는 판에서는 계산한 뒤 1을 넘지 않게 제한한다.

### 2.4 계수별 변화

![계수를 하나씩 바꾼 곡선](/assets/img/vdyn-15-magic-formula/coefficients.svg){: width="760" }
_그림 2. 계수를 하나씩 바꾼 곡선. 기준은 3장의 공개 계수에서 기준 하중일 때의 $$B=12.4$$ 1/rad, $$C=1.35$$, $$D/F_z=1.05$$, $$E=-0.007$$이고 offset은 제외했다. 점은 정점이다. C의 그림은 $$BCD$$가 같도록 $$B$$를 함께 바꾸었다._

- $$B$$를 두 배로 하면 정점의 slip angle이 절반이 되고 원점 기울기는 두 배가 된다.
- $$C=1$$이면 정점 없이 $$D$$에 다가간다. $$C=1.35$$의 극한은 $$0.85D$$, $$C=1.65$$의 극한은 $$0.52D$$다.
- $$D$$만 줄이면 기울기도 함께 준다. $$K$$를 고정하고 마찰계수만 바꾸려면 $$B$$를 다시 계산한다.
- $$E$$를 0에서 $$-2$$로 낮추면 정점이 10.7°에서 6.5°로 당겨지고, 0.8로 높이면 27.6°로 밀린다. 높이와 극한은 같다.

작은 slip에서 식을 전개하면 네 계수가 두 조합으로만 나타난다.

$$
\frac{y}{BCD\,x}\approx1-\frac{C^2+2+2E}{6}\,(Bx)^2
$$

첫 조합은 기울기 $$BCD$$, 둘째는 $$B^2(C^2+2+2E)$$다. 시험이 이 구간에서 끝나면 $$B$$, $$C$$, $$D$$, $$E$$를 각각 정할 수 없다.

## 3. 힘과 모멘트

하중이 바뀌면 $$B$$, $$D$$, $$E$$도 바뀐다. MF-Tyre 5.2, PAC2002, 6.1은 이 변화를 기준 하중 $$F_{z0}$$로 정규화한 다항식과 $$p$$, $$q$$, $$r$$ 계수로 나타낸다. 이 장의 식에서는 scale factor $$\lambda$$를 1로 두고 공기압 항을 생략했다.

$$
df_z=\frac{F_z-F_{z0}}{F_{z0}}
$$

계산에 쓴 계수는 Project Chrono의 `Sedan_Pac02Tire.tir`(245/40 R18, $$F_{z0}=4850$$ N, $$R_0=0.344$$ m)에 실린 값이다. 이 파일에 없는 combined slip의 $$r$$ 계수는 순수 slip 계수가 같은 CommonRoad vehicle models 3.0.2에서 가져왔다. 이 장의 그림과 수치는 모두 이 계수로 계산한 값이며 측정값이 아니다.

### 3.1 Slip과 부호

.tir 파일을 쓰는 판은 slip을 접지점의 미끄럼 속도 $$V_{sx}$$, $$V_{sy}$$로 정의한다.

$$
\kappa=-\frac{V_{sx}}{\lvert V_x\rvert},\qquad \tan\alpha'=\frac{V_{sy}}{\lvert V_x\rvert}
$$

| 항목 | .tir 파일의 식 | [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %})의 식 |
| :---: | :---: | :---: |
| Slip angle | $$\alpha'$$ | $$\alpha=-\alpha'$$ |
| 좌선회 중의 slip angle | 음 | 양 |
| Cornering stiffness의 부호 | $$K_{y\alpha}<0$$ | $$C_\alpha=-K_{y\alpha}>0$$ |
| 구동 slip의 분모 | $$\lvert V_x\rvert$$ | $$\lvert V_x\rvert$$와 바퀴 둘레 속도 중 큰 값 |
| 구동 slip의 환산 | $$\kappa_{\text{MF}}=\kappa/(1-\kappa)$$ | $$\kappa$$ |

_표 3. Slip과 부호의 대응. 횡력은 두 경우 모두 좌측이 양이다._

제어기의 부호를 바꾸지 말고 타이어 함수의 입구에서 $$\alpha'=-\alpha$$로 한 번만 변환한다. 계수의 부호를 바꾸는 방법은 $$E_y$$, offset, 복원 모멘트의 계수까지 모두 고쳐야 해 오류가 나기 쉽다.

### 3.2 횡력

횡력의 계수는 PAC2002 계열에서 다음과 같이 계산한다. $$\gamma$$는 camber다.

$$
\begin{aligned}
C_y &= p_{Cy1}\\
\mu_y &= (p_{Dy1}+p_{Dy2}\,df_z)\\
&\quad\times(1-p_{Dy3}\gamma^2)\\
D_y &= \mu_yF_z\\
K_{y\alpha} &= p_{Ky1}F_{z0}\\
&\quad\times\sin\!\left(2\arctan\frac{F_z}{p_{Ky2}F_{z0}}\right)\\
&\quad\times(1-p_{Ky3}\lvert\gamma\rvert)\\
B_y &= K_{y\alpha}/(C_yD_y)
\end{aligned}
$$

$$
\begin{aligned}
E_y &= (p_{Ey1}+p_{Ey2}\,df_z)\\
&\quad\times[1-(p_{Ey3}+p_{Ey4}\gamma)\\
&\qquad\ \times\operatorname{sgn}(\alpha'+S_{Hy})]\\
S_{Hy} &= p_{Hy1}+p_{Hy2}\,df_z+p_{Hy3}\gamma\\
S_{Vy} &= F_z\,[p_{Vy1}+p_{Vy2}\,df_z\\
&\quad+(p_{Vy3}+p_{Vy4}\,df_z)\gamma]
\end{aligned}
$$

$$p_{Ky1}$$은 cornering stiffness의 최댓값을 $$F_{z0}$$로 나눈 값이고, 그 최댓값은 하중 $$p_{Ky2}F_{z0}$$에서 나온다. 기준 하중에서의 값이 아니다. 예의 계수로는 $$\lvert p_{Ky1}\rvert=21.92$$이지만 기준 하중에서 $$C_\alpha/F_z$$는 17.53이다.

![하중별 횡력, cornering stiffness, 최대 마찰계수](/assets/img/vdyn-15-magic-formula/load.svg){: width="800" }
_그림 3. 하중에 따른 횡력, cornering stiffness, 최대 마찰계수. 공개 계수로 계산한 값이다._

| $$F_z$$ [N] | $$\mu_y$$ | $$C_\alpha/F_z$$ [1/rad] | 최대 $$F_y/F_z$$ | 정점의 $$-\alpha'$$ |
| :---: | :---: | :---: | :---: | :---: |
| 2000 | 1.155 | 21.01 | 1.198 | 10.2° |
| 4850 | 1.049 | 17.53 | 1.086 | 11.3° |
| 7000 | 0.969 | 14.41 | 1.002 | 12.8° |
| 9000 | 0.895 | 11.78 | 0.923 | 14.6° |

_표 4. 하중에 따른 횡력 특성(계산값). 최대 $$F_y/F_z$$가 $$\mu_y$$보다 큰 것은 $$S_{Vy}$$ 때문이다._

하중을 2000 N에서 9000 N으로 늘리면 최대 마찰계수는 23 %, 하중당 cornering stiffness는 44 % 줄어든다. 좌우 load transfer가 축의 횡력을 줄이는 것은 이 두 감소 때문이다.

Camber는 $$S_{Hy}$$와 $$S_{Vy}$$로 곡선을 옮긴다. 기준 하중에서 $$\alpha'=0$$일 때 횡력은 camber 0°에서 −46 N, 4°에서 −344 N, −4°에서 251 N이다. Camber가 0일 때 남는 −46 N은 ply steer와 conicity에 해당하는 offset이다. 좌우 대칭인 차량 모델이 직진하지 않으면 이 offset이 원인일 수 있으며, 제어 검증용 모델에서는 $$p_{Hy1}$$, $$p_{Hy2}$$, $$p_{Vy1}$$, $$p_{Vy2}$$를 0으로 둔다.

### 3.3 종력

$$
\begin{aligned}
C_x &= p_{Cx1}\\
\mu_x &= (p_{Dx1}+p_{Dx2}\,df_z)\\
&\quad\times(1-p_{Dx3}\gamma^2)\\
D_x &= \mu_xF_z\\
K_{x\kappa} &= F_z\,(p_{Kx1}+p_{Kx2}\,df_z)\\
&\quad\times\exp(p_{Kx3}\,df_z)\\
B_x &= K_{x\kappa}/(C_xD_x)\\
E_x &= (p_{Ex1}+p_{Ex2}\,df_z+p_{Ex3}\,df_z^2)\\
&\quad\times[1-p_{Ex4}\operatorname{sgn}(\kappa+S_{Hx})]\\
S_{Hx} &= p_{Hx1}+p_{Hx2}\,df_z\\
S_{Vx} &= F_z\,(p_{Vx1}+p_{Vx2}\,df_z)
\end{aligned}
$$

종 slip stiffness $$K_{x\kappa}$$는 cornering stiffness와 달리 최댓값이 없는 꼴이고, 예의 계수로는 2000~9000 N에서 하중당 값이 19.4에서 27.3으로 커진다. $$C_x=1.64$$는 $$C_y=1.35$$보다 커서 정점 뒤의 감소가 뚜렷하다. 기준 하중에서 제동력의 정점은 $$\kappa=-0.15$$이고, 바퀴가 잠긴 $$\kappa=-1$$에서는 $$D_x$$의 72 %로 준다. ABS는 slip을 정점 부근에 유지해 이 차이만큼 제동력을 더 쓴다.

### 3.4 복원 모멘트

횡력의 합력은 접지 중심보다 뒤에 작용한다. 이 거리가 pneumatic trail $$t$$이고, 횡력과 곱하면 바퀴를 진행 방향으로 되돌리는 모멘트가 된다. Trail은 원점에서 최대이고 slip이 커지면 줄어드므로 사인 대신 코사인을 쓴다.

$$
\begin{aligned}
M_z &= -t\,F_y+M_{zr}\\
\alpha_t &= \alpha'+S_{Ht}\\
\Phi_t &= B_t\alpha_t-E_t\,(B_t\alpha_t\\
&\quad-\arctan B_t\alpha_t)\\
t &= D_t\cos(C_t\arctan\Phi_t)\cos\alpha'\\
M_{zr} &= D_r\cos(\arctan B_r\alpha_r)\cos\alpha'
\end{aligned}
$$

$$M_{zr}$$은 횡력이 0일 때 남는 residual torque이고, $$\alpha_r=\alpha'+S_{Hy}+S_{Vy}/K_{y\alpha}$$다. Camber가 0일 때 나머지 계수는 다음과 같다.

$$
\begin{aligned}
B_t &= q_{Bz1}+q_{Bz2}\,df_z+q_{Bz3}\,df_z^2\\
C_t &= q_{Cz1}\\
D_t &= F_z\frac{R_0}{F_{z0}}\,(q_{Dz1}+q_{Dz2}\,df_z)\\
E_t &= (q_{Ez1}+q_{Ez2}\,df_z+q_{Ez3}\,df_z^2)\\
&\quad\times\left[1+\frac{2q_{Ez4}}{\pi}\arctan(B_tC_t\alpha_t)\right]\\
S_{Ht} &= q_{Hz1}+q_{Hz2}\,df_z\\
B_r &= q_{Bz9}+q_{Bz10}B_yC_y\\
D_r &= F_zR_0\,(q_{Dz6}+q_{Dz7}\,df_z)
\end{aligned}
$$

![횡력, pneumatic trail, 복원 모멘트](/assets/img/vdyn-15-magic-formula/trail.svg){: width="800" }
_그림 4. 기준 하중에서의 횡력, pneumatic trail, 복원 모멘트. 공개 계수로 계산한 값이다._

기준 하중에서 trail은 원점에서 32 mm이고, 복원 모멘트의 크기는 slip angle 약 3°에서 최대다. 횡력의 정점은 10~11°이므로 조향 토크는 횡력이 포화되기 전에 먼저 줄어든다. 조향 토크로 마찰 한계를 추정하는 방법은 이 순서를 이용한다. 실제 핸들 토크에는 기계적 trail과 조향계의 마찰이 더해진다.

### 3.5 Combined slip

제동과 선회가 겹치면 순수 slip의 힘에 가중 함수 $$G$$를 곱한다.

$$
\begin{aligned}
F_x &= G_{x\alpha}(\alpha',\kappa)\,F_{x0}(\kappa)\\
F_y &= G_{y\kappa}(\kappa,\alpha')\,F_{y0}(\alpha')+S_{Vy\kappa}
\end{aligned}
$$

$$G$$도 코사인 꼴이고, 다른 방향의 slip이 0이면 1이 되도록 정규화한다. $$G_{y\kappa}$$는 다음과 같다.

$$
\begin{aligned}
\Psi(z) &= C\arctan[Bz\\
&\quad-E\,(Bz-\arctan Bz)]\\
G_{y\kappa} &= \frac{\cos\Psi(\kappa+S_{Hy\kappa})}{\cos\Psi(S_{Hy\kappa})}\\
B &= r_{By1}\cos\{\arctan[\\
&\qquad r_{By2}(\alpha'-r_{By3})]\}\\
C &= r_{Cy1}\\
E &= r_{Ey1}+r_{Ey2}\,df_z\\
S_{Hy\kappa} &= r_{Hy1}+r_{Hy2}\,df_z
\end{aligned}
$$

$$G_{x\alpha}$$는 $$\kappa$$와 $$\alpha'$$의 자리를 바꾼 같은 꼴이며 $$B=r_{Bx1}\cos\{\arctan(r_{Bx2}\kappa)\}$$, $$S_{Hx\alpha}=r_{Hx1}$$이다. $$S_{Vy\kappa}$$는 제동과 구동이 만드는 횡방향 offset이다.

$$
\begin{aligned}
S_{Vy\kappa} &= D_{Vy\kappa}\sin[r_{Vy5}\\
&\quad\times\arctan(r_{Vy6}\kappa)]\\
D_{Vy\kappa} &= \mu_yF_z\,(r_{Vy1}+r_{Vy2}\,df_z\\
&\quad+r_{Vy3}\gamma)\\
&\quad\times\cos[\arctan(r_{Vy4}\alpha')]
\end{aligned}
$$

![Combined slip의 힘과 가중 함수](/assets/img/vdyn-15-magic-formula/combined.svg){: width="780" }
_그림 5. 기준 하중에서 slip angle을 고정하고 종 slip을 바꾼 힘의 궤적과 가중 함수. 점선은 반축이 $$D_x$$, $$D_y$$인 타원이다. 공개 계수로 계산한 값이다._

가중 함수는 시험값에 맞춘 곡선이므로 마찰원을 조건으로 갖지 않는다. 예의 계수로 $$\lvert\alpha'\rvert\le20°$$, $$\lvert\kappa\rvert\le1$$을 계산하면 $$(F_x/D_x)^2+(F_y/D_y)^2$$의 제곱근은 최대 1.08이다. Offset의 영향도 들어 있는 값이다. 이 비가 1을 크게 넘으면 $$r$$ 계수나 slip의 부호를 확인한다.

$$r$$ 계수가 없는 파일은 combined slip을 계산할 수 없다. 이때는 순수 slip의 힘을 마찰 타원 안으로 줄이는 근사를 쓰며, 휠 회전을 풀지 않는 모델의 처리는 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %}) 4.1절에서 다룬다.

Combined slip의 복원 모멘트는 $$\alpha_t$$와 $$\alpha_r$$를 종 slip이 포함된 등가 slip angle로 바꾸고, 종력의 작용선이 어긋난 거리 $$s$$로 생기는 $$sF_x$$를 더해 계산한다. $$F_y$$ 자리에는 $$S_{Vy\kappa}$$를 제외한 횡력을 넣는다.

$$
\begin{aligned}
\tau &= \sqrt{\tan^2\alpha_t+\left(\frac{K_{x\kappa}}{K_{y\alpha}}\right)^2\!\kappa^2}\\
\alpha_{t,eq} &= \operatorname{sgn}(\alpha_t)\arctan\tau
\end{aligned}
$$

## 4. 판과 계수 파일

### 4.1 판의 차이

| 항목 | MF89 | MF-Tyre 5.2 | PAC2002 | MF-Tyre 6.1 |
| :---: | :---: | :---: | :---: | :---: |
| 계수 이름 | $$a_i$$, $$b_i$$, $$c_i$$ | $$p$$, $$q$$, $$r$$, $$s$$ | $$p$$, $$q$$, $$r$$, $$s$$ | $$p$$, $$q$$, $$r$$, $$s$$ |
| 파일의 표시 | – | `FITTYP = 6` | `PROPERTY_FILE_FORMAT = 'PAC2002'` | `FITTYP = 61` |
| 하중 | kN | N, $$F_{z0}$$로 정규화 | N, $$F_{z0}$$로 정규화 | N, $$F_{z0}$$로 정규화 |
| Slip angle, camber | deg | rad | rad | rad |
| Slip ratio | % | 비율 | 비율 | 비율 |
| 양의 slip angle에서 $$F_y$$ | 양($$a_3>0$$) | 음 | 음 | 음 |
| $$K_{y\alpha}$$의 camber 항 | $$a_5$$ | $$p_{Ky3}$$ | $$p_{Ky3}$$ | $$p_{Ky3}$$, $$p_{Ky5}$$ |
| Camber의 수평 offset | $$a_8$$ | $$p_{Hy3}$$ | $$p_{Hy3}$$ | Camber stiffness $$p_{Ky6}$$, $$p_{Ky7}$$에서 계산 |
| 공기압 항 | 없음 | 없음 | 구현에 따라 다름 | $$p_{p}$$로 시작하는 계수 |
| Relaxation length | – | $$p_{Tx}$$, $$p_{Ty}$$ | $$p_{Tx}$$, $$p_{Ty}$$ | 종·횡강성과 slip stiffness의 비 |

_표 5. Magic Formula의 판. MF89와 PAC2002는 Project Chrono의 구현과 계수 파일, 5.2와 6.1은 Besselink 등(2010)과 Siemens의 MF-Tyre/MF-Swift 2412 매뉴얼을 기준으로 했다._

MF-Tyre 6.1은 camber stiffness를 독립된 계수로 두어 큰 camber까지 한 식으로 다룬다. 앞서 나온 판은 승용차 타이어의 ±15° 안에서 쓰도록 만들어졌다.

### 4.2 단위 환산의 예

MF89의 횡력은 $$D=a_1F_z^2+a_2F_z$$, $$BCD=a_3\sin(2\arctan(F_z/a_4))$$이고 $$F_z$$는 kN, 힘은 N, 기울기는 N/deg다. 3.2절의 식과 비교하면 두 표기의 계수를 환산할 수 있다.

| MF89 계수 | PAC2002 계수로 쓴 식 | 예의 값 |
| :---: | :---: | :---: |
| $$a_1$$ [N/kN²] | $$1000\,p_{Dy2}/F_{z0}$$ | −37.18 |
| $$a_2$$ [N/kN] | $$1000\,(p_{Dy1}-p_{Dy2})$$ | 1229.2 |
| $$a_3$$ [N/deg] | $$1000\,\lvert p_{Ky1}\rvert F_{z0}\,\pi/180$$ | 1855.5 |
| $$a_4$$ [kN] | $$p_{Ky2}F_{z0}$$ | 9.706 |

_표 6. 같은 타이어를 두 표기로 쓴 값. 이 표의 $$F_{z0}$$는 4.85 kN이다._

두 표기 모두 기준 하중에서 $$D=5087$$ N, cornering stiffness 85.0 kN/rad가 나온다. 환산한 뒤에는 이 두 값을 먼저 비교한다. $$a_1$$, $$a_2$$가 각각 수십, 천 정도이면 kN 표기의 계수다.

### 4.3 .tir 파일에서 읽을 항목

.tir 파일은 `[SECTION]` 아래에 `이름 = 값 $설명`을 적은 텍스트다.

| 구역 | 항목 | 확인할 내용 |
| :---: | :---: | --- |
| `[UNITS]` | `FORCE`, `ANGLE`, `LENGTH` | N, rad, m인지 확인한다 |
| `[MODEL]` | `FITTYP`, `PROPERTY_FILE_FORMAT` | 적용할 식의 판 |
| | `TYRESIDE` | 시험할 때의 장착 위치. 반대쪽 바퀴에는 좌우를 뒤집어 쓴다 |
| | `LONGVL`, `VXLOW` | 시험 속도, slip 계산의 속도 하한 |
| `[DIMENSION]` | `UNLOADED_RADIUS` | $$R_0$$. $$M_z$$의 계산에 쓴다 |
| `[VERTICAL]` | `FNOMIN` | $$F_{z0}$$ |
| `[…_RANGE]` | `KPUMIN`, `ALPMAX`, `CAMMAX`, `FZMAX` 등 | 유효 입력 범위 |
| `[SCALING_COEFFICIENTS]` | `LFZO`, `LMUX`, `LMUY` 등 | 모두 1인지 확인한다 |
| `[LATERAL_COEFFICIENTS]` 등 | `PCY1`, `PDY1`, `RBY1` 등 | 빠진 계수가 있으면 식에서의 기본값을 확인한다 |

_표 7. .tir 파일에서 읽을 항목._

Scale factor $$\lambda$$는 계수를 맞출 때 1로 두고, 노면이나 타이어가 달라졌을 때 결과를 조정하는 값이다. 배포된 파일에서 1이 아닐 수 있다. 3장에 쓴 파일의 `LFZO`는 0.81이다. 이 값을 적용하면 기준 하중이 3929 N이 되어 4850 N에서 $$\mu_y$$는 1.049가 아니라 1.007, $$C_\alpha/F_z$$는 17.53이 아니라 15.87이 된다. 이 글의 계산은 1로 두었다.

좌우를 뒤집을 때는 $$\alpha'$$와 $$\gamma$$의 부호를 바꿔 넣고, 나온 $$F_y$$와 $$M_z$$의 부호를 다시 바꾼다.

## 5. 시험 데이터에 맞추기

### 5.1 필요한 시험

| 시험 | 바꾸는 조건 | 정해지는 계수 |
| :---: | :---: | :---: |
| 순수 횡 slip | $$\alpha'$$를 정점 뒤까지, 하중 3개 이상 | $$p_{Cy}$$~$$p_{Vy}$$, $$q$$ |
| Camber | 양과 음의 $$\gamma$$, 하중 | $$p_{Dy3}$$, $$p_{Ky3}$$, $$p_{Hy3}$$, $$p_{Vy3}$$ 등 |
| 순수 종 slip | $$\kappa$$를 정점 뒤까지, 하중 3개 이상 | $$p_{Cx}$$~$$p_{Vx}$$ |
| Combined slip | 고정한 $$\alpha'$$에서 $$\kappa$$ sweep | $$r$$ |
| 공기압 | 공기압 3개 이상 | $$p_p$$(6.1) |

_표 8. 계수를 정하는 시험. 하중과 공기압의 개수는 2차 항까지 구분하는 데 필요한 최소 개수다._

TNO의 발표자료(Schmeitz, 2013)는 순수 종 slip 측정점 495개를 계수 11개로 나타낸 예를 싣고, 전체 모델의 계수를 144개, 일반적인 맞춤 오차를 수 %로 적었다.

### 5.2 초깃값과 순서

최소제곱의 목적 함수는 측정값과 식의 차이의 제곱합이다. 여러 하중을 함께 맞출 때는 힘을 하중으로 나누어 큰 하중의 영향이 커지지 않게 한다.

$$
J=\sum_i\left(\frac{F_i-Y(X_i)}{F_{z,i}}\right)^2
$$

식이 계수에 대해 비선형이므로 초깃값에 따라 다른 극소로 갈 수 있다. 하중 하나의 곡선에서는 다음 순서로 정한다.

1. 단위와 부호를 식에 맞춘다. 양방향 sweep은 평균을 취해 hysteresis를 줄인다.
2. 원점 부근의 기울기로 $$K$$를 구한다.
3. 최대 힘을 $$D$$로 둔다. 정점이 보이지 않으면 최댓값보다 크게 둔다.
4. 큰 slip의 힘 $$y_a$$로 2.3절의 식에서 $$C$$를 구한다. 없으면 횡력은 1.3, 종력은 1.6 부근에서 시작한다. Project Chrono에 실린 서로 다른 5종 타이어의 값은 $$p_{Cy1}$$이 1.14~1.59, $$p_{Cx1}$$이 1.40~1.84다.
5. 정점의 slip $$x_m$$으로 2.2절의 식에서 $$E$$를 구한다. 없으면 0으로 둔다.
6. 0을 지나지 않는 만큼을 $$S_H$$, $$S_V$$의 초깃값으로 한다.
7. $$E\le1$$, $$C>0$$, $$D>0$$을 제약으로 두고 비선형 최소제곱을 푼다.

하중별로 구한 $$D/F_z$$, $$K$$, $$E$$를 $$df_z$$의 식에 맞추면 $$p$$ 계수의 초깃값이 되고, 마지막에 모든 하중의 데이터로 $$p$$를 함께 맞춘다. 순수 slip의 계수를 고정한 뒤 camber, combined slip, 복원 모멘트의 순서로 나누어 맞추면 한 번에 푸는 계수의 수가 준다.

### 5.3 정점이 없는 데이터

다음은 Politecnico di Milano의 시험기에서 측정한 자전거 타이어의 공개 데이터(CC BY 4.0)에 식을 맞춘 결과다. Schwalbe Big Ben Plus(55-406)를 Kargo 림에 끼우고 400 kPa, camber 0°, 수직 하중 411 N, 노면 속도 9.3 km/h에서 측정했다. 파일에는 크기만 실려 있어 slip angle이 0에서 커지는 구간에서 0.5° 간격의 11점을 골라 offset 없이 맞췄다. 측정은 5.8°에서 끝나고 정점은 나타나지 않는다. $$C$$를 1.2, 1.4, 1.6으로 고정하고 나머지 세 값을 Levenberg-Marquardt로 구했다.

**Python**

```python
from __future__ import annotations

import numpy as np

# Dell'Orto et al., Bicycle Tyre Data(CC BY 4.0), T01T07_camber0_p400, Fz = 411 N
ALPHA = np.array([0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5])  # [deg]
FORCE = np.array([44.9, 78.2, 109.0, 137.7, 164.0, 187.8, 211.5, 233.6, 249.2, 260.4, 271.8])


def model(p: np.ndarray, c: float, x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """p = (BCD, D, E)의 힘과 Jacobian."""
    k, d, e = p
    u = k / (c * d) * x
    bend = u - np.arctan(u)
    arg = u - e * bend
    theta = c * np.arctan(arg)
    outer = d * np.cos(theta) * c / (1.0 + arg**2)
    du = outer * (1.0 - e * u**2 / (1.0 + u**2))
    jac = np.column_stack((du * u / k, np.sin(theta) - du * u / d, -outer * bend))
    return d * np.sin(theta), jac


def fit(c: float) -> tuple[np.ndarray, float]:
    """C를 고정한 Levenberg-Marquardt 최소제곱."""
    p = np.array([FORCE[0] / ALPHA[0], 1.2 * FORCE.max(), 0.0])
    y, jac = model(p, c, ALPHA)
    cost = float(np.sum((FORCE - y) ** 2))
    damping = 1.0e-3
    for _ in range(200):
        normal = jac.T @ jac
        step = np.linalg.solve(normal + damping * np.diag(np.diag(normal)), jac.T @ (FORCE - y))
        trial = p + step
        if trial[0] > 0.0 and trial[1] > 0.0 and trial[2] < 1.0:
            y_new, jac_new = model(trial, c, ALPHA)
            cost_new = float(np.sum((FORCE - y_new) ** 2))
            if cost_new < cost:
                p, y, jac, cost = trial, y_new, jac_new, cost_new
                damping = max(damping * 0.1, 1.0e-12)
                continue
        damping = min(damping * 10.0, 1.0e6)
    return p, float(np.sqrt(cost / ALPHA.size))


print("C BCD[N/deg] D[N] E RMSE[N] Fy(10deg) Fy(30deg)")
for shape in (1.2, 1.4, 1.6):
    best, rmse = fit(shape)
    far, _ = model(best, shape, np.array([10.0, 30.0]))
    print(f"{shape:.1f} {best[0]:.1f} {best[1]:.0f} {best[2]:.2f} {rmse:.2f} {far[0]:.0f} {far[1]:.0f}")
```

**C++17**

```cpp
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace mffit {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr std::size_t samples{11U};
using Vec3 = std::array<float64_t, 3U>;
using Mat3 = std::array<Vec3, 3U>;

// Dell'Orto et al., Bicycle Tyre Data(CC BY 4.0), T01T07_camber0_p400, Fz = 411 N
constexpr std::array<float64_t, samples> alpha{0.5, 1.0, 1.5, 2.0, 2.5, 3.0,
                                               3.5, 4.0, 4.5, 5.0, 5.5};  // [deg]
constexpr std::array<float64_t, samples> force{44.9,  78.2,  109.0, 137.7, 164.0, 187.8,
                                               211.5, 233.6, 249.2, 260.4, 271.8};

struct Point {
  float64_t y{0.0};
  Vec3 grad{};
};

struct Normal {
  Mat3 a{};
  Vec3 g{};
  float64_t cost{0.0};
};

struct Result {
  Vec3 p{};
  float64_t rmse{0.0};
};

// p = (BCD, D, E)의 힘과 편미분.
[[nodiscard]] inline Point model(const Vec3& p, const float64_t c, const float64_t x) noexcept {
  const float64_t u{(p[0] / (c * p[1])) * x};
  const float64_t bend{u - std::atan(u)};
  const float64_t arg{u - (p[2] * bend)};
  const float64_t theta{c * std::atan(arg)};
  const float64_t outer{(p[1] * std::cos(theta) * c) / (1.0 + (arg * arg))};
  const float64_t du{outer * (1.0 - ((p[2] * u * u) / (1.0 + (u * u))))};
  Point out{};
  out.y = p[1] * std::sin(theta);
  out.grad = Vec3{(du * u) / p[0], std::sin(theta) - ((du * u) / p[1]), -outer * bend};
  return out;
}

[[nodiscard]] inline Normal normal_equation(const Vec3& p, const float64_t c) noexcept {
  Normal n{};
  for (std::size_t i{0U}; i < samples; ++i) {
    const Point m{model(p, c, alpha[i])};
    const float64_t r{force[i] - m.y};
    n.cost += r * r;
    for (std::size_t j{0U}; j < 3U; ++j) {
      n.g[j] += m.grad[j] * r;
      for (std::size_t k{0U}; k < 3U; ++k) {
        n.a[j][k] += m.grad[j] * m.grad[k];
      }
    }
  }
  return n;
}

[[nodiscard]] inline float64_t det(const Mat3& m) noexcept {
  return (m[0][0] * ((m[1][1] * m[2][2]) - (m[1][2] * m[2][1]))) -
         (m[0][1] * ((m[1][0] * m[2][2]) - (m[1][2] * m[2][0]))) +
         (m[0][2] * ((m[1][0] * m[2][1]) - (m[1][1] * m[2][0])));
}

// Cramer 공식. damping > 0이면 대각이 커져 행렬식이 0이 되지 않는다.
[[nodiscard]] inline Vec3 solve(const Normal& n, const float64_t damping) noexcept {
  Mat3 a{n.a};
  for (std::size_t i{0U}; i < 3U; ++i) {
    a[i][i] += damping * n.a[i][i];
  }
  const float64_t base{det(a)};
  Vec3 x{};
  for (std::size_t col{0U}; col < 3U; ++col) {
    Mat3 b{a};
    for (std::size_t row{0U}; row < 3U; ++row) {
      b[row][col] = n.g[row];
    }
    x[col] = det(b) / base;
  }
  return x;
}

// C를 고정한 Levenberg-Marquardt 최소제곱.
[[nodiscard]] inline Result fit(const float64_t c) noexcept {
  float64_t peak{0.0};
  for (const float64_t f : force) {
    peak = std::max(peak, f);
  }
  Vec3 p{force[0] / alpha[0], 1.2 * peak, 0.0};
  Normal n{normal_equation(p, c)};
  float64_t damping{1.0e-3};
  for (std::int32_t it{0}; it < 200; ++it) {
    const Vec3 step{solve(n, damping)};
    const Vec3 trial{p[0] + step[0], p[1] + step[1], p[2] + step[2]};
    bool accepted{false};
    if ((trial[0] > 0.0) && (trial[1] > 0.0) && (trial[2] < 1.0)) {
      const Normal next{normal_equation(trial, c)};
      if (next.cost < n.cost) {
        p = trial;
        n.a = next.a;
        n.g = next.g;
        n.cost = next.cost;
        accepted = true;
      }
    }
    damping = accepted ? std::max(damping * 0.1, 1.0e-12) : std::min(damping * 10.0, 1.0e6);
  }
  return Result{p, std::sqrt(n.cost / static_cast<float64_t>(samples))};
}

inline void run() {
  constexpr std::array<float64_t, 3U> shapes{1.2, 1.4, 1.6};
  std::cout << std::fixed << "C BCD[N/deg] D[N] E RMSE[N] Fy(10deg) Fy(30deg)\n";
  for (const float64_t c : shapes) {
    const Result r{fit(c)};
    std::cout << std::setprecision(1) << c << ' ' << r.p[0] << std::setprecision(0) << ' ' << r.p[1]
              << std::setprecision(2) << ' ' << r.p[2] << ' ' << r.rmse << std::setprecision(0)
              << ' ' << model(r.p, c, 10.0).y << ' ' << model(r.p, c, 30.0).y << '\n';
  }
}

}  // namespace mffit

int main() {
  try {
    mffit::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

두 프로그램의 출력은 같다.

```text
C BCD[N/deg] D[N] E RMSE[N] Fy(10deg) Fy(30deg)
1.2 75.6 369 0.59 3.17 329 367
1.4 75.2 350 0.74 3.23 324 350
1.6 74.9 338 0.91 3.28 320 338
```

![정점이 없는 데이터에 맞춘 세 곡선](/assets/img/vdyn-15-magic-formula/fit.svg){: width="780" }
_그림 6. 측정한 횡력과 $$C$$를 다르게 고정한 세 곡선. 점은 0.1° 간격의 측정값 전체이고, 맞춤에는 그 가운데 11점을 썼다. 데이터: Dell'Orto et al., Bicycle Tyre Data, T01T07_camber0_p400, 411 N._

- 세 곡선의 RMSE는 3.17~3.28 N으로 측정한 최대 횡력의 약 1.2 %이고 서로 0.11 N만 다르다. 이 데이터로는 $$C$$를 고를 수 없다.
- 원점 기울기는 74.9~75.6 N/deg로 1 % 안에서 같다. Cornering stiffness는 정점이 없어도 정해진다.
- 정점의 힘 $$D$$는 338~369 N으로 9 %, 정점의 slip angle은 26°와 42°로 달라진다. 여기서 구한 $$D$$를 최대 마찰계수로 쓸 수 없다.
- 0.5°의 측정값은 세 곡선보다 7 N 넘게 크다. RMSE가 작아도 특정 구간의 잔차가 한쪽으로 치우칠 수 있으므로 잔차를 slip에 대해 그려 확인한다.

정점이 없는 데이터를 써야 하면 $$C$$를 비슷한 타이어의 값으로 고정하고, 사용 범위를 측정한 slip까지로 제한한다.

## 6. 구현과 적용 범위

### 6.1 계산 코드

3장의 식을 camber가 있는 횡력, 종력, 복원 모멘트, combined slip까지 구현한 것이다. 복원 모멘트와 combined slip은 camber 0만 다룬다. 입력과 출력의 부호는 .tir 파일과 같다.

**Python**

```python
import math

FZ0, R0 = 4850.0, 0.344  # 기준 하중 [N], 무부하 반경 [m]


def sgn(x: float) -> float:
    return float(x > 0.0) - float(x < 0.0)


def phi(b: float, e: float, x: float) -> float:
    u = b * x
    return math.atan(u - e * (u - math.atan(u)))


def weight(b: float, c: float, e: float, shift: float, x: float) -> float:
    """Combined slip 가중 함수. x = 0이면 1이다."""
    return math.cos(c * phi(b, e, x + shift)) / math.cos(c * phi(b, e, shift))


def longitudinal(kappa: float, fz: float) -> float:
    df = (fz - FZ0) / FZ0
    c, d = 1.6411, (1.1739 - 0.16395 * df) * fz
    k = fz * (22.303 + 0.48896 * df) * math.exp(0.21253 * df)
    x = kappa + 0.0012297 + 0.0004318 * df
    e = (0.46403 + 0.25022 * df + 0.067842 * df * df) * (1.0 + 3.7604e-5 * sgn(x))
    sv = fz * (-8.8098e-6 + 1.862e-5 * df)
    return d * math.sin(c * phi(k / (c * d), min(e, 1.0), x)) + sv


def lateral(alpha: float, gamma: float, fz: float) -> tuple[float, float, float, float]:
    """(Fy, 최대 마찰계수, cornering stiffness, Mzr에 쓰는 각 offset)."""
    df = (fz - FZ0) / FZ0
    c, mu = 1.3507, (1.0489 - 0.18033 * df) * (1.0 + 2.8821 * gamma * gamma)
    k = -21.92 * FZ0 * math.sin(2.0 * math.atan(fz / (2.0012 * FZ0)))
    k *= 1.0 + 0.024778 * abs(gamma)
    sh = 0.0026747 + 8.9094e-5 * df + 0.031415 * gamma
    sv = fz * (0.037318 - 0.010049 * df + (-0.32931 - 0.69553 * df) * gamma)
    x = alpha + sh
    e = (-0.0074722 - 0.0063208 * df) * (1.0 + (9.9935 + 760.14 * gamma) * sgn(x))
    fy = mu * fz * math.sin(c * phi(k / (c * mu * fz), min(e, 1.0), x)) + sv
    return fy, mu, k, sh + sv / k


def aligning(alpha: float, fz: float) -> tuple[float, float]:
    """Camber가 0인 순수 횡 slip의 (Mz, pneumatic trail)."""
    df = (fz - FZ0) / FZ0
    fy, _, _, shift = lateral(alpha, 0.0, fz)
    x = alpha + 0.0047326 + 0.0026687 * df
    b, c = 10.904 - 1.8412 * df - 0.52041 * df * df, 1.2136
    e = (-1.5697 + 0.33394 * df) * (1.0 + 0.26711 * 2.0 / math.pi * math.atan(b * c * x))
    d = fz * R0 / FZ0 * (0.093509 - 0.0092183 * df)
    trail = d * math.cos(c * phi(b, min(e, 1.0), x)) * math.cos(alpha)
    dr = fz * R0 * (-0.0067783 + 0.0052254 * df)
    residual = dr * math.cos(math.atan(8.9846 * (alpha + shift))) * math.cos(alpha)
    return -trail * fy + residual, trail


def combined(kappa: float, alpha: float, fz: float) -> tuple[float, float]:
    """Camber가 0인 combined slip의 (Fx, Fy)."""
    bx = 13.276 * math.cos(math.atan(-13.778 * kappa))
    by = 7.1433 * math.cos(math.atan(9.1916 * (alpha + 0.027856)))
    fy, mu, _, _ = lateral(alpha, 0.0, fz)
    sv = -0.027825 * mu * fz * math.cos(math.atan(12.12 * alpha))
    sv *= math.sin(1.9 * math.atan(-10.704 * kappa))
    gx = weight(bx, 1.2568, 0.65225, 0.0050722, alpha)
    gy = weight(by, 1.0719, -0.27572, 5.7448e-6, kappa)
    return longitudinal(kappa, fz) * gx, fy * gy + sv


if __name__ == "__main__":
    print("Fz[N] mu_y C_alpha/Fz")
    for load in (2000.0, 4850.0, 7000.0, 9000.0):
        _, mu_y, stiff, _ = lateral(0.0, 0.0, load)
        print(f"{load:.0f} {mu_y:.3f} {-stiff / load:.2f}")

    print("alpha'[deg] Fy[N] trail[mm] Mz[Nm]")
    for deg in (-8.0, -4.0, -2.0, 0.0, 2.0, 4.0, 8.0):
        a = math.radians(deg)
        mz, t = aligning(a, FZ0)
        print(f"{deg:.0f} {lateral(a, 0.0, FZ0)[0]:.0f} {1000.0 * t:.1f} {mz:.1f}")

    print("kappa Fx[N] Fy[N] (alpha' = -4 deg)")
    for kap in (0.0, -0.02, -0.05, -0.10, -0.20, -1.0):
        fx, fy_c = combined(kap, math.radians(-4.0), FZ0)
        print(f"{kap:.2f} {fx:.0f} {fy_c:.0f}")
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

namespace mf {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t fz0{4850.0};  // 기준 하중 [N]
constexpr float64_t r0{0.344};    // 무부하 반경 [m]
constexpr float64_t pi{3.14159265358979323846};
constexpr float64_t deg_to_rad{pi / 180.0};

struct Lateral {
  float64_t fy{0.0};
  float64_t mu{0.0};         // 최대 마찰계수
  float64_t stiffness{0.0};  // dFy/dalpha' [N/rad]
  float64_t shift{0.0};      // Mzr에 쓰는 각 offset [rad]
};

struct Aligning {
  float64_t mz{0.0};
  float64_t trail{0.0};
};

struct Force {
  float64_t x{0.0};
  float64_t y{0.0};
};

[[nodiscard]] inline float64_t sgn(const float64_t x) noexcept {
  float64_t s{0.0};
  if (x > 0.0) {
    s = 1.0;
  } else if (x < 0.0) {
    s = -1.0;
  } else {
    s = 0.0;
  }
  return s;
}

[[nodiscard]] inline float64_t load_increment(const float64_t fz) noexcept {
  return (fz - fz0) / fz0;
}

[[nodiscard]] inline float64_t phi(const float64_t b, const float64_t e, const float64_t x) noexcept {
  const float64_t u{b * x};
  return std::atan(u - (e * (u - std::atan(u))));
}

// Combined slip 가중 함수. x = 0이면 1이다.
[[nodiscard]] inline float64_t weight(const float64_t b, const float64_t c, const float64_t e,
                                      const float64_t shift, const float64_t x) noexcept {
  return std::cos(c * phi(b, e, x + shift)) / std::cos(c * phi(b, e, shift));
}

[[nodiscard]] inline float64_t longitudinal(const float64_t kappa, const float64_t fz) noexcept {
  const float64_t df{load_increment(fz)};
  constexpr float64_t c{1.6411};
  const float64_t d{(1.1739 - (0.16395 * df)) * fz};
  const float64_t k{fz * (22.303 + (0.48896 * df)) * std::exp(0.21253 * df)};
  const float64_t x{kappa + 0.0012297 + (0.0004318 * df)};
  const float64_t e{(0.46403 + (0.25022 * df) + (0.067842 * df * df)) *
                    (1.0 + (3.7604e-5 * sgn(x)))};
  const float64_t sv{fz * (-8.8098e-6 + (1.862e-5 * df))};
  return (d * std::sin(c * phi(k / (c * d), std::min(e, 1.0), x))) + sv;
}

[[nodiscard]] inline Lateral lateral(const float64_t alpha, const float64_t gamma,
                                     const float64_t fz) noexcept {
  const float64_t df{load_increment(fz)};
  constexpr float64_t c{1.3507};
  const float64_t mu{(1.0489 - (0.18033 * df)) * (1.0 + (2.8821 * gamma * gamma))};
  const float64_t k{-21.92 * fz0 * std::sin(2.0 * std::atan(fz / (2.0012 * fz0))) *
                    (1.0 + (0.024778 * std::fabs(gamma)))};
  const float64_t sh{0.0026747 + (8.9094e-5 * df) + (0.031415 * gamma)};
  const float64_t sv{fz * ((0.037318 - (0.010049 * df)) + ((-0.32931 - (0.69553 * df)) * gamma))};
  const float64_t x{alpha + sh};
  const float64_t e{(-0.0074722 - (0.0063208 * df)) *
                    (1.0 + ((9.9935 + (760.14 * gamma)) * sgn(x)))};
  const float64_t d{mu * fz};
  Lateral out{};
  out.fy = (d * std::sin(c * phi(k / (c * d), std::min(e, 1.0), x))) + sv;
  out.mu = mu;
  out.stiffness = k;
  out.shift = sh + (sv / k);
  return out;
}

// Camber가 0인 순수 횡 slip.
[[nodiscard]] inline Aligning aligning(const float64_t alpha, const float64_t fz) noexcept {
  const float64_t df{load_increment(fz)};
  const Lateral lat{lateral(alpha, 0.0, fz)};
  const float64_t x{alpha + 0.0047326 + (0.0026687 * df)};
  const float64_t b{10.904 - (1.8412 * df) - (0.52041 * df * df)};
  constexpr float64_t c{1.2136};
  const float64_t e{(-1.5697 + (0.33394 * df)) *
                    (1.0 + (((0.26711 * 2.0) / pi) * std::atan(b * c * x)))};
  const float64_t d{((fz * r0) / fz0) * (0.093509 - (0.0092183 * df))};
  const float64_t dr{fz * r0 * (-0.0067783 + (0.0052254 * df))};
  const float64_t residual{dr * std::cos(std::atan(8.9846 * (alpha + lat.shift))) *
                           std::cos(alpha)};
  Aligning out{};
  out.trail = d * std::cos(c * phi(b, std::min(e, 1.0), x)) * std::cos(alpha);
  out.mz = (-out.trail * lat.fy) + residual;
  return out;
}

// Camber가 0인 combined slip.
[[nodiscard]] inline Force combined(const float64_t kappa, const float64_t alpha,
                                    const float64_t fz) noexcept {
  const float64_t bx{13.276 * std::cos(std::atan(-13.778 * kappa))};
  const float64_t by{7.1433 * std::cos(std::atan(9.1916 * (alpha + 0.027856)))};
  const Lateral lat{lateral(alpha, 0.0, fz)};
  const float64_t sv{-0.027825 * lat.mu * fz * std::cos(std::atan(12.12 * alpha)) *
                     std::sin(1.9 * std::atan(-10.704 * kappa))};
  Force out{};
  out.x = longitudinal(kappa, fz) * weight(bx, 1.2568, 0.65225, 0.0050722, alpha);
  out.y = (lat.fy * weight(by, 1.0719, -0.27572, 5.7448e-6, kappa)) + sv;
  return out;
}

inline void run() {
  constexpr std::array<float64_t, 4U> loads{2000.0, 4850.0, 7000.0, 9000.0};
  constexpr std::array<float64_t, 7U> angles{-8.0, -4.0, -2.0, 0.0, 2.0, 4.0, 8.0};
  constexpr std::array<float64_t, 6U> kappas{0.0, -0.02, -0.05, -0.10, -0.20, -1.0};

  std::cout << std::fixed << "Fz[N] mu_y C_alpha/Fz\n";
  for (const float64_t fz : loads) {
    const Lateral lat{lateral(0.0, 0.0, fz)};
    std::cout << std::setprecision(0) << fz << std::setprecision(3) << ' ' << lat.mu
              << std::setprecision(2) << ' ' << (-lat.stiffness / fz) << '\n';
  }

  std::cout << "alpha'[deg] Fy[N] trail[mm] Mz[Nm]\n";
  for (const float64_t deg : angles) {
    const float64_t alpha{deg * deg_to_rad};
    const Aligning m{aligning(alpha, fz0)};
    std::cout << std::setprecision(0) << deg << ' ' << lateral(alpha, 0.0, fz0).fy
              << std::setprecision(1) << ' ' << (1000.0 * m.trail) << ' ' << m.mz << '\n';
  }

  std::cout << "kappa Fx[N] Fy[N] (alpha' = -4 deg)\n";
  for (const float64_t kappa : kappas) {
    const Force f{combined(kappa, -4.0 * deg_to_rad, fz0)};
    std::cout << std::setprecision(2) << kappa << std::setprecision(0) << ' ' << f.x << ' ' << f.y
              << '\n';
  }
}

}  // namespace mf

int main() {
  try {
    mf::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

### 6.2 결과

두 프로그램의 출력은 같다. 공개 계수를 식에 넣은 계산이며 측정값이 아니다.

```text
Fz[N] mu_y C_alpha/Fz
2000 1.155 21.01
4850 1.049 17.53
7000 0.969 14.41
9000 0.895 11.78
alpha'[deg] Fy[N] trail[mm] Mz[Nm]
-8 5181 6.4 -40.0
-4 4256 21.3 -100.1
-2 2669 29.6 -89.7
0 -46 32.1 -9.8
2 -2652 27.6 62.5
4 -4093 17.9 63.7
8 -4864 3.3 9.3
kappa Fx[N] Fy[N] (alpha' = -4 deg)
0.00 91 4256
-0.02 -1360 4170
-0.05 -3113 3914
-0.10 -4640 3290
-0.20 -5274 2083
-1.00 -4074 44
```

$$\alpha'=-4°$$에서 $$\kappa$$를 −0.05에서 −0.20으로 늘리면 제동력은 3113 N에서 5274 N으로 커지고 횡력은 3914 N에서 2083 N으로 준다. 바퀴가 잠기면 횡력은 44 N만 남는다.

### 6.3 검산

- 하중 $$F_{z0}$$, slip 0에서 수치 미분한 기울기가 $$K_{y\alpha}$$, $$K_{x\kappa}$$에 가까운지 본다. Offset이 있으면 $$x=0$$인 곳에서 비교한다.
- 정점의 $$\lvert y\rvert$$가 $$D$$와 같고, 그 위치가 2.2절의 식과 맞는지 본다.
- 다른 방향의 slip이 0일 때 combined slip의 힘이 순수 slip의 힘과 같은지 본다.
- 양의 $$\alpha'$$에서 횡력이 음이고, 작은 slip angle에서 복원 모멘트가 slip angle과 같은 부호인지 본다.
- $$F_z=0$$에서는 $$CD=0$$이라 $$B$$의 분모가 0이 된다. 하중에 하한을 두거나 힘을 0으로 반환한다.

공개 구현과 결과가 다르면 다음을 확인한다. Project Chrono의 `ChPac02Tire.cpp`는 $$Bx$$를 $$\pm(\pi/2-0.01)$$로 제한한다(2026년 12월 main branch). 예의 횡력 계수에서는 정점의 $$Bx$$가 2.3이므로 힘이 $$D$$의 97.7 %에서 멈추고 정점 이후의 감소가 나타나지 않는다. 같은 파일은 $$\mu_y$$의 camber 항을 $$1+p_{Dy3}\gamma^2$$로 계산해 6.1 논문, CommonRoad와 부호가 다르다. 6.1 논문의 식 (31)은 $$df_z$$의 분모를 $$F_z$$로 인쇄했지만, TNO 발표자료와 공개 구현은 $$F_{z0}$$를 쓴다.

### 6.4 적용 범위

| 조건 | 문제 | 처리 |
| :---: | --- | --- |
| 정지 부근 | Slip의 분모가 0에 가까워진다 | 분모에 하한을 두거나 저속용 모델을 쓴다 |
| 빠른 조향, ABS | 정상상태의 힘이라 지연이 없다 | Relaxation length로 slip을 지연시킨 뒤 식에 넣는다 |
| 시험 범위 밖의 하중 | $$\mu_y$$와 $$E$$의 다항식이 근거 없이 커지거나 준다 | $$F_z$$를 경계값으로 계산하고 힘을 하중 비로 확대한다 |
| 시험 범위 밖의 slip, camber | 형상을 보장하지 않는다 | 입력을 시험 범위로 제한한다 |
| 다른 노면 | 계수에는 시험 노면의 마찰이 들어 있다 | $$\lambda_{\mu x}$$, $$\lambda_{\mu y}$$를 노면에 맞춰 조정한다 |
| 온도, 마모, 속도 | 입력에 없는 변수다 | 조건별 시험이나 scale factor로 변화 폭을 확인한다 |

_표 9. 적용 범위 밖의 조건과 처리. 하중과 입력을 제한하는 방법은 Besselink 등(2010)의 부록을 따랐다._

예의 파일은 유효 범위를 하중 225~10125 N, camber ±15°로 적었다. $$\lambda_{\mu y}$$를 낮추면 $$D$$가 줄고 $$K$$는 그대로여서 정점의 slip도 같은 비율로 줄어든다. 온도와 마모에 따른 cornering stiffness의 변화, 저속 적분의 안정성은 [타이어 힘 모델의 유도와 선택]({% post_url 2026-12-26-vdyn-01-tire-model %})에서 다룬다.

## 정리

- Magic Formula는 $$D\sin(C\arctan\Phi)$$이고, $$D$$는 정점, $$C$$는 큰 slip의 극한, $$BCD$$는 원점 기울기, $$E$$는 정점의 위치를 정한다.
- 정점은 $$\Phi=\tan(\pi/2C)$$에서 생기고 극한은 $$D\sin(\pi C/2)$$다. $$E$$는 1을 넘지 않게 한다.
- 하중이 늘면 최대 마찰계수와 하중당 cornering stiffness가 줄어든다. $$p_{Ky1}$$은 기준 하중의 값이 아니라 최댓값이다.
- 계수 파일은 판, 단위, slip angle의 부호, scale factor를 확인한 뒤 그 판의 식에 넣는다.
- 정점을 지나지 않은 데이터로는 $$C$$, $$D$$, $$E$$를 정할 수 없고, 원점 기울기만 정해진다.
- 정상상태의 식이므로 저속과 빠른 slip 변화에는 과도 모델을 더하고, 입력은 시험 범위로 제한한다.

## 참고 자료

- I. J. M. Besselink, A. J. C. Schmeitz, H. B. Pacejka, "An Improved Magic Formula/Swift Tyre Model That Can Handle Inflation Pressure Changes," *Vehicle System Dynamics*, 48(S1), 337–352, 2010. <https://pure.tue.nl/ws/files/3139488/677330157969510.pdf>
- A. J. C. Schmeitz, *MF-Tyre/MF-Swift*, TNO 발표자료, 2013. <https://publications.tno.nl/publication/34606988/ORSVMS/schmeitz-2013-mftyre-presentatie.pdf>
- Siemens, *Simcenter Tire MF-Tyre/MF-Swift 2412, Third Party Manual*. <https://help.altair.com/hwdesktop/hwx/topics/motionview/MFTyre-MFSwift_Help.pdf>
- E. Bakker, L. Nyborg, H. B. Pacejka, "Tyre Modelling for Use in Vehicle Dynamics Studies," SAE 870421, 1987. <https://saemobilus.sae.org/papers/tyre-modelling-use-vehicle-dynamics-studies-870421>
- E. Bakker, H. B. Pacejka, L. Lidner, "A New Tire Model with an Application in Vehicle Dynamics Studies," SAE 890087, 1989. <https://saemobilus.sae.org/papers/a-new-tire-model-application-vehicle-dynamics-studies-890087>
- H. B. Pacejka, *Tire and Vehicle Dynamics*, 3rd ed., Butterworth-Heinemann, 2012
- Project Chrono, `Sedan_Pac02Tire.tir`. <https://github.com/projectchrono/chrono/blob/main/data/vehicle/sedan/tire/Sedan_Pac02Tire.tir>
- Project Chrono, `ChPac02Tire.cpp`, `ChPac89Tire.cpp`. <https://github.com/projectchrono/chrono/tree/main/src/chrono_vehicle/wheeled_vehicle/tire>
- CommonRoad vehicle models 3.0.2, `parameters_tire.yaml`. <https://pypi.org/project/commonroad-vehicle-models/>
- G. Dell'Orto, J. K. Moore, G. Mastinu, R. Happee, *Bicycle Tyre Data - Lateral Characteristics*, Zenodo, 2023, CC BY 4.0. <https://doi.org/10.5281/zenodo.7866646>

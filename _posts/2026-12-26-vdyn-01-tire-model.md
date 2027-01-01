---
title: "타이어 모델의 종류와 선택 기준"
title_only: true
description: "선형, brush, Magic Formula 타이어 모델의 식과 필요한 파라미터, combined slip과 마찰원, 저속 특이점 처리, 공개 시험에 나타난 cornering stiffness의 변화."
date: 2026-12-26 19:24:00 +0900
categories: [차량 동역학, 타이어 모델]
tags: [tire-model, magic-formula, brush-model, slip-angle, combined-slip, relaxation-length]
series: vdyn
series_order: 1
math: true
---

> **이 글의 내용**
>
> - **목적**: 선형, brush, Magic Formula 타이어 모델의 식과 필요한 데이터, 고르는 기준을 설명한다.
> - **대상**: 차량 시뮬레이션이나 제어기에 넣을 타이어 모델을 구현하는 사람
> - **다루는 내용**
>   1. **권장 모델과 이유**: 가진 데이터에 따른 권장 모델과 세 모델의 차이
>   2. **Slip의 정의**: Slip angle과 slip ratio의 식과 부호
>   3. **횡력 모델**: Brush와 Magic Formula의 식, 하중과 온도에 따른 cornering stiffness
>   4. **Combined slip**: 제동과 선회가 겹칠 때의 힘
>   5. **구현과 검산**: 세 모델을 계산하는 코드와 결과
>   6. **저속 적분**: 힘의 지연과 정지 부근의 특이점
> - **기준 자료**: ISO 8855:2011(좌표계), Pacejka의 Magic Formula, CommonRoad의 공개 타이어 계수
{: .prompt-summary }

차량 모델의 횡력과 종력은 타이어 모델이 정한다. 자세한 모델일수록 slip이 큰 영역까지 맞지만 계수를 정할 시험 데이터가 더 필요하다.

## 1. 권장 모델과 이유

**가진 데이터에 맞춰 고른다. Cornering stiffness(slip angle에 대한 횡력의 초기 기울기)만 있으면 선형식, 마찰계수까지 알면 brush 모델, 하중과 slip을 바꿔 측정한 시험기 데이터가 있으면 Magic Formula를 쓴다.** 다른 타이어의 형상 계수를 빌려 쓰면 정점 이후의 힘은 근거가 없는 값이 된다.

### 1.1 데이터별 권장

| 가진 데이터 | 권장 모델 | 이유 | 쓸 수 있는 영역 |
| --- | :---: | --- | --- |
| 정상 선회 시험의 cornering stiffness | 선형 $$C_\alpha\alpha$$ | 필요한 값이 $$C_\alpha$$ 하나다 | 제어기 설계, 일상 주행. $$s$$가 0.1이면 약 11 % 크게 계산한다 |
| 위 값과 노면 마찰계수 | Brush | $$C_\alpha$$와 $$\mu F_z$$ 두 값으로 곡선이 정해지고 마찰 한계가 있다 | 마찰 한계까지. 정점 이후 감소는 없음 |
| 하중과 slip을 바꾼 시험기 데이터 | Magic Formula | 형상 계수를 정할 수 있어 정점 이후의 감소까지 나타낸다 | 시험한 하중과 slip 범위 |
| Combined slip 시험기 데이터 | 가중 함수가 있는 MF | 제동과 선회가 겹칠 때의 힘을 시험값에 맞춘다 | ABS, ESC, 선회 제동 |

_표 1. 가진 데이터에 따른 모델. $$\alpha$$는 slip angle, $$C_\alpha$$는 cornering stiffness, $$\mu$$는 마찰계수, $$F_z$$는 수직 하중이다. $$s=C_\alpha\lvert\tan\alpha\rvert/(3\mu F_z)$$는 접지면에서 미끄러지는 길이의 비율이고 3.1절에서 유도한다. MF는 Magic Formula다._

### 1.2 다른 모델이 나은 경우

- **노면 마찰이 낮다.** 같은 slip angle에서도 $$s$$가 커져 선형식을 쓸 수 있는 범위가 좁아진다. 마찰계수를 알면 brush 모델을 쓴다(3.1절).
- **시험기 데이터 없이 마찰 한계까지 계산해야 한다.** Magic Formula에 다른 타이어의 형상 계수를 넣지 말고 brush 모델을 쓴다(3.2절).
- **제동과 선회가 겹치지만 휠 회전은 풀지 않는다.** Brush 식의 상한을 줄여 쓴다(4.1절). ABS처럼 slip이 필요한 문제에는 combined slip 모델을 쓴다(4.2절).

### 1.3 항목별 차이

| 항목 | 선형 | Brush | Magic Formula |
| :---: | :---: | :---: | :---: |
| 횡력 식 | $$C_\alpha\alpha$$ | $$\mu F_z[1-(1-s)^3]$$ | $$D\sin\{C\arctan[Bx-E(Bx-\arctan Bx)]\}$$ |
| 필요한 값 | $$C_\alpha$$ | $$C_\alpha$$, $$\mu F_z$$ | $$C_\alpha$$, $$\mu F_z$$, 형상 계수 $$C$$, $$E$$ |
| 마찰 한계 | 없음 | 있음 | 있음 |
| 정점 이후의 감소 | 없음 | 없음 | 나타냄 |
| 제동과 선회의 결합 | 마찰 한계가 없어 나타내지 못함 | 상한 축소 또는 theoretical slip | 가중 함수 |
| Slip angle 2°의 $$F_y/F_z$$ | 0.765 | 0.594 | 0.651 |

_표 2. 세 타이어 모델의 차이. 마지막 행은 기울기와 마찰계수를 같게 놓은 5장의 계산값이다._

## 2. Slip의 정의

### 2.1 좌표와 가정

좌표는 ISO 8855를 따라 x가 전방, y가 좌측, z가 위쪽이다. 타이어 식은 바퀴와 함께 조향되는 좌표계에서 쓴다. 접지점의 속도가 $$v_x, v_y$$, 바퀴의 회전 속도가 $$\omega$$, 구름 반경이 $$R$$이다. 노면은 평탄하고 마찰계수 $$\mu$$는 접지면 안에서 일정하며, camber와 turn slip은 다루지 않는다.

### 2.2 Slip angle

바퀴가 향한 방향과 접지점이 움직이는 방향 사이의 각이 slip angle이다. 여기서는 양의 slip angle이 양의 횡력(좌측)을 만들도록 부호를 정한다. 조향각이 $$\delta$$인 바퀴를 차체 좌표계의 축 속도로 쓰면 다음과 같다.

$$
\begin{aligned}
\alpha &= \delta - \operatorname{atan2}(v_{y,\text{axle}},\, v_{x,\text{axle}})\\
F_y &\approx C_\alpha\,\alpha \quad (C_\alpha>0)
\end{aligned}
$$

타이어 시험 자료와 상용 도구에는 부호가 반대인 관례($$\alpha' = -\alpha$$, $$F_y=-C_\alpha\alpha'$$)가 쓰인다. ISO 8855가 정의한 slip angle은 바퀴의 x축에서 속도 방향까지의 각이라 $$\alpha'$$에 해당한다. 데이터의 cornering stiffness가 음수이면 이 부호로 적힌 값인지 확인한다.

| 항목 | 이 글 | ISO 8855의 slip angle |
| --- | :---: | :---: |
| 바퀴 좌표계의 식 | $$\alpha=-\operatorname{atan2}(v_y,\,v_x)$$ | $$\alpha'=\operatorname{atan2}(v_y,\,v_x)$$ |
| 좌선회 중의 부호 | 양 | 음 |
| 횡력 | $$F_y=C_\alpha\alpha$$ | $$F_y=-C_\alpha\alpha'$$ |
| 원점에서 slip angle에 대한 $$F_y$$의 기울기 | 양 | 음 |

_표 3. Slip angle의 두 부호. 두 경우 모두 $$C_\alpha>0$$이고 양의 $$F_y$$는 좌측을 향한다._

Cornering stiffness는 축당 값인지 바퀴당 값인지도 확인한다. 바퀴 하나의 값이면 bicycle 모델에는 두 배를 넣는다. N/deg로 적힌 값은 57.3을 곱해 N/rad로 바꾼다.

### 2.3 Slip ratio

Slip ratio는 바퀴 둘레 속도와 접지점 속도의 차이를 둘 중 큰 값으로 나눈다.

$$
\kappa = \frac{\omega R - v_x}{\max(\lvert v_x\rvert,\, \lvert\omega R\rvert,\, \varepsilon)}
$$

구동이면 양, 제동이면 음이고, 바퀴가 잠기면 $$-1$$이다. $$\varepsilon$$은 정지 부근에서 0으로 나누지 않도록 둔 하한이다. Magic Formula 계열은 구동할 때도 $$\lvert v_x\rvert$$로 나누므로 두 값 사이에 $$\kappa_{\text{MF}}=\kappa/(1-\kappa)$$가 성립한다. 제동에서는 같다. 파라미터를 구한 쪽의 정의와 모델의 정의가 다르면 구동 slip이 클수록 힘이 크게 어긋난다. $$\kappa=0.2$$는 $$\kappa_{\text{MF}}=0.25$$다.

## 3. 횡력 모델

### 3.1 Brush 모델

Brush 모델은 트레드를 바퀴 둘레에 붙은 탄성 털로 본다. 털 끝은 접지면 앞끝에서 노면에 붙고, 뒤로 옮겨 가며 휘다가 힘이 마찰 한계에 이르면 미끄러진다.

![Brush 모델의 접지면과 횡력 분포](/assets/img/vdyn-01-tire-model/contact-patch.svg){: width="720" }
_그림 1. Brush 모델의 개념도. 앞쪽(점착)은 노면에 붙어 휨이 선형으로 늘고, 뒤쪽(미끄럼)은 마찰 한계에 걸린다. 양의 slip angle이면 접지점은 우측으로 움직이고 횡력은 좌측을 향한다._

접지면 길이를 $$2a$$, 앞쪽을 $$x>0$$, 단위 길이당 횡강성을 $$c_p$$라 하고, 먼저 $$\alpha>0$$인 경우를 푼다. 앞끝에서 $$a-x$$만큼 지난 털은 옆으로 $$(a-x)\tan\alpha$$만큼 휜다. 접지면 전체가 붙어 있으면 횡력은 다음과 같다.

$$
\begin{aligned}
F_y &= c_p\tan\alpha\int_{-a}^{a}(a-x)\,dx\\
&= 2c_pa^2\tan\alpha\\
C_\alpha &= 2c_pa^2
\end{aligned}
$$

수직 압력을 양끝에서 0인 포물선 $$p(x)=\frac{3F_z}{4a}(1-x^2/a^2)$$로 두면, $$c_p(a-x)\tan\alpha=\mu p(x)$$인 점부터 뒤쪽이 미끄러진다. 미끄러지는 길이의 비율은

$$
s=\frac{C_\alpha\tan\alpha}{3\mu F_z}
$$

이고, 두 구간의 힘을 적분해 더하면 다음 식이 된다.

$$
\begin{aligned}
F_y &= \underbrace{3\mu F_z\,s(1-s)^2}_{\text{붙은 구간}}\\
&\quad+\underbrace{\mu F_z(3s^2-2s^3)}_{\text{미끄러지는 구간}}\\
&= \mu F_z\left[1-(1-s)^3\right],\quad 0\le s\le1
\end{aligned}
$$

$$s=1$$이면 접지면 전체가 미끄러진다. 횡력이 포화되는 조건은 다음과 같고, 그 뒤로는 $$F_y=\mu F_z$$로 일정하다.

$$
s\ge1\ \Longleftrightarrow\ \lvert\tan\alpha\rvert\ge\tan\alpha_{sl}=\frac{3\mu F_z}{C_\alpha}
$$

$$\alpha<0$$이면 $$s$$에 $$\lvert\tan\alpha\rvert$$를 넣고 힘에 $$\alpha$$의 부호를 붙인다. 곡선을 정하는 값은 초기 기울기 $$C_\alpha$$와 상한 $$\mu F_z$$ 둘이다. 마찰계수가 절반이면 $$\tan\alpha_{sl}$$도 절반이 된다. 붙은 구간과 미끄러지는 구간의 마찰계수가 같다고 놓았으므로 포화된 뒤에 힘이 줄지 않는다.

같은 방법으로 접지면 중심에 대한 모멘트를 적분하면 $$M_z=-\mu F_z\,a\,s(1-s)^3$$이다. 크기는 $$s=1/4$$에서 최대이고 횡력이 포화되기 전에 줄어든다. 마찰 한계에 가까워질 때 핸들이 가벼워지는 원인 가운데 하나다.

#### 선형식의 오차

Brush 식에서 $$F_y/(C_\alpha\tan\alpha)=1-s+s^2/3$$이다. $$s=0.1$$이면 선형식은 횡력을 약 11 %, $$s=0.2$$이면 약 23 % 크게 계산한다. $$s$$는 $$\mu$$에 반비례하므로 마찰이 낮은 노면에서는 선형식을 쓸 수 있는 slip angle이 작아진다.

#### 실차 데이터에 맞춘 예

Stanford 대학의 Hindiyeh(2013)는 시험차 P1으로 일정 속도에서 조향각을 천천히 늘리는 ramp steer 시험을 하고, 축마다 추정한 횡력과 slip angle에 brush 식을 맞췄다. 노면은 아스팔트 위에 자갈이 덮인 곳이다.

| 항목 | 값 |
| :---: | :---: |
| 총질량 | 1724 kg |
| CG에서 앞축, 뒤축까지의 거리 | 1.35 m, 1.15 m |
| Cornering stiffness(축당) | 앞 120,000 N/rad, 뒤 175,000 N/rad |
| 마찰계수 | 0.55 |

_표 4. 시험차 P1의 파라미터. 출처: Hindiyeh(2013), Table 2.2._

이 값과 정하중으로 $$\alpha_{sl}$$을 계산하면 앞축 6.1°, 뒤축 4.9°다. 측정한 힘에는 정점이 뚜렷하지 않아 저자는 최대 마찰과 미끄럼 마찰을 구분하지 않고 하나의 $$\mu$$를 썼다. 포화 구간의 데이터는 넓게 흩어졌고, 저자는 반복 주행으로 자갈이 쓸려 마찰이 계속 바뀐 것을 원인으로 들었다.

### 3.2 Magic Formula

Pacejka의 Magic Formula는 시험 곡선에 맞추기 위한 함수다. 정점을 지난 뒤 힘이 줄어드는 모양까지 나타낸다.

$$
\begin{aligned}
F_y &= D\sin(C\arctan\Phi)\\
\Phi &= Bx-E\,(Bx-\arctan Bx)\\
x &= \alpha
\end{aligned}
$$

| 계수 | 역할 |
| :---: | --- |
| $$D=\mu F_z$$ | 정점의 힘 |
| $$C$$ | 큰 slip에서 다가가는 값 $$D\sin(C\pi/2)$$. $$1<C<2$$이면 정점을 지나 줄어든다 |
| $$B=C_\alpha/(CD)$$ | 원점 기울기 $$BCD$$를 cornering stiffness에 맞춤 |
| $$E$$ | 정점의 위치와 정점 부근의 휜 정도. $$E<1$$로 둔다 |

_표 5. Magic Formula의 계수. $$B$$의 단위는 slip angle 단위의 역수다._

기울기와 상한을 같게 맞추면 brush와 Magic Formula의 차이는 중간 구간과 정점 이후에 나타난다.

![정규화한 slip에 대한 횡력](/assets/img/vdyn-01-tire-model/normalized-force.svg){: width="680" }
_그림 2. 세 모델의 식을 그린 것이다. 가로축은 $$C_\alpha\tan\alpha/(\mu F_z)$$이고, Magic Formula의 형상 계수는 5.1절의 코드와 같다._

위 식은 모든 판에 공통인 기본형이다. $$B, C, D, E$$를 하중과 camber의 함수로 적는 방법과 계수 이름은 판마다 다르다.

| 판 | 계수 표기 | 특징 |
| :---: | :---: | --- |
| 1989년 계열(MF89) | $$a_0,\ a_1,\ \dots$$ | 하중은 kN, 각은 도로 넣는 계수표가 많다 |
| MF-Tyre 5.2, PAC2002 | $$p_{Cy1},\ p_{Ky1},\ \dots$$ | 기준 하중으로 정규화한 계수를 쓰고 각은 rad다. Combined slip은 $$r$$로 시작하는 가중 함수 계수로 나타낸다 |
| MF-Tyre 6.1 | 위와 같은 꼴 | 공기압 항이 더해졌다 |

_표 6. Magic Formula의 판과 계수 표기._

계수 파일을 쓸 때는 판, 단위, slip angle의 부호를 식과 맞춘다. Offset과 camber 항까지 넣으면 계수가 수십 개이고, 하중과 slip을 바꿔 가며 측정한 시험기 데이터로 정한다. 계수별 의미, 하중과 camber를 넣은 식, 계수를 맞추는 방법은 [Magic Formula 타이어 모델의 식과 계수]({% post_url 2026-12-26-vdyn-15-magic-formula %})에서 다룬다.

### 3.3 Cornering stiffness의 변화

Cornering stiffness는 하중에 비례하지 않는다. Magic Formula의 1989년 계열은 camber가 0일 때 다음 식으로 나타낸다.

$$
C_\alpha(F_z)=a_3\sin\!\left(2\arctan\frac{F_z}{a_4}\right)
$$

$$a_3$$는 cornering stiffness의 최댓값, $$a_4$$는 그때의 하중이다. 기울기가 점점 작아지므로 선회 중 바깥 바퀴가 얻는 강성보다 안쪽 바퀴가 잃는 강성이 크다. 그래서 좌우 load transfer가 큰 축일수록 축 전체의 강성이 줄고, 앞뒤 roll stiffness 배분으로 understeer 특성을 바꿀 수 있다. 축별 load transfer의 식은 [휠 회전을 포함한 7DoF 평면 모델]({% post_url 2026-12-26-vdyn-06-7dof-planar %})에서 다룬다.

Goodyear의 Singh와 Sivaramakrishnan은 고성능 여름용 타이어를 Flat-Trac 시험기에 걸고 하중을 정격의 33~167 %, 공기압을 33~45 psi, 트레드 깊이를 100~30 %로 바꿔 측정했다. 하중이 늘수록 최대 마찰계수는 줄었다. 나머지 조건의 영향은 다음과 같다.

| 바꾼 조건 | Cornering stiffness | 최대 마찰계수 |
| :---: | :---: | :---: |
| 공기압을 정격에서 20 % 변경 | 10 % 증가 | 뚜렷한 영향 없음 |
| 트레드 깊이 60 % 감소 | 30 % 증가 | 10 % 증가 |
| 차가운 상태에서 뜨거운 상태로 | 20~25 % 감소 | 10 % 감소 |

_표 7. 시험 조건에 따른 변화. 고성능 여름용 타이어의 결과다. 출처: Singh and Sivaramakrishnan, Table 3._

공기압의 효과는 하중에 따라 방향이 다르다. 같은 논문에서 공기압을 올리면 낮은 하중에서는 강성이 줄고 높은 하중에서는 늘었다. 온도와 마모로 cornering stiffness가 20~30 % 바뀌므로, 고정값으로 설계한 제어기나 추정기는 이 폭의 변화를 넣어 성능을 확인한다.

## 4. Combined slip

제동하면서 선회하면 한 접지면이 종력과 횡력을 함께 내고, 두 힘의 합은 마찰 한계를 넘지 못한다.

$$
\sqrt{F_x^2+F_y^2}\le\mu F_z
$$

### 4.1 종력이 입력인 모델

휠 회전을 풀지 않는 모델에서는 종력 $$F_x$$를 힘으로 준다. 이때는 3.1절의 brush 식에서 $$\mu F_z$$를 다음 값으로 바꾼다.

$$
F_{y,\max}=\sqrt{(\mu F_z)^2-F_x^2}
$$

$$s$$의 분모도 함께 작아지므로 포화되는 slip angle도 작아진다. 마찰의 80 %를 제동에 쓰면 횡력은 최대 60 %가 남는다. Hindiyeh의 모델이 이 방식을 쓴다. 그 종력을 내는 데 필요한 slip ratio는 이 방식으로 구할 수 없다.

### 4.2 휠 회전을 푸는 모델

ABS나 traction control을 다루려면 종력도 slip에서 계산한다. Brush 모델에서 털은 접지면 미끄럼 속도의 반대로 휘고, 휨은 바퀴가 구른 거리로 나눈 theoretical slip으로 정해진다.

$$
\begin{aligned}
\sigma_x&=\frac{\omega R-v_x}{\omega R},\quad \sigma_y=\frac{-v_y}{\omega R}\\
\sigma&=\sqrt{\sigma_x^2+\sigma_y^2}
\end{aligned}
$$

종방향과 횡방향의 강성이 같다고 보면 앞의 유도에서 $$\tan\alpha$$를 $$\sigma$$로 바꾼 값이 힘의 크기이고, 방향은 $$(\sigma_x,\sigma_y)/\sigma$$다. 종방향 slip이 없으면 $$\omega R=v_x$$이므로 $$\sigma_y=\tan\alpha$$가 되어 3.1절의 식과 같다. 제동 slip이 커지면 힘의 방향이 종방향으로 돌아가므로, 힘의 크기가 포화된 뒤에도 횡력은 계속 줄어든다. ABS는 slip을 제한해 횡력을 남긴다. 종횡 강성이 많이 다르거나 combined slip 시험값이 있으면 MF의 가중 함수 방식을 쓴다.

## 5. 구현과 검산

### 5.1 계산 코드

CommonRoad vehicle models 패키지(3.0.2)는 Adams/Tire 문서의 PAC2002 예제 계수를 싣고 있다. 이 패키지는 하중 변화 항을 제외하고 cornering stiffness를 $$F_z$$에 비례한다고 놓으므로 3.3절의 하중 영향은 들어 있지 않다. 원래 PAC2002 식에서 $$\lvert p_{Ky1}\rvert$$은 cornering stiffness의 최댓값을 기준 하중으로 나눈 값이다 ([Magic Formula 타이어 모델의 식과 계수]({% post_url 2026-12-26-vdyn-15-magic-formula %})). 여기서는 하중당 cornering stiffness($$-p_{Ky1}=21.92$$), 마찰계수($$p_{Dy1}=1.0489$$), 형상 계수($$p_{Cy1}=1.3507$$, $$p_{Ey1}=-0.0074722$$)를 쓴다. $$p_{Ky1}$$이 음수인 것은 slip angle의 부호가 이 글과 반대이기 때문이다. Offset 항은 0으로 두었고, 힘은 모두 $$F_z$$로 나눈 값이다. 종방향 계수 $$p_{Kx1}=22.303$$이 횡방향과 비슷해 combined slip에는 같은 강성을 썼다.

**Python**

```python
from __future__ import annotations

import math

STIFFNESS, MU = 21.92, 1.0489  # C_alpha / Fz [1/rad], 마찰계수
SHAPE_C, SHAPE_E = 1.3507, -0.0074722


def magic_formula(alpha: float) -> float:
    """순수 횡 slip의 Fy / Fz."""
    bx = STIFFNESS / (SHAPE_C * MU) * alpha
    return MU * math.sin(SHAPE_C * math.atan(bx - SHAPE_E * (bx - math.atan(bx))))


def brush(vx: float, vy: float, wheel_speed: float) -> tuple[float, float]:
    """Combined slip brush 모델의 (Fx, Fy) / Fz. wheel_speed는 omega * R [m/s]."""
    base = max(wheel_speed, 0.1)
    sx, sy = (wheel_speed - vx) / base, -vy / base
    slip = math.hypot(sx, sy)
    if slip < 1.0e-12:
        return 0.0, 0.0
    s = min(STIFFNESS * slip / (3.0 * MU), 1.0)
    force = MU * (1.0 - (1.0 - s) ** 3)
    return force * sx / slip, force * sy / slip


VX = 20.0
print("alpha[deg] linear brush MF")
for deg in (1.0, 2.0, 4.0, 8.0):
    a = math.radians(deg)
    _, fy = brush(VX, -VX * math.tan(a), VX)
    print(f"{deg:.0f} {STIFFNESS * a:.3f} {fy:.3f} {magic_formula(a):.3f}")

print("kappa Fx Fy (alpha = 4 deg)")
for kappa in (0.0, -0.05, -0.10, -0.20):
    fx, fy = brush(VX, -VX * math.tan(math.radians(4.0)), VX * (1.0 + kappa))
    print(f"{kappa:.2f} {fx:.3f} {fy:.3f}")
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

namespace tire {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t stiffness{21.92};  // C_alpha / Fz [1/rad]
constexpr float64_t mu{1.0489};
constexpr float64_t shape_c{1.3507};
constexpr float64_t shape_e{-0.0074722};
constexpr float64_t deg_to_rad{3.14159265358979323846 / 180.0};

struct Force {
  float64_t x{0.0};  // Fx / Fz
  float64_t y{0.0};  // Fy / Fz
};

// 순수 횡 slip의 Fy / Fz.
[[nodiscard]] inline float64_t magic_formula(const float64_t alpha) noexcept {
  const float64_t bx{(stiffness / (shape_c * mu)) * alpha};
  return mu * std::sin(shape_c * std::atan(bx - (shape_e * (bx - std::atan(bx)))));
}

// Combined slip brush 모델. wheel_speed는 omega * R [m/s].
[[nodiscard]] inline Force brush(const float64_t vx, const float64_t vy,
                                 const float64_t wheel_speed) noexcept {
  const float64_t base{std::max(wheel_speed, 0.1)};
  const float64_t sx{(wheel_speed - vx) / base};
  const float64_t sy{-vy / base};
  const float64_t slip{std::hypot(sx, sy)};
  Force out{};
  if (slip >= 1.0e-12) {
    const float64_t s{std::min((stiffness * slip) / (3.0 * mu), 1.0)};
    const float64_t rest{1.0 - s};
    const float64_t force{mu * (1.0 - (rest * rest * rest))};
    out.x = (force * sx) / slip;
    out.y = (force * sy) / slip;
  }
  return out;
}

inline void run() {
  constexpr float64_t vx{20.0};
  constexpr std::array<float64_t, 4U> angles{1.0, 2.0, 4.0, 8.0};
  constexpr std::array<float64_t, 4U> kappas{0.0, -0.05, -0.10, -0.20};

  std::cout << std::fixed << "alpha[deg] linear brush MF\n";
  for (const float64_t deg : angles) {
    const float64_t a{deg * deg_to_rad};
    const Force f{brush(vx, -vx * std::tan(a), vx)};
    std::cout << std::setprecision(0) << deg << std::setprecision(3) << ' ' << (stiffness * a) << ' '
              << f.y << ' ' << magic_formula(a) << '\n';
  }

  std::cout << "kappa Fx Fy (alpha = 4 deg)\n";
  const float64_t vy{-vx * std::tan(4.0 * deg_to_rad)};
  for (const float64_t kappa : kappas) {
    const Force f{brush(vx, vy, vx * (1.0 + kappa))};
    std::cout << std::setprecision(2) << kappa << std::setprecision(3) << ' ' << f.x << ' ' << f.y
              << '\n';
  }
}

}  // namespace tire

int main() {
  try {
    tire::run();
  } catch (...) {
    return 1;
  }
  return 0;
}
```

### 5.2 결과와 검산

두 프로그램의 출력은 같다.

```text
alpha[deg] linear brush MF
1 0.383 0.338 0.366
2 0.765 0.594 0.651
4 1.530 0.907 0.941
8 3.061 1.049 1.048
kappa Fx Fy (alpha = 4 deg)
0.00 0.000 0.907
-0.05 -0.579 0.810
-0.10 -0.859 0.601
-0.20 -0.990 0.346
```

공개 계수를 식에 넣은 계산이며 측정값이 아니다. 초기 기울기와 상한이 같아도 slip angle 2°에서 선형식은 Magic Formula보다 18 %, brush보다 29 % 크다. Slip angle 4°에서 제동 slip을 0.05에서 0.20으로 늘리면 종력이 0.58에서 0.99로 느는 동안 횡력은 0.81에서 0.35로 준다.

구현을 검산할 때는 작은 slip에서 기울기가 $$C_\alpha$$인지, $$\alpha$$의 부호를 바꾸면 $$F_y$$ 부호만 바뀌는지, 어떤 slip에서도 합력이 $$\mu F_z$$를 넘지 않는지 본다.

## 6. 저속 적분

### 6.1 Relaxation length

앞 장까지의 식은 slip이 일정할 때의 힘이다. 실제로는 carcass가 옆으로 휘어야 힘이 전달된다. 타이어의 횡강성을 $$K_y$$[N/m], 휨을 $$y_t$$라 하면 $$F_y=K_yy_t$$다. 휨이 늘어나는 동안 접지면의 slip angle은 $$\alpha-\dot y_t/\lvert v_x\rvert$$로 줄어든다. 이 값에 $$C_\alpha$$를 곱한 힘이 $$K_yy_t$$와 같다고 놓으면 1차 지연이 된다.

$$
\frac{\ell_y}{\lvert v_x\rvert}\,\dot F_y+F_y=C_\alpha\,\alpha,\qquad \ell_y=\frac{C_\alpha}{K_y}
$$

$$\ell_y$$가 relaxation length이고 단위는 m다. 조향각을 계단처럼 바꾸면 바퀴가 $$\ell_y$$만큼 구른 뒤 힘이 정상값의 63 %에 이른다. 시정수 $$\ell_y/\lvert v_x\rvert$$는 속도에 반비례하므로 고속의 완만한 조향에서는 흔히 무시하고, 빠른 조향, ABS, 저속 거동에서는 넣는다. $$C_\alpha$$와 $$K_y$$는 둘 다 바퀴당 값이거나 둘 다 축당 값이어야 한다.

### 6.2 정지 부근의 적분

Slip angle의 분모에는 속도가 있어 정지에 가까워질수록 상태 방정식의 근이 커진다. 선형 bicycle 모델에서 횡속도와 yaw의 감쇠율은 각각 다음 크기이고, 둘 다 속도에 반비례한다.

$$
\frac{C_{\alpha f}+C_{\alpha r}}{m\,v_x},\qquad \frac{l_f^2C_{\alpha f}+l_r^2C_{\alpha r}}{I_z\,v_x}
$$

표 4의 파라미터와 $$I_z=1300$$ kg·m²를 넣어 고유값을 구하면 가장 빠른 근은 1 m/s에서 −350 1/s다. 4차 Runge-Kutta의 안정 한계 $$\lvert\lambda\rvert\Delta t<2.785$$를 적용하면 시간 간격은 8.0 ms보다 짧아야 하고, 0.1 m/s에서는 0.8 ms보다 짧아야 한다. 고정 간격 10 ms를 쓰면 이 차에서는 약 1.3 m/s 아래에서 발산한다.

| 처리 방법 | 장점 | 한계 |
| :---: | --- | --- |
| 분모에 하한 $$\varepsilon$$ | 상태가 늘지 않는다 | 정지 상태의 힘이 속도에 비례해, 경사면에서 차가 서서히 흐른다 |
| 휨 $$y_t$$를 상태로 적분 | 정지 상태의 횡력까지 이어진다 | 바퀴마다 상태가 늘고, 정지 부근의 감쇠와 휨의 상한을 따로 넣어야 한다 |
| 저속에서 kinematic 모델로 전환 | 특이점이 없다 | 전환할 때 상태를 이어 주는 처리가 필요하다 |

_표 8. 정지 부근의 처리 방법._

두 번째 방법은 1차 지연 식을 휨으로 바꿔 쓴다. 바퀴 좌표계의 $$\alpha\approx-v_y/\lvert v_x\rvert$$를 넣으면 속도로 나누는 항이 사라진다.

$$
\dot y_t=-v_y-\frac{\lvert v_x\rvert}{\ell_y}\,y_t,\qquad F_y=F_y\!\left(\frac{y_t}{\ell_y}\right)
$$

우변의 $$F_y(\cdot)$$에는 3장의 정상상태 식을 쓰고, slip angle 자리에 $$y_t/\ell_y$$를 넣는다. $$v_x=0$$이면 $$\dot y_t=-v_y$$라 힘이 포화된 뒤에도 휨이 계속 늘어나므로 상한을 둔다.

세 번째 방법에 쓰는 kinematic bicycle 모델은 [Kinematic bicycle 모델의 유도와 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %})에서 다룬다.

## 정리

- Brush 모델의 횡력은 $$\mu F_z[1-(1-s)^3]$$이며 $$C_\alpha$$와 $$\mu F_z$$ 두 값으로 정해진다.
- Brush 모델은 $$\lvert\tan\alpha\rvert\ge3\mu F_z/C_\alpha$$에서 포화된다.
- Magic Formula는 정점 이후까지 맞출 수 있고, 형상 계수를 정할 시험 데이터가 필요하다. 계수를 옮길 때는 판, 단위, 부호를 맞춘다.
- 공개된 Flat-Trac 시험에서 cornering stiffness는 온도로 20~25 %, 마모로 30 % 바뀌었다.
- 휠 회전을 풀지 않으면 마찰원으로 횡력의 상한만 줄이고, ABS처럼 slip이 필요한 문제에는 combined slip 모델을 쓴다.
- 정지 부근에서는 필요한 적분 간격이 속도에 비례해 짧아진다. 분모 하한, 휨 상태, kinematic 모델 전환 중에서 고른다.

## 참고 자료

- K. B. Singh, S. Sivaramakrishnan, "Extended Pacejka Tire Model for Enhanced Vehicle Stability Control," arXiv:2305.18422. <https://arxiv.org/abs/2305.18422>
- R. Y. Hindiyeh, *Dynamics and Control of Drifting in Automobiles*, Ph.D. dissertation, Stanford University, 2013. <https://ddl.stanford.edu/publications/thesis/dynamics-and-control-drifting-automobiles>
- I. J. M. Besselink, A. J. C. Schmeitz, H. B. Pacejka, "An Improved Magic Formula/Swift Tyre Model That Can Handle Inflation Pressure Changes," *Vehicle System Dynamics*, 48(S1), 337–352, 2010. <https://doi.org/10.1080/00423111003748088>
- M. Althoff, G. Würsching, *CommonRoad: Vehicle Models*. <https://github.com/dawsonc/commonroad-vehicle-models>
- CommonRoad vehicle models 3.0.2, `parameters_tire.yaml`. <https://pypi.org/project/commonroad-vehicle-models/>
- H. B. Pacejka, *Tire and Vehicle Dynamics*, 3rd ed., Butterworth-Heinemann, 2012
- ISO 8855:2011, *Road vehicles — Vehicle dynamics and road-holding ability — Vocabulary*

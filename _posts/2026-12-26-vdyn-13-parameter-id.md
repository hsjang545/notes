---
title: "차량 모델 파라미터 추정과 시험 검증"
title_only: true
description: "질량, 무게중심, yaw 관성, cornering stiffness를 얻는 방법과 주행 자료로 구분할 수 없는 조합을 정리하고, 같은 차에서 시험 방법에 따라 추정값이 달라진 실차 사례를 비교한다."
date: 2026-12-26 19:34:00 +0900
categories: [차량 동역학, 추정과 제어]
tags: [vehicle-dynamics, parameter-identification, least-squares, cornering-stiffness, iso-4138, iso-7401, validation]
series: vdyn
series_order: 13
math: true
---

> **이 글의 내용**
>
> - **목적**: 질량, 무게중심, yaw 관성, cornering stiffness를 얻는 방법과 모델 용도에 맞는 시험을 설명한다.
> - **대상**: 차량 모델의 파라미터를 측정하거나 주행 자료로 추정하는 사람
> - **다루는 내용**
>   1. **권장 시험과 추정 방법**: 모델 용도별 시험과 이유, 방법의 차이와 시험 순서
>   2. **정지 상태의 측정**: 무게중심의 위치와 높이, yaw 관성
>   3. **주행 자료를 이용한 추정**: 정상 선회와 과도 응답에서 얻는 값
>   4. **추정값이 달라지는 원인**: 시험 방법, 구분되지 않는 조합, 측정 오차의 영향
>   5. **검증**: 추정에 쓰지 않은 자료로 확인하는 방법
> - **기준 자료**: ISO 4138, ISO 7401, ISO 10392, 실차의 파라미터와 시험 결과를 실은 논문 5편
{: .prompt-summary }

같은 차의 뒤축 cornering stiffness가 시험 방법에 따라 88 kN/rad와 49 kN/rad로 다르게 나온 사례가 있다. 추정값은 시험 조건에 따라 달라지므로 모델의 용도에 맞는 시험을 골라야 한다.

## 1. 권장 시험과 추정 방법

**질량과 무게중심은 정지 상태에서 측정해 고정하고, cornering stiffness는 모델을 쓰려는 기동과 비슷한 주행 시험에서 구한다. 차로 유지 제어기에는 작은 과도 조향 자료, 정속 선회의 위치 예측에는 정상 선회 자료가 맞는다.** 같은 차에서도 시험 방법에 따라 뒤축 cornering stiffness가 1.8배 달라진 사례가 있다(4.1절).

### 1.1 상황별 권장

| 상황 | 권장 | 이유 |
| --- | :---: | --- |
| 차로 유지 제어기에 넣는다 | 작은 과도 조향 자료 | 쓰려는 기동과 비슷한 시험의 유효값이 맞는다 |
| 정속 선회의 위치를 예측한다 | 정상 선회 자료 | Roll이 유지되는 동안의 유효값이 필요하다 |
| 두 기동에 모두 쓴다 | Roll을 넣은 모델 ([Yaw-roll 모델과 rollover 지표]({% post_url 2026-12-26-vdyn-05-yaw-roll %})) | 2DoF 모델에서는 두 시험의 추정값이 다를 수 있다 |
| Sideslip angle을 측정하지 못한다 | 과도 응답과 출력 오차법 | 조향각, yaw rate, 횡가속도만 쓴다 |
| Yaw 관성을 측정할 장비가 없다 | $$ml_fl_r$$을 초깃값으로 두고 추정 | 논문의 네 차량에서 비가 0.81~1.34로 흩어졌다 |

_표 1. 상황에 따른 시험과 추정 방법._

유효값은 타이어뿐 아니라 현가와 조향계의 영향까지 섞인 추정값이다. 출력 오차법은 모델로 계산한 응답과 측정한 응답의 차이를 줄이는 파라미터를 찾는 방법이다(3.2절). $$ml_fl_r$$은 질량에 무게중심에서 앞축과 뒤축까지의 거리를 곱한 값이다.

두 기동에 모두 쓸 모델이라면 두 시험의 값을 평균하지 않는다. 질량을 먼저 측정하는 이유는 yaw rate와 횡가속도만으로는 질량, yaw 관성, 두 cornering stiffness의 비율만 정해지기 때문이다(4.2절).

### 1.2 측정하는 값과 추정하는 값

2DoF bicycle 모델에 필요한 값은 질량 $$m$$, 무게중심 위치 $$l_f$$와 $$l_r$$, yaw 관성 $$I_z$$, 축당 cornering stiffness $$C_{\alpha f}$$와 $$C_{\alpha r}$$이다 ([2DoF dynamic bicycle 모델과 understeer gradient]({% post_url 2026-12-26-vdyn-03-dynamic-bicycle %})). 정지 상태에서 직접 측정할 수 있는 값은 먼저 측정해 고정하고, 나머지만 주행 자료로 추정한다.

| 파라미터 | 얻는 방법 | 비고 |
| :---: | :---: | --- |
| $$m,\ l_f,\ l_r$$ | 바퀴별 저울 | 시험 때와 같은 탑승·적재 상태로 측정 |
| $$h$$ | 축 들기, 진자 장비 | 현가를 고정하고 측정 |
| $$I_z$$ | 회전 진자, 관성 측정 장비, 주행 자료 추정 | 공개 자료로 초깃값 확인 |
| $$C_{\alpha f},\ C_{\alpha r}$$ | 주행 자료 추정, 타이어 시험 | 주행 추정값은 현가·조향 유연성까지 포함한 유효값 |
| 조향비 | 턴테이블 위에서 조향 휠과 바퀴 각을 함께 측정 | 직진 주행으로 영점 보정 |
| $$K_{us}$$ | 정상 선회 시험 | 두 cornering stiffness의 조합만 정해짐 |

_표 2. 파라미터를 얻는 방법._

타이어 시험기의 cornering stiffness와 주행에서 추정한 값은 뜻이 다르다. 주행에서 추정한 값에는 조향계와 부싱의 변형, roll steer, camber 변화가 모두 섞인다. 이 유효값은 2DoF 모델에 넣기에는 알맞지만, 현가 특성을 따로 모델링한 고차 모델에 넣으면 같은 효과를 두 번 반영하게 된다.

### 1.3 주행 시험과 추정 방법의 차이

정상 선회는 응답이 일정해진 상태를 쓰고, 방정식 오차법과 출력 오차법은 조향이 변하는 과도 응답을 쓴다.

| 항목 | 정상 선회 | 과도 응답, 방정식 오차법 | 과도 응답, 출력 오차법 |
| :---: | --- | :---: | :---: |
| 정해지는 값 | $$K_{us}$$. Sideslip angle을 함께 측정하면 $$C_{\alpha r}$$ | $$C_{\alpha f},\ C_{\alpha r}$$ | $$C_{\alpha f},\ C_{\alpha r},\ I_z$$ |
| Sideslip angle 측정 | $$K_{us}$$만 구하면 필요 없음 | 필요 | 필요 없음 |
| Yaw rate의 미분 | 필요 없음 | 필요 | 필요 없음 |
| 계산 | 횡가속도에 대한 기울기 | 최소제곱 | 반복 계산 |
| 주의할 점 | 두 cornering stiffness의 조합만 정해짐 | Slip angle에 잡음이 있으면 추정값이 0 쪽으로 줄어듦 | 모델에 없는 운동이 파라미터에 흡수됨 |

_표 3. 주행 자료를 쓰는 세 방법의 차이._

### 1.4 시험 표준과 순서

| 표준 | 시험 | 모델 확인에 쓰는 부분 |
| :---: | --- | --- |
| ISO 4138 | 정상 선회(open loop) | $$K_{us}$$, roll gradient, sideslip angle gradient |
| ISO 7401 | 횡 과도 응답(open loop). 스텝, 사인 한 주기, 무작위, 펄스, 연속 사인 | 응답 시간, 초과량, 주파수 응답 |
| ISO 3888-1, 3888-2 | 이중 차로 변경, 장애물 회피 시험로(closed loop) | 큰 입력에서의 확인 |

_표 4. 승용차의 조종 안정성 시험 표준._

ISO 3888의 시험은 시험로의 치수를 정한 것이고 운전자가 경로를 따라간다. 이 자료로 모델을 볼 때는 통과 속도를 맞추는 대신 측정한 조향각을 모델에 넣고 응답을 비교한다.

순서는 정지 상태의 질량과 무게중심, 정상 선회의 $$K_{us}$$, 작은 과도 조향의 cornering stiffness와 yaw 관성, 큰 횡가속도의 비선형 타이어 파라미터 순이다. 단계마다 이미 정한 값은 고정하고, 새로 구한 두 강성으로 계산한 $$K_{us}$$가 정상 선회 결과와 맞는지 확인한다. 표 6처럼 맞지 않으면 모델에 없는 운동이 추정값에 섞였는지 확인한다.

## 2. 정지 상태의 측정

### 2.1 무게중심의 전후 위치

정지한 차량의 앞축 하중을 $$W_f$$라고 하면 뒤축 접지점에 대한 모멘트 평형에서 다음이 나온다.

$$
l_r=\frac{W_f}{mg}L,\qquad l_f=L-l_r
$$

연료, 탑승자, 시험 장비가 바뀌면 값이 달라지므로 시험할 때의 상태로 측정한다.

### 2.2 무게중심의 높이

무게중심 높이는 한 축을 들어 올렸을 때의 하중 변화로 구할 수 있다. 뒤축을 들어 차체가 $$\theta_L$$만큼 기울면 무게중심이 앞으로 옮겨 가 앞축 하중이 $$W_f'$$로 늘어난다.

![뒤축을 들어 무게중심 높이를 구하는 방법](/assets/img/vdyn-13-parameter-id/axle-lift.svg){: width="680" }
_그림 1. 바퀴가 자유롭게 구를 수 있으면 노면 반력은 두 바퀴 중심을 지나는 연직선 위에 있다. 앞이 왼쪽이다._

뒷바퀴 중심에 대한 모멘트 평형을 세운다.

$$
\begin{aligned}
W_f'L\cos\theta_L&=mg\,l_r\cos\theta_L\\[1ex]
&\quad+mg(h-R)\sin\theta_L
\end{aligned}
$$

$$W_f=mgl_r/L$$을 빼고 정리하면

$$
h=R+\frac{L\,(W_f'-W_f)}{mg\tan\theta_L}
$$

이다. $$R$$은 앞뒤가 같은 바퀴 반지름이다. 이 식은 현가 스프링의 변위가 변하지 않고 바퀴가 제동되지 않았다는 조건에서 성립한다. 현가를 고정하지 않으면 앞이 내려앉아 기하가 바뀌고, 브레이크를 채우면 바퀴에 모멘트가 걸려 반력이 바퀴 중심을 지나지 않는다.

이 방법은 하중 오차에 민감하다. 위 식에서 하중 차이를 $$\Delta W$$만큼 틀리면 높이가 $$L\,\Delta W/(mg\tan\theta_L)$$만큼 틀린다. 각도를 크게 하고 여러 각도에서 측정하는 편이 낫다. 측정 절차는 ISO 10392에 정해져 있다.

### 2.3 Yaw 관성

차량을 회전 진동시키면 주기에서 관성을 구할 수 있다. 길이 $$l$$인 줄 세 가닥으로 매단 판에서 줄이 중심으로부터 거리 $$r_p$$에 있으면, 작은 비틀림 진동의 주기 $$T$$는 다음 관계를 만족한다.

$$
I=\frac{m g\,r_p^2T^2}{4\pi^2l}
$$

$$m$$과 $$I$$에는 판이 포함되므로 판만 매달아 측정한 값을 차감하고, 차량 무게중심을 판의 중심에 맞춘다. 주기의 1 % 오차는 2 %의 관성 오차가 된다.

장비가 없으면 초깃값으로 $$I_z\approx ml_fl_r$$을 쓴다. 차량을 두 축 위의 점질량으로 바꾼 것과 같은 값이다. 논문에 실린 네 차량과 비교하면 다음과 같다.

| 차량 | $$ml_fl_r$$ | 논문의 $$I_z$$ | 비 |
| :---: | :---: | :---: | :---: |
| Nissan Leaf(Aertssen 등) | 2850 | 2925 | 0.97 |
| Audi A6 Avant(Bou Ghosn 등) | 2824 | 2924 | 0.97 |
| Mercury Tracer(Hamblin 등) | 1494 | 1850 | 0.81 |
| Compact SUV(Viehweger 등) | 4343 | 3231 | 1.34 |

_표 5. 단위는 kg m². $$ml_fl_r$$은 각 논문의 질량과 무게중심 위치로 계산했다. Leaf와 Tracer의 $$I_z$$는 논문이 다른 자료에서 인용한 값이다._

앞의 두 대는 3 % 안에서 맞지만 뒤의 두 대는 20~30 % 어긋난다. 초깃값으로만 쓰고 추정하거나 측정한 값으로 바꾼다.

## 3. 주행 자료를 이용한 추정

### 3.1 정상 선회와 understeer gradient

정상 선회에서는 $$\delta=L/R_c+K_{us}a_y$$가 성립한다. $$\delta-L/R_c$$를 횡가속도에 대해 그리면 기울기가 $$K_{us}$$다. 선회 반경은 $$R_c=v_x/r$$로 구한다. 승용차의 정상 선회 시험은 ISO 4138에 정해져 있고 반경, 속도, 조향각 가운데 하나를 고정한다. 반경을 고정하면 $$L/R_c$$가 상수라 축거와 yaw rate 오차의 영향을 적게 받는다. 횡가속도가 커지면 타이어가 포화해 기울기가 변하므로 적합한 횡가속도 구간을 함께 적는다.

정상 선회의 조향각만으로는 두 cornering stiffness를 따로 구할 수 없다.

$$
K_{us}=\frac{m}{L}\left(\frac{l_r}{C_{\alpha f}}-\frac{l_f}{C_{\alpha r}}\right)
$$

이 값을 같게 유지하는 $$(C_{\alpha f},C_{\alpha r})$$의 조합이 무수히 많다. Sideslip angle $$\beta$$를 함께 측정하면 뒤축이 분리된다. 정상상태의 뒤축 횡력은 $$ml_fa_y/L$$이고 slip angle은 $$\alpha_r=l_rr/v_x-\beta$$이므로 둘의 비가 $$C_{\alpha r}$$이다. $$\beta$$는 안테나 두 개를 쓰는 위성항법 수신기나 광학식 속도 센서로 측정한다 ([GNSS/INS의 single antenna와 dual antenna 선택]({% post_url 2026-12-26-sensor-12-gnss-dual-antenna %})).

$$\beta$$의 영점을 믿기 어렵다면 $$\beta=0$$이 되는 속도 $$V_0$$를 찾는 방법이 있다. 원 위에서 속도를 천천히 올리면 sideslip angle의 부호가 바뀌는 순간이 있고, 이때 $$l_r/R_c=ml_fV_0^2/(LR_cC_{\alpha r})$$이므로 반경과 상관없이

$$
C_{\alpha r}=\frac{ml_fV_0^2}{l_rL}=\frac{W_rV_0^2}{l_rg}
$$

가 된다. $$W_r$$은 뒤축 하중이다.

### 3.2 과도 응답

조향이 변하는 자료에서는 두 강성과 yaw 관성이 응답에 서로 다르게 영향을 주므로 구분된다(4.2절). 추정 방법은 방정식 오차법과 출력 오차법으로 나뉜다.

**방정식 오차법**은 운동방정식을 파라미터의 1차식으로 놓고 최소제곱을 푼다. 축의 횡력을 가속도로 표현하면 다음과 같다.

$$
\begin{aligned}
\frac{l_rma_y+I_z\dot r}{L}&=C_{\alpha f}\alpha_f\\[1ex]
\frac{l_fma_y-I_z\dot r}{L}&=C_{\alpha r}\alpha_r
\end{aligned}
$$

계산은 간단하지만 $$\dot r$$을 미분으로 구해야 하고 slip angle에 $$\beta$$가 필요하다. 회귀 변수인 slip angle에 잡음이 있으면 추정값이 0 쪽으로 줄어든다.

**출력 오차법**은 조향각만 모델에 넣어 응답을 계산하고, 측정한 출력과의 차이를 줄이는 파라미터를 찾는다.

$$
\begin{aligned}
\min_{\mathbf{q}}\ J&=\sum_k\left(\frac{r_k-\hat r_k(\mathbf{q})}{\sigma_r}\right)^2\\[1ex]
&\quad+\sum_k\left(\frac{a_{y,k}-\hat a_{y,k}(\mathbf{q})}{\sigma_a}\right)^2\\[1ex]
\mathbf{q}&=[C_{\alpha f},\,C_{\alpha r},\,I_z]
\end{aligned}
$$

$$\sigma_r$$과 $$\sigma_a$$는 센서 잡음의 표준편차로, 단위가 다른 두 출력의 비중을 맞춘다. 미분과 sideslip angle 측정이 필요 없는 대신 반복 계산이 들어가고, 모델에 없는 운동이 있으면 그 영향이 파라미터에 흡수된다.

Aertssen 등은 Nissan Leaf에 방정식 오차법을 썼다. 바퀴별 저울, 축 들기, 턴테이블로 기하와 조향비를 정하고, 축의 횡력은 힘과 yaw moment 균형에서, slip angle은 GNSS-INS 속도에서 구했다. 저속과 거의 직진인 구간, 횡가속도 4 m/s²를 넘는 구간을 버린 뒤 $$\lvert\alpha\rvert\le2^\circ$$에서 회귀한 기울기가 앞 70, 뒤 106 kN/rad다. 직진 구간은 slip angle이 작아 잡음의 비중이 크고, 횡가속도가 큰 구간은 타이어의 비선형성이 강성에 섞이므로 제외한다.

## 4. 추정값이 달라지는 원인

### 4.1 같은 차에서 갈린 추정값

Hamblin 등은 1992년형 Mercury Tracer에 GNSS-INS를 달고 두 가지 방법으로 cornering stiffness를 구했다. 하나는 25 mph에서 사인 조향을 준 주파수 응답의 DC 이득이고, 다른 하나는 원형 시험로의 정상 선회다. 정상 선회에서는 $$V_0=14.1$$ m/s로 뒤축을 정하고, 앞축은 그 순간의 조향각 또는 $$K_{us}$$로 정했다.

| 방법 | $$C_{\alpha f}$$ | $$C_{\alpha r}$$ | 두 값으로 계산한 $$K_{us}$$ |
| :---: | :---: | :---: | :---: |
| 사인 조향, DC 이득 | 83014 | 88385 | 0.0336 rad/g |
| 정상 선회, $$V_0$$와 조향각 | 57700 | 49300 | 0.0332 rad/g |
| 정상 선회, $$V_0$$와 $$K_{us}$$ | 68400 | 49300 | 0.016 rad/g(측정값) |

_표 6. 축당 cornering stiffness[N/rad]. 앞의 두 줄의 $$K_{us}$$는 논문의 축 하중으로 계산했다._

뒤축 값은 방법에 따라 1.8배 차이가 난다. 사인 조향에서 구한 값은 사인 응답과 roll이 작은 차로 변경을 잘 재현했지만 정상 선회와는 크게 어긋났다. 정상 선회에서 구한 값은 그 반대였다. 저자들은 정상 선회에서 차체가 계속 기울어 있는 동안 생기는 camber thrust와 roll steer를 원인으로 추정하고 roll에 따른 타이어 힘을 모델에 더했다. 2DoF 모델에는 roll이 없으므로 그 효과가 cornering stiffness에 흡수된다. Roll을 넣은 모델은 [Yaw-roll 모델과 rollover 지표]({% post_url 2026-12-26-vdyn-05-yaw-roll %})에서 다룬다.

### 4.2 구분되지 않는 조합

Bicycle 모델의 두 식을 질량으로 나누면 네 파라미터는 비율로만 나타난다.

$$
\begin{aligned}
\dot v_y+v_xr&=\frac{C_{\alpha f}}{m}\alpha_f+\frac{C_{\alpha r}}{m}\alpha_r\\[1ex]
\frac{I_z}{m}\dot r&=l_f\frac{C_{\alpha f}}{m}\alpha_f-l_r\frac{C_{\alpha r}}{m}\alpha_r
\end{aligned}
$$

Slip angle은 $$\alpha_f=\delta-(v_y+l_fr)/v_x$$, $$\alpha_r=-(v_y-l_rr)/v_x$$라서 네 파라미터가 들어 있지 않다. 질량, yaw 관성, 두 cornering stiffness에 같은 수를 곱해도 식이 그대로이므로 yaw rate, 횡가속도, sideslip angle의 응답이 모두 같다. 이 자료로 네 값을 모두 정할 수는 없다.

비율 세 개는 조향이 충분히 변하는 자료에서 하나로 정해진다. 조향 스텝 직후의 횡가속도에서 $$C_{\alpha f}/m$$, yaw 각가속도에서 $$l_fC_{\alpha f}/I_z$$가 나오므로 $$I_z/m$$도 정해진다. 남은 $$C_{\alpha r}/m$$은 두 특성근의 합에서 나온다.

$$
\begin{aligned}
\lambda_1+\lambda_2&=-\frac{C_{\alpha f}+C_{\alpha r}}{mv_x}\\[1ex]
&\quad-\frac{l_f^2C_{\alpha f}+l_r^2C_{\alpha r}}{I_zv_x}
\end{aligned}
$$

정상 선회에서는 $$\dot v_y=\dot r=0$$이라 $$I_z$$가 식에서 사라지고, 조향각과 yaw rate의 비에는 두 강성이 $$K_{us}$$로만 들어간다.

질량을 10 % 크게 넣으면 추정한 강성과 관성도 10 % 커지지만 적합 잔차는 변하지 않는다. 그래서 질량은 저울로 측정해 고정한다.

아래 프로그램은 앞의 식들을 공개된 값으로 확인한다. Mercury Tracer의 축 하중에서 무게중심 위치와 cornering stiffness를 다시 구하고, 표 6의 $$K_{us}$$와 표 5의 관성을 계산한다. 마지막으로 Nissan Leaf의 네 파라미터에 1.1을 곱했을 때 yaw rate 이득과 특성근이 그대로인지 본다.

```python
"""공개된 시험 값으로 축 하중, 정상 선회, 구분되지 않는 조합을 계산한다."""
import cmath

G = 9.81
W_F, W_R, L_T = 6339.0, 3781.0, 2.49  # Mercury Tracer 축 하중 [N], 축거 [m]
SETS = (("sine DC gain", 83014.0, 88385.0), ("circle, steer", 57700.0, 49300.0))
CARS = (("Leaf", 1590.0, 1.176, 1.524, 2925.0), ("A6", 1578.0, 1.134, 1.578, 2924.0),
        ("Tracer", 1030.0, 0.93, 1.56, 1850.0), ("SUV", 2442.0, 1.439, 1.236, 3231.0))


def bicycle(m, i_z, c_f, c_r, l_f, l_r, v):
    """정상상태 yaw rate 이득과 특성근 하나."""
    k_us = m / (l_f + l_r) * ((l_r / c_f) - (l_f / c_r))
    a11 = -(c_f + c_r) / (m * v)
    a12 = -v - (((l_f * c_f) - (l_r * c_r)) / (m * v))
    a21 = -((l_f * c_f) - (l_r * c_r)) / (i_z * v)
    a22 = -((l_f * l_f * c_f) + (l_r * l_r * c_r)) / (i_z * v)
    trace, det = a11 + a22, (a11 * a22) - (a12 * a21)
    return v / (l_f + l_r + (k_us * v * v)), (trace + cmath.sqrt((trace * trace) - (4 * det))) / 2


l_r = L_T * W_F / (W_F + W_R)
print(f"Tracer: l_f {L_T - l_r:.3f} m, l_r {l_r:.3f} m")
c_r = W_R * 14.1**2 / (l_r * G)
c_f = W_F / (0.016 + (W_R / 49300.0))
print(f"zero sideslip at 14.1 m/s: C_r {c_r:.0f} N/rad, C_f from K_us {c_f:.0f} N/rad")
for name, front, rear in SETS:
    print(f"K_us ({name}): {(W_F / front) - (W_R / rear):.4f} rad/g")
for name, m, a, b, i_z in CARS:
    print(f"{name}: m l_f l_r = {m * a * b:.0f} kg m^2, ratio {m * a * b / i_z:.2f}")
for k in (1.0, 1.1):
    gain, root = bicycle(k * 1590.0, k * 2925.0, k * 70000.0, k * 106000.0, 1.176, 1.524, 15.0)
    print(f"scale {k:.1f}: gain {gain:.4f} 1/s, root {root.real:.4f} + {root.imag:.4f}j 1/s")
```

{% raw %}
```cpp
#include <array>
#include <cmath>
#include <complex>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace ident {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t));
static_assert(std::numeric_limits<float64_t>::is_iec559);

constexpr float64_t g{9.81};
constexpr float64_t w_f{6339.0};
constexpr float64_t w_r{3781.0};
constexpr float64_t tracer_wheelbase{2.49};

struct TireSet {
  const char* name;
  float64_t c_f;
  float64_t c_r;
};

struct Car {
  const char* name;
  float64_t m;
  float64_t l_f;
  float64_t l_r;
  float64_t i_z;
};

struct Response {
  float64_t gain{0.0};
  std::complex<float64_t> root{};
};

constexpr std::array<TireSet, 2U> tire_sets{
    {{"sine DC gain", 83014.0, 88385.0}, {"circle, steer", 57700.0, 49300.0}}};
constexpr std::array<Car, 4U> cars{{{"Leaf", 1590.0, 1.176, 1.524, 2925.0},
                                    {"A6", 1578.0, 1.134, 1.578, 2924.0},
                                    {"Tracer", 1030.0, 0.93, 1.56, 1850.0},
                                    {"SUV", 2442.0, 1.439, 1.236, 3231.0}}};

// 정상상태 yaw rate 이득과 특성근 하나
[[nodiscard]] inline Response bicycle(const Car& car, const float64_t c_f, const float64_t c_r,
                               const float64_t v) {
  const float64_t wheelbase{car.l_f + car.l_r};
  const float64_t k_us{(car.m / wheelbase) * ((car.l_r / c_f) - (car.l_f / c_r))};
  const float64_t n{(car.l_f * c_f) - (car.l_r * c_r)};
  const float64_t a11{-(c_f + c_r) / (car.m * v)};
  const float64_t a12{-v - (n / (car.m * v))};
  const float64_t a21{-n / (car.i_z * v)};
  const float64_t a22{-((car.l_f * car.l_f * c_f) + (car.l_r * car.l_r * c_r)) / (car.i_z * v)};
  const float64_t trace{a11 + a22};
  const float64_t det{(a11 * a22) - (a12 * a21)};
  const std::complex<float64_t> disc{(trace * trace) - (4.0 * det), 0.0};
  return Response{v / (wheelbase + (k_us * v * v)), (trace + std::sqrt(disc)) / 2.0};
}

}  // namespace ident

int main() {
  std::int32_t status{0};
  try {
    std::cout << std::fixed << std::setprecision(3);
    constexpr ident::float64_t l_r{(ident::tracer_wheelbase * ident::w_f) / (ident::w_f + ident::w_r)};
    std::cout << "Tracer: l_f " << (ident::tracer_wheelbase - l_r) << " m, l_r " << l_r << " m\n";
    constexpr ident::float64_t c_r{(ident::w_r * 14.1 * 14.1) / (l_r * ident::g)};
    constexpr ident::float64_t c_f{ident::w_f / (0.016 + (ident::w_r / 49300.0))};
    std::cout << std::setprecision(0) << "zero sideslip at 14.1 m/s: C_r " << c_r
              << " N/rad, C_f from K_us " << c_f << " N/rad\n"
              << std::setprecision(4);
    for (const ident::TireSet& set : ident::tire_sets) {
      std::cout << "K_us (" << set.name
                << "): " << ((ident::w_f / set.c_f) - (ident::w_r / set.c_r)) << " rad/g\n";
    }
    for (const ident::Car& car : ident::cars) {
      const ident::float64_t estimate{car.m * car.l_f * car.l_r};
      std::cout << car.name << ": m l_f l_r = " << std::setprecision(0) << estimate
                << " kg m^2, ratio " << std::setprecision(2) << (estimate / car.i_z) << '\n';
    }
    constexpr std::array<ident::float64_t, 2U> scales{1.0, 1.1};
    for (const ident::float64_t k : scales) {
      const ident::Car leaf{"Leaf", k * 1590.0, 1.176, 1.524, k * 2925.0};
      const ident::Response out{ident::bicycle(leaf, k * 70000.0, k * 106000.0, 15.0)};
      std::cout << "scale " << std::setprecision(1) << k << ": gain " << std::setprecision(4)
                << out.gain << " 1/s, root " << out.root.real() << " + " << out.root.imag()
                << "j 1/s\n";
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
Tracer: l_f 0.930 m, l_r 1.560 m
zero sideslip at 14.1 m/s: C_r 49129 N/rad, C_f from K_us 68387 N/rad
K_us (sine DC gain): 0.0336 rad/g
K_us (circle, steer): 0.0332 rad/g
Leaf: m l_f l_r = 2850 kg m^2, ratio 0.97
A6: m l_f l_r = 2824 kg m^2, ratio 0.97
Tracer: m l_f l_r = 1494 kg m^2, ratio 0.81
SUV: m l_f l_r = 4343 kg m^2, ratio 1.34
scale 1.0: gain 3.6455 1/s, root -7.5986 + 4.5868j 1/s
scale 1.1: gain 3.6455 1/s, root -7.5986 + 4.5868j 1/s
```

축 하중만으로 구한 $$l_f$$와 $$l_r$$, $$V_0$$로 구한 뒤축 강성(논문 값 49300), $$K_{us}$$로 구한 앞축 강성(논문 값 68400)이 모두 논문과 맞는다. 반면 두 방법의 강성 조합이 내는 $$K_{us}$$는 약 0.033 rad/g로, 조향각 기울기에서 직접 측정한 0.016 rad/g의 두 배다. 강성 두 개를 구한 뒤에도 $$K_{us}$$를 따로 측정해 대조한다. 마지막 두 줄은 네 파라미터를 함께 10 % 키워도 이득과 특성근이 같다는 것을 보여 준다.

### 4.3 추정값을 치우치게 하는 요인

잡음은 자료를 늘리면 줄지만 다음 오차는 그대로 파라미터에 들어간다.

- **센서 위치와 기울기.** 무게중심보다 $$x_s$$만큼 앞에 있는 센서가 roll angle $$\phi$$인 차체에서 측정하는 횡가속도는 작은 각도에서 $$a_{y,\text{측정}}\approx a_y+x_s\dot r+g\phi$$다. 높이 차이에 의한 $$\dot p$$ 항은 생략했다. 정상 선회에서 $$\phi=K_\text{roll}a_y$$이면 측정값은 $$1+gK_\text{roll}$$배가 되고 $$K_{us}$$는 그만큼 작게 나온다.
- **시각 차이.** 조향각과 관성 센서가 서로 다른 버스나 컴퓨터에 기록되면 상대 지연이 응답 시간의 차이로 나타나 yaw 관성과 강성의 추정값에 섞인다. 추정 전에 시각 차이를 먼저 확인한다.
- **영점과 횡경사.** 조향각 영점은 상수 편향을 만든다. Leaf의 조향 휠은 직진 자료로 구한 영점이 -2.7°였다. 좌우 선회를 모두 하고 노면의 양방향에서 반복해 평균한다.
- **모델에 없는 운동.** 4.1절의 사례처럼 roll과 compliance가 유효값에 흡수된다. 조향 진폭과 주파수 범위를 바꿔 다시 추정했을 때 값이 달라지는지 확인한다.

## 5. 검증

검증은 추정에 쓰지 않은 자료로 한다. 널리 쓰는 지표는 측정 범위로 나눈 제곱평균제곱근 오차다.

$$
\begin{aligned}
\mathrm{RMSE}&=\sqrt{\frac{1}{N}\sum_{k=1}^{N}(\hat y_k-y_k)^2}\\[1ex]
\mathrm{NRMSE}&=\frac{\mathrm{RMSE}}{\max(y)-\min(y)}
\end{aligned}
$$

이 값 하나로는 오차의 종류를 알 수 없다. 이득이 틀리면 $$K_{us}$$, 이득은 맞고 응답 시간이 틀리면 yaw 관성이나 cornering stiffness의 전체 크기, 시간축으로 일정하게 밀리면 동기화를 의심한다.

복잡한 모델의 검증 오차가 항상 작지는 않다. Hernandez Vicente 등은 Lancia Delta로 공도 108 km를 달려 2501초로 추정하고 2383초로 검증했다. 검증 구간의 yaw rate 적합도는 비선형 물리 모델이 43.0 %, 선형 물리 모델이 62.5 %, 자료에서 바로 식별한 2차 선형 모델이 63.5 %였다. 종방향 속도는 반대로 비선형 68.9 %, 선형 3.4 %였다. 적합도는 100 %에 가까울수록 측정값과 잘 맞는다. Nissan Leaf에서도 정상 선회 약 6 m/s²의 5초 횡위치 예측 오차가 선형 모델 0.46 m, Magic Formula를 쓴 비선형 모델 0.68 m였다. 저자들은 시험기에서 구한 마찰이 실제 노면과 같다고 가정한 점과 조향계의 변형을 제외한 점을 원인으로 들었다. 모델별 용도와 차이는 [차량 동역학 모델의 DoF별 구분과 선택]({% post_url 2027-01-01-vdyn-00-map %})에 정리했다.

> 적합이 좋은데 추정한 yaw 관성이나 cornering stiffness가 비슷한 차량의 자료에서 크게 벗어나면, 받아들이기 전에 질량, 가속도계 위치, 조향비, 시각 차이를 차례로 확인한다.
{: .prompt-tip }

추정값은 시험 조건에서만 맞는다. 타이어 공기압과 온도, 마모, 적재가 달라지면 cornering stiffness가 변한다. 마른 노면의 작은 조향 자료에는 최대 마찰계수에 대한 정보가 거의 없으므로, 이 자료로 마찰계수까지 추정한 값은 쓰지 않는다.

## 정리

- 질량과 무게중심은 측정해 고정한다. Yaw rate와 횡가속도만으로는 질량, 관성, 강성의 비율만 정해진다.
- 정상 선회는 $$K_{us}$$를, 과도 조향은 두 cornering stiffness와 yaw 관성을 정한다.
- 같은 차에서도 시험 방법에 따라 뒤축 강성이 1.8배 달라진 사례가 있다. 쓰려는 기동과 비슷한 시험에서 유효값을 구한다.
- $$I_z\approx ml_fl_r$$은 초깃값으로만 쓴다. 논문의 네 차량에서 비가 0.81~1.34였다.
- 검증은 추정에 쓰지 않은 자료로 하고, 이득, 응답 시간, 지연을 나누어 본다.

## 참고 자료

- B. C. Hamblin, R. D. Martini, J. T. Cameron, S. N. Brennan, "Low-Order Modeling of Vehicle Roll Dynamics," American Control Conference, 2006. [저자 공개본](https://www.me.psu.edu/toboldlygo/Publications/Conferences/2006_Hamblin_LowOrderModelingOfVehicleRollDynamics.pdf)
- A. J. Aertssen 외, "Short-Horizon Position Accuracy of Single-Track Models: Implications for Motion Planning of Autonomous Vehicles," 2026. [arXiv:2606.14216](https://arxiv.org/abs/2606.14216)
- B. A. Hernandez Vicente, S. S. James, S. R. Anderson, "Linear System Identification Versus Physical Modeling of Lateral-Longitudinal Vehicle Dynamics," *IEEE Transactions on Control Systems Technology*, 29(3), 1380–1387, 2021. [공개본](https://eprints.whiterose.ac.uk/163604/)
- A. Bou Ghosn, P. Polack, A. de La Fortelle, "Model Validity in Observers: When to Increase the Complexity of Your Model?," 2025. [arXiv:2502.05479](https://arxiv.org/abs/2502.05479)
- M. Viehweger 외, "Vehicle State and Tyre Force Estimation: Demonstrations and Guidelines," 2019. [공개본](https://lirias.kuleuven.be/retrieve/559407)
- ISO 4138, *Passenger cars — Steady-state circular driving behaviour — Open-loop test methods*
- ISO 3888-1, ISO 3888-2, *Passenger cars — Test track for a severe lane-change manoeuvre*
- ISO 7401, *Road vehicles — Lateral transient response test methods — Open-loop test methods*
- ISO 10392, *Road vehicles — Determination of centre of gravity*

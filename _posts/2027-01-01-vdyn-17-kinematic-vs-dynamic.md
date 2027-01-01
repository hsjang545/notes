---
title: "Kinematic 모델과 Dynamic 모델의 차이"
description: "힘을 계산하지 않는 kinematic 모델과 타이어 힘에서 가속도를 구하는 dynamic 모델의 원리, 식, 예측 결과를 비교하고, 두 모델의 선택 기준과 저속에서 전환하는 방법을 설명한다."
date: 2027-01-01 20:30:00 +0900
categories: [차량 동역학, 모델 개요]
tags: [vehicle-model, kinematic-model, dynamic-model, bicycle-model, slip-angle, model-selection]
series: vdyn
series_order: 17
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: Kinematic 모델과 dynamic 모델의 차이, 선택 기준, 저속에서의 전환 방법을 설명한다.
> - **대상**: Path planning, 예측, 제어에 쓸 차량 모델을 처음 정하는 사람
> - **다루는 내용**
>   1. **두 모델을 구분하는 이유와 선택 기준**: 배경, 두 모델의 뜻, 장단점, 권장
>   2. **타이어의 미끄러짐과 slip angle**: 계산 순서의 차이, 타이어와 차체의 slip angle
>   3. **운동방정식의 비교**: 두 모델의 식과 필요한 값
>   4. **예측 결과의 차이**: 속도에 따른 차이, 조향 직후의 반응, 실차 시험, 상황별 선택
>   5. **저속에서의 모델 전환**: dynamic 모델을 정지 부근에서 그대로 쓸 수 없는 이유와 전환 방법, 코드
> - **기준 자료**: Kong 등(2015)과 Aertssen 등(2026)의 실차 시험, Kabzan 등(2019)의 전환 방법
{: .prompt-summary }

## 1. 두 모델을 구분하는 이유와 선택 기준

### 1.1 배경과 중요성

자율주행 차량은 몇 초 뒤의 위치를 예측하면서 경로와 조향을 정한다. 예측에는 핸들을 돌렸을 때 차가 어디로 가는지 계산하는 차량 모델이 필요하다.

주차할 때처럼 느리게 움직이면 바퀴는 거의 향한 방향 그대로 굴러간다. 속도가 높아지면 타이어가 옆으로 조금씩 미끄러지므로, 핸들을 같은 만큼 돌려도 차가 도는 정도가 달라질 수 있다. 이 현상을 뺀 모델로 빠른 선회를 예측하면 계산한 경로와 실제 경로가 어긋난다. 반대로 이 현상을 넣은 모델은 보통 속도로 나누는 식을 쓰므로, 정지한 차에는 그대로 쓸 수 없다. 따라서 모델을 정하기 전에 두 모델의 차이를 알아야 한다.

### 1.2 두 모델의 뜻과 장단점

> **두 모델의 차이는 힘에서 가속도를 구하는지에 있다. 차가 선회할 때 이 차이는 타이어 slip angle을 고려하는지로 나타난다.**
>
> - **Kinematic 모델**: 타이어의 힘과 차량의 질량을 고려하지 않는다. 타이어 slip angle을 0으로 두어, 각 바퀴가 향한 방향으로만 움직인다고 가정한다.
> - **Dynamic 모델**: 타이어 slip angle에서 타이어가 옆으로 내는 힘을 구한다. 이 힘과 차량의 질량, 관성 모멘트에서 가속도를 계산한다.
{: .prompt-info }

타이어 slip angle은 바퀴가 향한 방향과 바퀴가 실제로 움직이는 방향 사이의 각이다. 타이어가 옆으로 힘을 내면 고무가 변형되면서 이 각이 생긴다. 따라서 slip angle이 있다고 해서 타이어 전체가 노면에서 미끄러지는 것은 아니다. 이 글에서는 바퀴가 향한 방향에서 벗어나 움직이는 것을 미끄러짐이라고 한다.

두 모델은 필요한 값과 사용할 수 있는 속도도 다르다.

- **Kinematic 모델**은 속도, 바퀴가 향한 방향, 차량의 치수만 사용한다. 측정할 값이 적고 정지 상태에서도 계산할 수 있다. 속도가 높아질수록 오차가 커진다.
- **Dynamic 모델**은 속도에 따라 달라지는 반응을 나타낼 수 있다. 차량의 질량과, 타이어가 미끄러질 때 내는 힘의 크기를 알아야 한다. 정지 부근에서는 별도의 처리가 필요하다(5장).

### 1.3 Kinematic 모델과 dynamic 모델의 선택

**주차와 저속의 path planning(경로 계획)에는 kinematic 모델을, 속도가 높은 구간의 조향 제어와 안정성 해석에는 dynamic 모델을 권장한다.** 저속에서는 선회에 필요한 힘이 작아 타이어의 미끄러짐도 작다. 그래서 측정하기 어려운 타이어의 값 없이도 움직임을 예측할 수 있다. 안정성 해석은 차가 미끄러져 돌지 않는지 확인하는 일이므로 타이어의 힘이 필요하다.

경계가 되는 속도는 차량과 허용 오차에 따라 다르다. 이 글에서 계산하는 차량은 약 4.6 m/s부터 두 모델이 계산한 회전 속도의 차이가 5 %를 넘는다 ([차량 모델의 종류와 DoF별 선택 기준]({% post_url 2027-01-01-vdyn-00-map %})). 상황별 기준은 4.4절에 있다.

정지 상태부터 고속까지 한 번에 다뤄야 하면 저속에서는 kinematic 모델을, 그보다 높은 속도에서는 dynamic 모델을 쓰고 그 사이에서 전환한다(5장).

## 2. 타이어의 미끄러짐과 slip angle

### 2.1 계산 순서의 차이

다음 그림은 좌우 바퀴를 하나로 합친 bicycle 모델로 두 모델의 가정을 나타낸 것이다. Kinematic 모델은 바퀴가 자신이 향한 방향으로만 움직인다고 가정한다. Dynamic 모델에서는 차가 선회할 때 바퀴가 향한 방향과 실제로 움직이는 방향이 다를 수 있다.

![Kinematic 모델과 dynamic 모델에서 본 바퀴의 속도](/assets/img/vdyn-17-kinematic-vs-dynamic/concept.svg){: width="860" }
_그림 1. 왼쪽으로 선회하는 bicycle 모델. 점선은 바퀴가 향한 방향이며, 뒷바퀴의 점선은 차체 선과 겹친다. $$\alpha_f$$와 $$\alpha_r$$은 앞바퀴와 뒷바퀴의 slip angle, $$F_{yf}$$와 $$F_{yr}$$은 lateral force, CG는 무게중심이다._

그림에서 바퀴가 향한 방향과 속도 방향 사이의 각이 **타이어 slip angle**이다. 타이어 slip angle이 생기면 타이어의 고무가 옆으로 변형되면서 차를 옆으로 미는 힘이 생긴다. 이 힘이 lateral force(횡력)이며, 차는 이 힘으로 선회한다.

두 모델은 yaw rate를 구하는 순서가 다르다. Yaw rate는 차를 위에서 볼 때 회전하는 속도다. 그림의 steering angle(조향각)은 차체의 앞쪽에 대해 앞바퀴가 돌아간 각이고, lateral velocity(횡속도)는 CG가 옆으로 움직이는 속도다.

```mermaid
flowchart TD
    A[속도, steering angle] --> K[바퀴 방향과 치수의<br/>기하 관계]
    K --> R1[Yaw rate]
    B[속도, steering angle] --> S[타이어 slip angle]
    S --> F[Lateral force]
    F --> C[가속도]
    C --> R2[Lateral velocity,<br/>yaw rate]
    R2 -- 다음 계산 --> S
```

_그림 2. Yaw rate를 구하는 순서. 왼쪽은 kinematic 모델, 오른쪽은 dynamic 모델이다._

Kinematic 모델은 속도와 steering angle에서 yaw rate를 바로 구한다. Dynamic 모델은 힘에서 가속도를 구하고, 가속도를 시간에 따라 더해 lateral velocity와 yaw rate를 구한다. 이 두 값은 다음 계산의 타이어 slip angle에 쓰인다. 그래서 steering angle을 갑자기 바꾸면 dynamic 모델의 yaw rate는 시간을 두고 변한다(4.2절).

### 2.2 타이어 slip angle과 차체 slip angle

Slip angle이라는 이름은 두 가지 각에 쓰인다. **타이어 slip angle $$\alpha$$는 바퀴마다 정해지고, 차체 slip angle $$\beta$$는 차체의 한 점에서 정해진다.** 차체 slip angle은 차체의 앞쪽 방향과 CG가 실제로 움직이는 방향 사이의 각이며, sideslip angle이라고도 한다.

![타이어 slip angle과 kinematic 모델의 차체 slip angle](/assets/img/vdyn-17-kinematic-vs-dynamic/slip-angles.svg){: width="860" }
_그림 3. 왼쪽은 바퀴 하나의 타이어 slip angle이다. 오른쪽은 kinematic 모델이며, 두 바퀴의 타이어 slip angle이 0이어도 CG의 속도는 차체의 앞쪽과 $$\beta$$만큼 다르다._

Kinematic 모델은 타이어 slip angle을 0으로 가정한다. 그러나 **kinematic 모델에서도 차체 slip angle은 0이 아닐 수 있다.** 이 가정에서는 뒷바퀴가 옆으로 미끄러지지 않으므로 뒤축 중심이 차체의 앞쪽으로 움직인다. 차가 선회하면 그보다 앞에 있는 CG는 옆으로도 움직인다. 이때 CG의 차체 slip angle은 다음과 같다.

$$
\beta=\arctan\!\left(\frac{l_r}{L}\tan\delta\right)
$$

$$l_r$$은 뒤축에서 CG까지의 거리, $$L$$은 앞축과 뒤축 사이의 거리인 wheelbase(축거), $$\delta$$는 앞바퀴의 steering angle이다. 식에 속도가 없으므로 steering angle이 같으면 kinematic 모델의 $$\beta$$는 속도가 변해도 같다. Dynamic 모델에서는 속도가 높아질수록 선회에 필요한 lateral force가 커지고 뒷바퀴의 slip angle도 커진다. 그래서 같은 steering angle에서도 속도에 따라 $$\beta$$가 달라진다.

이 글에서는 왼쪽으로 선회할 때를 기준으로 부호를 정한다. 타이어 slip angle은 바퀴의 속도가 바퀴 방향의 오른쪽을 향할 때 양수이고, 차체 slip angle은 CG의 속도가 차체 앞쪽의 왼쪽을 향할 때 양수다.

| 항목 | 타이어 slip angle $$\alpha$$ | 차체 slip angle $$\beta$$ |
| :---: | :---: | :---: |
| 기준 방향 | 바퀴가 향한 방향 | 차체의 앞쪽 |
| 비교하는 방향 | 바퀴의 속도 방향 | CG의 속도 방향 |
| Kinematic 모델 | 0 | Steering angle과 치수로 계산 |
| Dynamic 모델 | Lateral force 계산에 사용 | 속도에 따라 변화 |
| 양의 방향 | 속도가 바퀴 방향의 오른쪽 | 속도가 차체 앞쪽의 왼쪽 |

_표 1. 타이어 slip angle과 차체 slip angle의 차이._

## 3. 운동방정식의 비교

두 모델의 식은 모두 bicycle 모델을 기준으로 한다. $$V$$는 차체의 앞쪽 방향 속도이고 $$r$$은 yaw rate다. Kinematic 모델에서 $$V$$는 뒤축 중심의 속도와 같다. 왼쪽으로 향하는 속도와 힘, 반시계 방향의 각과 회전을 양수로 한다.

### 3.1 Kinematic 모델

Kinematic 모델은 속도, steering angle, wheelbase에서 yaw rate를 구한다.

$$
r=\frac{V}{L}\tan\delta
$$

식에 질량과 힘이 없다. 따라서 steering angle을 바꾸는 순간 yaw rate도 바뀐다. 뒤축 중심이 그리는 원의 반경은 $$V/r=L/\tan\delta$$이므로 속도와 관계없이 같다. 위치까지 구하는 식은 kinematic bicycle 모델의 글에서 다룬다.

### 3.2 Dynamic 모델

Dynamic 모델은 먼저 타이어 slip angle을 구한다. 바퀴의 위치마다 옆으로 움직이는 속도가 다르므로 앞축과 뒤축의 값을 따로 계산한다. Steering angle과 타이어 slip angle이 모두 작을 때의 식은 다음과 같다.

$$
\begin{aligned}
\alpha_f&=\delta-\frac{v_y+l_fr}{V}\\
\alpha_r&=-\frac{v_y-l_rr}{V}
\end{aligned}
$$

$$v_y$$는 CG의 lateral velocity이고, $$l_f$$는 CG에서 앞축까지의 거리다. Lateral force는 타이어 slip angle에 비례한다고 가정한다. 비례 상수 $$C_{\alpha f}$$와 $$C_{\alpha r}$$을 앞축과 뒤축의 cornering stiffness(코너링 강성)라고 한다. 좌우 두 바퀴를 합친 값이며 단위는 N/rad다.

$$
\begin{aligned}
F_{yf}&=C_{\alpha f}\,\alpha_f\\
F_{yr}&=C_{\alpha r}\,\alpha_r
\end{aligned}
$$

이 비례 관계는 타이어 slip angle이 작을 때만 맞는다. 급선회에서는 실제 힘이 이보다 작으므로 힘의 한계를 나타내는 비선형 타이어 식을 사용한다.

이 힘을 운동방정식에 넣어 lateral velocity와 yaw rate의 변화를 구한다. 첫째 식은 옆 방향의 힘, 둘째 식은 차를 회전시키는 모멘트에 관한 식이다. $$m$$은 질량, $$I_z$$는 yaw inertia(요 관성 모멘트)이고, 문자 위의 점은 시간에 따른 변화율이다.

$$
\begin{aligned}
m(\dot v_y+Vr)&=F_{yf}+F_{yr}\\
I_z\dot r&=l_fF_{yf}-l_rF_{yr}
\end{aligned}
$$

$$\dot v_y+Vr$$은 lateral acceleration(횡가속도)이다. $$Vr$$은 차의 방향이 돌면서 생기는 값이다.

이 모델은 속도 $$V$$를 계산하지 않고 일정한 값으로 둔다. Lateral 운동과 yaw 운동의 두 가지만 계산하므로 2DoF bicycle 모델이라고 한다. DoF(degrees of freedom, 자유도)는 모델이 가속도를 계산하는 운동의 수다. DoF가 더 많은 7DoF, 14DoF vehicle 모델도 힘에서 가속도를 구하므로 dynamic 모델에 속한다. DoF에 따른 모델의 종류는 차량 모델의 개요 글에서 설명한다 ([차량 모델의 종류와 DoF별 선택 기준]({% post_url 2027-01-01-vdyn-00-map %})).

### 3.3 필요한 값

다음 표는 두 식을 계산하는 데 필요한 값을 비교한 것이다.

| 값 | Kinematic 모델 | 2DoF dynamic 모델 |
| :---: | :---: | :---: |
| Wheelbase | 필요 | 필요 |
| CG의 앞뒤 위치 | $$\beta$$를 구할 때 필요 | 필요 |
| 질량, yaw inertia | – | 필요 |
| Cornering stiffness | – | 필요 |

_표 2. 두 모델에 필요한 값._

Wheelbase, 질량, CG의 앞뒤 위치는 줄자와 바퀴별 저울로 구할 수 있다. Yaw inertia와 cornering stiffness는 이 방법으로 구할 수 없다. Cornering stiffness는 타이어 시험 자료를 쓰거나 주행 자료에서 추정한다. 2DoF 모델에는 조향 장치와 suspension의 영향까지 들어 있는 주행 추정값이 더 알맞다. Cornering stiffness가 틀리면 dynamic 모델의 예측도 틀린다.

## 4. 예측 결과의 차이

### 4.1 속도에 따른 yaw rate와 차체 slip angle

같은 steering angle로 일정하게 선회할 때 두 모델의 yaw rate를 비교한다. Steering angle이 작을 때 dynamic 모델의 yaw rate를 kinematic 모델의 값으로 나눈 비는 다음과 같다.

$$
\begin{aligned}
\frac{r_{\text{dynamic}}}{r_{\text{kinematic}}}&=\frac{L}{L+K_{us}V^2}\\
K_{us}&=\frac{m}{L}\left(\frac{l_r}{C_{\alpha f}}-\frac{l_f}{C_{\alpha r}}\right)
\end{aligned}
$$

$$K_{us}$$는 understeer gradient이며, 차량의 무게 배분과 타이어가 정하는 값이다. 이 값이 양수인 차는 속도가 높아질수록 같은 steering angle에서 더 큰 원을 그린다. 그래서 yaw rate가 kinematic 모델의 값보다 작아지고, 비는 속도가 높을수록 1에서 멀어진다. 이 값이 0이면 일정하게 선회할 때의 yaw rate는 두 모델이 같다.

다음 표는 Aertssen 등이 공개한 Nissan Leaf의 값으로 계산한 결과다. Dynamic 모델의 값은 3.2절의 식에서 $$\dot v_y$$와 $$\dot r$$을 0으로 두고 구했다. Steering angle이 작으므로 $$\tan\delta$$는 $$\delta$$로 계산했다.

| 속도 [m/s] | Yaw rate, kinematic [°/s] | Yaw rate, dynamic [°/s] | Yaw rate의 비 | 차체 slip angle, kinematic [°] | 차체 slip angle, dynamic [°] |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 5 | 3.70 | 3.50 | 0.94 | 1.13 | 0.95 |
| 10 | 7.41 | 6.01 | 0.81 | 1.13 | 0.52 |
| 15 | 11.11 | 7.29 | 0.66 | 1.13 | 0.03 |
| 20 | 14.81 | 7.67 | 0.52 | 1.13 | −0.42 |

_표 3. Steering angle 2°로 일정하게 선회할 때의 계산값. 공개된 차량 값을 식에 넣은 결과이며 실측이 아니다._

- **Yaw rate**: 5 m/s에서는 두 모델의 차이가 6 %다. 20 m/s에서는 dynamic 모델의 값이 kinematic 모델의 절반 정도다.
- **차체 slip angle**: Kinematic 모델에서는 항상 1.13°다. Dynamic 모델에서는 속도가 높아질수록 뒷바퀴가 선회 바깥쪽으로 더 미끄러져 값이 작아진다. 이 차에서는 약 15 m/s를 넘으면 부호가 바뀐다. 따라서 속도가 높은 구간의 차체 slip angle은 kinematic 모델로 추정하지 않는다.

20 m/s에서도 lateral acceleration은 약 2.7 m/s², 타이어 slip angle은 2° 이내다. Aertssen 등이 cornering stiffness를 구한 범위인 4 m/s² 이내에 있다. Steering angle이 더 크면 선형 타이어의 계산과 실제의 차이가 커진다.

### 4.2 조향 직후의 반응

조향을 바꾼 직후에도 차이가 난다. 다음 그림은 표 3의 차량이 20 m/s로 달릴 때 steering angle을 0°에서 2°로 한 번에 바꾼 경우를 계산한 것이다.

![조향 직후 두 모델의 yaw rate](/assets/img/vdyn-17-kinematic-vs-dynamic/step-response.svg){: width="720" }
_그림 4. Steering angle을 2°로 바꾼 뒤의 yaw rate. 모의 조건의 계산값이며 실측이 아니다._

Kinematic 모델의 yaw rate는 조향과 동시에 14.8 °/s가 된다. Dynamic 모델의 yaw rate는 약 0.2초 뒤에 최종값의 90 %에 이르고, 최종값을 7 % 넘었다가 7.7 °/s로 돌아온다. 이 지연을 모르는 제어기는 차가 아직 반응하지 않은 것을 조향 부족으로 판단해 핸들을 더 돌릴 수 있다.

### 4.3 실차 시험의 예측 오차

Aertssen 등은 Nissan Leaf의 주행 기록에서 5초 동안의 위치를 예측하고 측정한 위치와 비교했다. 다음 표는 저속 주행과 속도가 변하는 주행의 결과다. RMSE는 오차를 제곱해 평균한 값의 제곱근이며, 예측 구간 전체의 오차로 계산했다. 일정한 속도로 원을 도는 시험의 결과는 차량 모델의 개요 글 5.1절에 있다 ([차량 모델의 종류와 DoF별 선택 기준]({% post_url 2027-01-01-vdyn-00-map %})).

| 주행 | 속도 | Kinematic | Dynamic |
| :---: | :---: | :---: | :---: |
| 8자 주행 | 약 4 m/s | 0.33 | 0.13 |
| 회전교차로 진입과 탈출 | 5~16 m/s | 0.83 | 0.14 |

_표 4. 5초 예측 구간의 lateral 위치 오차(RMSE, m). Dynamic은 선형 타이어를 넣은 bicycle 모델이다. 출처: Aertssen 등(2026), Table 2._

4 m/s의 8자 주행에서도 dynamic 모델의 오차가 더 작았다. 같은 논문에는 선회하다가 정지하는 주행과 U턴 주행의 결과도 있다. U턴 주행은 논문의 표에 나온 오차가 그림에 나온 오차보다 작다. 표에서 두 주행의 값이 서로 바뀌었을 수 있어 표 4에는 넣지 않았다. 논문의 표에서 두 주행의 오차는 kinematic 모델이 0.52 m와 0.48 m, dynamic 모델이 0.20 m와 0.16 m로, 모두 dynamic 모델이 작았다.

이 결과를 해석할 때는 두 가지를 고려해야 한다.

- Dynamic 모델의 cornering stiffness는 같은 차량의 주행 자료에서 구한 값이다. 이 값을 정확히 모르는 차량에서는 오차가 더 클 수 있다.
- 저속에서도 예측 시간이 길면 오차가 커진다. 약 4~6 m/s의 U턴 주행에서 kinematic 모델의 5초 뒤 lateral 오차가 2 m를 넘은 경우도 있다(논문의 Fig. 6).

따라서 저속에서 kinematic 모델을 권장하는 이유는 더 정확해서가 아니다. 타이어의 값이 필요 없고 정지 상태에서도 계산할 수 있기 때문이다. 오차는 예측 시간을 줄이고 측정한 위치로 계속 보정하여 줄인다. Kong 등은 이 방법으로 정지와 출발이 있는 0~6 m/s의 우회전 경로를 주행했고, 경로에서 벗어난 거리는 평균 0.03 m, 최대 0.15 m였다.

속도가 더 높은 주행에서는 예측 시간에 따라 차이가 달라진다. Kong 등은 평균 13.8 m/s로 굽은 시험로를 달린 기록에서 두 모델의 위치 오차를 비교했다.

| 예측 시간 | Kinematic | Dynamic |
| :---: | :---: | :---: |
| 0.2초 | 0.08 | 0.07 |
| 0.4초 | 0.16 | 0.13 |
| 0.6초 | 0.27 | 0.20 |
| 0.8초 | 0.40 | 0.27 |

_표 5. 예측 시간에 따른 평균 위치 오차(m). 두 모델 모두 Euler 방법으로 0.1초 간격으로 계산했으며, dynamic은 선형 타이어를 넣은 모델이다. 출처: Kong 등(2015), Table I._

0.4초까지는 차이가 0.03 m 이내였다. 위치를 측정한 장치의 오차가 표준편차 0.02 m 이상이었으므로 이 차이로 두 모델의 우열을 정하기는 어렵다. 0.8초에는 차이가 0.13 m로 커졌다.

계산 간격을 0.2초로 늘리면 0.8초의 오차가 0.33 m와 0.31 m로 비슷해졌다. Euler 방법은 한 간격 동안 변화율이 일정하다고 두는 가장 간단한 적분 방법이다. 저자들은 간격이 길 때 생기는 이 방법의 계산 오차가 kinematic 모델의 선회 반경을 키워 dynamic 모델의 결과와 가까워진 것으로 설명했다. 두 오차가 서로 상쇄된 결과이므로 차량, 속도, 계산 간격이 다르면 두 모델을 다시 비교해야 한다.

### 4.4 상황별 선택

지금까지의 차이를 기준으로 상황별 모델을 정하면 다음과 같다.

| 상황 | 권장 모델 | 이유 |
| :---: | :---: | :---: |
| 주차, 정지와 출발 | Kinematic | 정지 상태의 계산 |
| 저속의 path planning | Kinematic | 적은 측정값 |
| 하위 제어기가 경로를 따라가는 path planning | Kinematic | 하위 제어기의 오차 보정 |
| 속도가 높은 구간의 조향 제어 | Dynamic | 속도에 따른 반응과 지연 |
| 차체 slip angle 추정, 안정성 해석 | Dynamic | 타이어의 미끄러짐 |
| 정지부터 고속까지의 주행 | 두 모델의 전환 | 정지 상태의 계산과 고속의 정확도 |

_표 6. 상황별 권장 모델. 필요한 dynamic 모델의 DoF는 차량 모델의 개요 글 4.1절을 따른다._

하위 제어기가 경로를 따라가는 구조에서는 속도가 높아도 kinematic 모델로 경로를 계획할 수 있다. Polack 등은 같은 원을 도는 데 필요한 steering angle을 9DoF 시뮬레이션 모델과 비교하고, 계획한 경로의 lateral acceleration을 $$0.5\mu g$$보다 작게 제한하도록 했다. $$\mu$$는 타이어와 노면의 마찰계수, $$g$$는 중력가속도다.

이 기준은 차가 따라갈 수 있는 경로인지 확인하는 값이며, 두 모델의 yaw rate가 비슷하다는 뜻이 아니다. 표 3의 20 m/s 조건은 마찰계수가 1일 때의 기준을 만족하지만, 두 모델의 yaw rate는 약 두 배 차이가 난다. 하위 제어기의 보정 없이 움직임을 예측할 때는 속도에 따른 차이도 확인한다.

## 5. 저속에서의 모델 전환

### 5.1 정지 부근에서 그대로 쓸 수 없는 이유

3.2절의 타이어 slip angle은 속도 $$V$$로 나누어 구한다. $$V$$가 0이면 계산할 수 없고, 0에 가까우면 두 가지 문제가 생긴다.

- **Slip angle이 지나치게 커진다.** Lateral velocity에 0.1 m/s의 오차가 있으면 slip angle의 오차는 10 m/s에서 0.6°지만 1 m/s에서는 5.7°다.
- **계산이 발산한다.** 속도가 낮을수록 타이어 힘이 미끄러짐을 빠르게 없애므로 계산 간격도 짧아야 한다. Euler 방법으로 표 3의 차량을 계산하면, 간격이 0.01초일 때는 약 0.8 m/s, 0.05초일 때는 약 3.6 m/s보다 느린 속도에서 값이 발산한다. 이 속도는 식에서 구한 계산값이며 실측이 아니다.

### 5.2 처리 방법의 비교

정지와 출발이 있는 주행에서는 다음 세 방법 가운데 하나를 사용한다. 표의 CommonRoad는 뮌헨 공과대학교가 공개한 path planning 시험용 자료이며, 차량 모델을 함께 제공한다.

| 방법 | 장점 | 단점 | 적용 예 |
| :---: | --- | --- | :---: |
| 분모의 속도에 하한 설정 | 모델 하나로 계산 | 하한보다 느릴 때 slip angle이 작게 계산됨 | 하한 3 m/s(Aertssen 등) |
| 한 속도에서 모델 교체 | 간단한 구현 | 교체 순간 변화율이 끊김, 경계가 낮으면 짧은 계산 간격 필요 | 경계 0.1 m/s(CommonRoad) |
| 속도 구간에서 두 모델을 혼합 | 점진적인 모델 변화 | 두 모델을 모두 계산 | 구간 3~5 m/s(Kabzan 등) |

_표 7. 저속 처리 방법의 비교._

분모에 하한을 둘 때는 바퀴의 lateral velocity 전체를 하한을 둔 속도로 나눈다. 바퀴의 lateral velocity는 바퀴가 향한 방향을 기준으로 바퀴가 옆으로 움직이는 속도다. 3.2절의 식에서 분모의 $$V$$만 바꾸면 steering angle이 그대로 남아, 정지한 차에도 lateral force가 생긴다.

**제어기나 예측에 쓸 모델은 속도 구간에서 두 모델을 혼합하는 방법을 권장한다.** 전환을 시작하는 속도를 발산하는 속도보다 높게 정하면서도, 모델이 한 번에 바뀌지 않게 할 수 있기 때문이다. Kabzan 등은 자율주행 경주차의 제어기에 이 방법을 사용했다.

### 5.3 두 모델을 혼합하는 절차

두 모델을 혼합하려면 같은 상태를 계산해야 한다. Dynamic 모델의 상태는 lateral velocity와 yaw rate다. Kinematic 모델에서도 steering angle이 작으면 두 값을 다음과 같이 구할 수 있다.

$$
\begin{aligned}
r&=\frac{V\delta}{L}\\
v_y&=l_rr
\end{aligned}
$$

혼합할 때는 두 상태의 값이 아니라 시간에 따른 변화율을 섞는다. 상태의 값을 매번 섞으면 계산 간격에 따라 결과가 달라지기 때문이다. Dynamic 모델의 변화율은 3.2절의 운동방정식에서 구한다. Kinematic 모델의 변화율은 위 식을 시간으로 미분하여 구한다.

$$
\begin{aligned}
\dot r&=\frac{\dot V\delta+V\dot\delta}{L}\\
\dot v_y&=l_r\dot r
\end{aligned}
$$

$$\dot V$$는 가속도이고 $$\dot\delta$$는 steering angle의 변화율이다. Dynamic 모델의 변화율에 주는 비중을 $$\lambda$$라고 하면 혼합한 변화율은 다음과 같다.

$$
\begin{aligned}
\dot x&=\lambda\,\dot x_{\text{dynamic}}+(1-\lambda)\,\dot x_{\text{kinematic}}\\
\lambda&=\min\!\left(\max\!\left(\frac{V-V_{\min}}{V_{\max}-V_{\min}},\,0\right),\,1\right)
\end{aligned}
$$

$$x$$는 $$v_y$$와 $$r$$을 묶은 상태다. 속도가 $$V_{\min}$$보다 낮으면 $$\lambda=0$$이므로 kinematic 모델이 되고, $$V_{\max}$$보다 높으면 $$\lambda=1$$이므로 dynamic 모델이 된다.

전환 구간 안에서 속도와 steering angle을 일정하게 유지하면, 결과는 두 모델의 중간값이 아니라 dynamic 모델의 값에 가까워진다. Kinematic 모델의 변화율이 0이 되기 때문이다.

이 글의 절차는 $$V_{\min}$$ 이하에서 Kabzan 등의 방법과 다르다. Kabzan 등은 이 구간에서도 변화율을 적분한다. 이 글에서는 상태를 기하 관계에서 직접 구한다. 변화율만 적분하면 감속할 때 생긴 차이가 정지한 뒤에도 yaw rate로 남기 때문이다.

전환 구간을 정하려면 dynamic 모델이 발산하는 속도를 알아야 한다. 속도를 고정하고 작은 steering angle을 넣어 dynamic 모델을 계산한다. 속도를 낮추면서 반복하여 값이 계속 커지기 시작하는 속도를 찾는다.

| 단계 | 작업 | 확인 사항 |
| :---: | --- | --- |
| 1. 계산 간격 결정 | 제어기나 시뮬레이션의 주기 확인 | Dynamic 모델이 발산하는 속도 |
| 2. 전환 구간 결정 | $$V_{\min}$$을 발산하는 속도보다 충분히 높게 설정 | 주로 사용하는 속도와 겹치지 않는 구간 |
| 3. 저속 계산 | $$V_{\min}$$ 이하에서 기하 관계로 상태 계산 | 정지 상태의 yaw rate 0 |
| 4. 혼합 | 구간 안에서 $$\lambda$$로 변화율 혼합 | $$V_{\min}$$을 지날 때 상태가 변하는 크기 |
| 5. 실차 비교 | 출발과 정지가 있는 주행 자료와 비교 | 허용 오차, 벗어나면 2단계로 복귀 |

_표 8. 두 모델을 혼합하는 절차._

### 5.4 코드와 계산 결과

다음 코드는 표 3의 차량이 steering angle 2°를 유지하면서 정지 상태에서 10 m/s까지 가속하고 다시 정지하는 경우를 계산한다. 가속도는 2 m/s²다. 전환 구간은 Kabzan 등이 사용한 3~5 m/s로 정했다. 이 구간은 경주차에 맞춘 값이므로 다른 차량에서는 표 8의 절차로 다시 정한다. Dynamic 모델에는 매 순간의 속도를 넣고, 구동력과 제동력이 lateral force에 주는 영향은 무시했다.

**Python**

```python
"""정지, 가속, 감속하는 동안 kinematic 모델과 dynamic 모델을 혼합한다."""
from __future__ import annotations

import math

M, I_Z, L_F, L_R = 1590.0, 2925.0, 1.176, 1.524  # Nissan Leaf, Aertssen et al. (2026)
C_F, C_R = 70000.0, 106000.0  # 축당 cornering stiffness [N/rad]
V_MIN, V_MAX = 3.0, 5.0  # 전환 구간 [m/s], Kabzan et al. (2019)
DT, ACCEL, STEER, HALF = 0.01, 2.0, math.radians(2.0), 500
BASE = L_F + L_R


def kinematic(v: float) -> tuple[float, float]:
    """v_y = l_r r, r = V delta / L. 조향이 일정하면 가속도를 넣어 변화율을 구한다."""
    r = (v * STEER) / BASE
    return L_R * r, r


def dynamic_rate(v: float, v_y: float, r: float) -> tuple[float, float]:
    """선형 타이어를 넣은 2DoF 모델의 변화율."""
    f_f = C_F * (STEER - ((v_y + (L_F * r)) / v))
    f_r = -C_R * ((v_y - (L_R * r)) / v)
    return ((f_f + f_r) / M) - (v * r), ((L_F * f_f) - (L_R * f_r)) / I_Z


v_y, r = 0.0, 0.0
print("V weight r_kin r_blend")
for step in range((2 * HALF) + 1):
    rising = step < HALF
    accel = ACCEL if rising else -ACCEL
    v = ACCEL * DT * (step if rising else (2 * HALF) - step)
    weight = min(max((v - V_MIN) / (V_MAX - V_MIN), 0.0), 1.0)
    if weight <= 0.0:
        v_y, r = kinematic(v)
    if step % 100 == 0:
        print(f"{v:.0f} {weight:.1f} {math.degrees(kinematic(v)[1]):.2f} {math.degrees(r):.2f}")
    if weight > 0.0:
        kin, dyn = kinematic(accel), dynamic_rate(v, v_y, r)
        v_y += ((weight * dyn[0]) + ((1.0 - weight) * kin[0])) * DT
        r += ((weight * dyn[1]) + ((1.0 - weight) * kin[1])) * DT
```

**C++17**

```cpp
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace blend {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t));
static_assert(std::numeric_limits<float64_t>::is_iec559);

// Nissan Leaf, Aertssen et al. (2026). Cornering stiffness는 축당 값이다.
constexpr float64_t mass{1590.0};
constexpr float64_t i_z{2925.0};
constexpr float64_t l_f{1.176};
constexpr float64_t l_r{1.524};
constexpr float64_t c_f{70000.0};
constexpr float64_t c_r{106000.0};
constexpr float64_t base{l_f + l_r};
constexpr float64_t deg{180.0 / 3.14159265358979323846};

// 전환 구간 [m/s], Kabzan et al. (2019).
constexpr float64_t v_min{3.0};
constexpr float64_t v_max{5.0};

constexpr float64_t dt{0.01};
constexpr float64_t accel{2.0};
constexpr float64_t steer{2.0 / deg};
constexpr std::int32_t half{500};

// Lateral velocity와 yaw rate, 또는 두 값의 변화율.
struct State {
  float64_t v_y;
  float64_t r;
};

// v_y = l_r r, r = V delta / L. 조향이 일정하면 가속도를 넣어 변화율을 구한다.
[[nodiscard]] constexpr State kinematic(const float64_t v) {
  const float64_t r{(v * steer) / base};
  return State{l_r * r, r};
}

// 선형 타이어를 넣은 2DoF 모델의 변화율.
[[nodiscard]] constexpr State dynamic_rate(const float64_t v, const State& s) {
  const float64_t f_f{c_f * (steer - ((s.v_y + (l_f * s.r)) / v))};
  const float64_t f_r{-c_r * ((s.v_y - (l_r * s.r)) / v)};
  return State{((f_f + f_r) / mass) - (v * s.r), ((l_f * f_f) - (l_r * f_r)) / i_z};
}

}  // namespace blend

int main() {
  std::int32_t status{0};
  try {
    blend::State s{0.0, 0.0};
    std::cout << "V weight r_kin r_blend\n" << std::fixed;
    for (std::int32_t step{0}; step <= (2 * blend::half); ++step) {
      const bool rising{step < blend::half};
      const std::int32_t count{rising ? step : ((2 * blend::half) - step)};
      const blend::float64_t a{rising ? blend::accel : -blend::accel};
      const blend::float64_t v{blend::accel * blend::dt * static_cast<blend::float64_t>(count)};
      const blend::float64_t weight{
          std::clamp((v - blend::v_min) / (blend::v_max - blend::v_min), 0.0, 1.0)};
      if (weight <= 0.0) {
        s = blend::kinematic(v);
      }
      if ((step % 100) == 0) {
        std::cout << std::setprecision(0) << v << ' ' << std::setprecision(1) << weight << ' '
                  << std::setprecision(2) << (blend::kinematic(v).r * blend::deg) << ' '
                  << (s.r * blend::deg) << '\n';
      }
      if (weight > 0.0) {
        const blend::State kin{blend::kinematic(a)};
        const blend::State dyn{blend::dynamic_rate(v, s)};
        s.v_y += ((weight * dyn.v_y) + ((1.0 - weight) * kin.v_y)) * blend::dt;
        s.r += ((weight * dyn.r) + ((1.0 - weight) * kin.r)) * blend::dt;
      }
    }
  } catch (...) {
    status = 1;
  }
  return status;
}
```

두 프로그램의 출력은 같다. 열은 차례로 속도[m/s], dynamic 모델의 비중, kinematic 모델의 yaw rate[°/s], 혼합한 모델의 yaw rate[°/s]다.

```text
V weight r_kin r_blend
0 0.0 0.00 0.00
2 0.0 1.48 1.48
4 0.5 2.96 2.82
6 1.0 4.44 4.03
8 1.0 5.93 5.09
10 1.0 7.41 5.96
8 1.0 5.93 5.22
6 1.0 4.44 4.17
4 0.5 2.96 2.91
2 0.0 1.48 1.48
0 0.0 0.00 0.00
```

![가속과 감속 중의 yaw rate](/assets/img/vdyn-17-kinematic-vs-dynamic/blend.svg){: width="720" }
_그림 5. 혼합한 모델의 yaw rate. 회색은 전환 구간이다. 모의 조건의 계산값이며 실측이 아니다._

3 m/s 이하에서는 혼합한 모델의 값이 kinematic 모델과 같다. 5 m/s를 넘으면 dynamic 모델의 값이 되어 kinematic 모델보다 작아진다. 같은 속도에서도 가속할 때와 감속할 때의 값이 조금 다르다. Dynamic 모델의 yaw rate가 속도의 변화를 늦게 따라가기 때문이다.

감속하면서 3 m/s를 지날 때는 상태를 기하 관계에서 다시 구하므로 값이 한 번 끊긴다. 이 조건에서 yaw rate가 끊기는 크기는 약 0.02 °/s이며 그림에서는 구분되지 않는다. 조향이 빠르게 변하거나 감속도가 크면 더 커진다. 표 3의 차량을 steering angle 진폭 5°, 주파수 0.5 Hz로 조향하며 같은 감속도로 계산하면 약 0.5 °/s다. 제어기에 사용할 때는 실제 조향 조건에서 이 크기를 확인한다.

이 코드는 steering angle이 일정한 경우만 다룬다. 조향이 변하면 kinematic 모델의 변화율에 5.3절의 $$V\dot\delta$$를 넣는다. 이 항을 빼면 앞의 조향 조건에서 끊기는 크기가 약 2.4 °/s로 커진다.

## 정리

- Kinematic 모델은 힘을 고려하지 않고 타이어 slip angle을 0으로 가정한다. Dynamic 모델은 타이어 slip angle에서 lateral force를 구하고, 이 힘에서 가속도를 계산한다.
- Kinematic 모델에서도 CG의 차체 slip angle은 0이 아닐 수 있다.
- Understeer gradient가 양수인 차는 속도가 높아질수록 dynamic 모델의 yaw rate가 kinematic 모델보다 작아진다. 차체 slip angle은 부호까지 달라질 수 있다.
- 주차와 저속의 path planning에는 kinematic 모델을, 속도가 높은 구간의 조향 제어와 안정성 해석에는 dynamic 모델을 사용한다.
- Dynamic 모델의 slip angle 식은 속도로 나누므로 정지 부근에서 그대로 쓸 수 없다. 정지부터 고속까지 다루는 제어기와 예측에는 속도 구간에서 두 모델의 변화율을 혼합하는 방법을 권장한다.

## 참고 자료

- J. Kong, M. Pfeiffer, G. Schildbach, F. Borrelli, "Kinematic and Dynamic Vehicle Models for Autonomous Driving Control Design," IEEE Intelligent Vehicles Symposium, 2015. <https://doi.org/10.1109/IVS.2015.7225830>
- A. J. Aertssen 외, "Short-Horizon Position Accuracy of Single-Track Models: Implications for Motion Planning of Autonomous Vehicles," arXiv preprint, 2026. <https://arxiv.org/abs/2606.14216>
- J. Kabzan 외, "AMZ Driverless: The Full Autonomous Racing System," arXiv preprint, 2019. <https://arxiv.org/abs/1905.05150>
- P. Polack, F. Altché, B. d'Andréa-Novel, A. de La Fortelle, "Guaranteeing Consistency in a Motion Planning and Control Architecture Using a Kinematic Bicycle Model," arXiv preprint, 2018. <https://arxiv.org/abs/1804.08290>
- M. Althoff, G. Würsching, "CommonRoad: Vehicle Models (Version 2020a)," Technische Universität München, 2020. <https://commonroad.in.tum.de/>

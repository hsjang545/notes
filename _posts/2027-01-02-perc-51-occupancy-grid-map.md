---
title: "Occupancy grid map의 원리와 갱신 방법"
description: "LiDAR scan으로 2차원 occupancy grid map을 만들고 갱신하는 방법을 설명한다. Log-odds 갱신, clamping과 감쇠로 움직이는 물체의 흔적을 줄이는 방법, 설정값을 정하는 순서와 Python·C++ 코드를 다룬다."
date: 2027-01-02 10:00:00 +0900
categories: [인지, BEV와 occupancy]
tags: [perception, occupancy-grid, lidar, log-odds, bresenham, mapping]
series: perc
series_order: 51
math: true
---

> **이 글의 내용**
>
> - **목적**: LiDAR scan으로 2차원 occupancy grid map을 만들고 갱신하는 방법과, 설정값을 정하는 방법을 설명한다.
> - **대상**: LiDAR로 차량 주변의 장애물 지도를 만들거나, 기존 지도에 물체가 남거나 사라지는 원인을 찾는 사람
> - **다루는 내용**
>   1. **Occupancy grid map의 역할과 갱신 방법의 선택**: 구하는 값, 딥러닝 방법과의 차이, 갱신 방법의 비교
>   2. **칸 하나의 점유 확률을 갱신하는 원리**: 광선 하나의 해석, log-odds 덧셈, 세 상태를 정하는 기준
>   3. **LiDAR scan 하나를 지도에 반영하는 절차**: 입력, 광선이 지나는 칸, 갱신 순서
>   4. **움직이는 물체의 흔적과 처리 방법**: clamping, 감쇠, dynamic occupancy grid
>   5. **Python과 C++ 구현**: 정차한 차량이 나타나고 떠나는 장면의 계산
>   6. **설정값과 한계, 검증**: 설정 순서, 공개 구현의 값, 오차의 영향, 증상별 원인
> - **기준 자료**: OctoMap 논문(2013), Autoware의 probabilistic_occupancy_grid_map
{: .prompt-summary }

## 1. Occupancy grid map의 역할과 갱신 방법의 선택

### 1.1 배경

차량이 안전하게 지나가려면 물체가 있는 곳뿐 아니라 비어 있는 곳도 알아야 한다. 객체 검출은 학습한 종류의 물체를 찾고, LiDAR(레이저를 쏘아 반사된 위치를 측정하는 센서)의 점은 반사된 위치만 알려 준다. 두 결과만으로는 아무것도 나타나지 않은 곳이 비어 있는지, 가려져서 보지 못한 곳인지 알 수 없다 ([자율주행 인지 기능의 종류와 처리 구조]({% post_url 2027-01-02-perc-00-perception-overview %})).

Occupancy grid map은 공간을 일정한 크기의 칸으로 나누고, 칸마다 물체가 있는지를 저장한 지도다. LiDAR의 광선이 지나간 칸은 비어 있고 반사된 칸에는 물체가 있다고 해석하므로, 빈 공간도 지도에 나타난다. Elfes는 1989년 논문에서 sonar(초음파로 거리를 측정하는 센서)를 장착한 로봇에 이 방법을 적용했다.

LiDAR가 주변을 한 번 측정한 데이터를 scan이라고 한다. Scan 하나로는 지도를 정확하게 만들기 어렵다. 먼 곳에서는 광선의 간격이 넓고, 비나 먼지에서 반사된 잘못된 점도 섞이기 때문이다. 그래서 여러 scan을 합친다. 합치는 방법이 맞지 않으면 다음 문제가 생긴다.

- 떠난 차량이 지도에 계속 남아 자차(지도를 만드는 차량)가 불필요하게 멈춘다.
- 새로 나타난 차량이 지도에 늦게 나타나거나 아예 나타나지 않는다.
- 가려져서 보지 못한 곳을 비어 있다고 처리한다.

### 1.2 구하는 값

칸마다 물체가 있을 확률을 구하고, 이 값으로 칸의 상태를 세 가지로 나눈다.

- **Occupied**: 물체가 있다고 판단한 칸
- **Free**: 비어 있다고 판단한 칸
- **Unobserved**: 관측한 정보가 없거나 부족하여 판단할 수 없는 칸. 한 번도 보지 못한 칸, 본 지 오래된 칸, 관측 결과가 엇갈린 칸이 해당한다. 방금 가려진 칸은 일정 시간 동안 이전 상태로 남는다(4.3절). 자료와 코드에서는 unknown이라고도 한다.

Free는 광선이 통과했으므로 비어 있다고 판단했다는 뜻이다. 광선보다 낮은 물체는 놓칠 수 있다(6.3절). 주행해도 되는 도로라는 뜻도 아니다. 잔디밭이나 반대 방향 차로도 물체가 없으면 free다.

이 글은 차량 주변을 위에서 내려다본 2차원 지도를 다룬다. 차량의 pose(위치와 방향)는 다른 기능이 구한 값을 사용하고, LiDAR의 점에서 지면을 구분하는 방법은 다루지 않는다.

### 1.3 딥러닝으로 추정하는 3D occupancy와의 차이

최근 자율주행에서 occupancy라고 하면 딥러닝 모델로 추정하는 3D occupancy prediction을 뜻하기도 한다. 이 글의 occupancy grid map은 학습 없이 거리 측정값을 확률로 누적하는 방법이다. 두 방법은 칸마다 상태를 정한다는 점이 같지만, 입력과 얻는 정보가 다르다.

| 항목 | Occupancy grid map | 3D occupancy prediction |
| :---: | :---: | :---: |
| 계산 방법 | 측정값의 확률 누적 | 신경망의 추론 |
| 주로 쓰는 입력 | LiDAR처럼 거리를 측정하는 센서 | 여러 대의 카메라 영상 |
| 칸의 차원 | 2차원이 일반적 | 3차원 |
| 물체의 종류 | 구분하지 않음 | 구분함 |
| 학습 데이터 | 필요 없음 | 필요함 |

_표 1. Occupancy grid map과 3D occupancy prediction의 비교._

카메라 영상에는 거리가 직접 나타나지 않는다. 두 카메라의 시차로 거리를 계산하여 occupancy grid map을 만들 수도 있지만, 3D occupancy prediction은 영상에서 칸의 상태를 추정하도록 학습한 모델을 사용한다.

LiDAR로 차량 주변의 빈 공간과 정지한 장애물을 구하려면 이 글의 방법이 적합하다. LiDAR는 거리를 직접 측정하므로, 학습 데이터 없이 광선이 통과한 칸과 반사된 칸을 구할 수 있기 때문이다. 높이별 점유가 필요하면 칸을 3차원으로 나누어 같은 방법으로 누적할 수 있다.

카메라만 있거나 물체의 종류까지 필요하면 3D occupancy prediction을 검토한다. 이때는 학습 데이터와 추론에 필요한 연산 장치가 있어야 한다.

광선의 해석은 3D occupancy prediction의 정답을 만들 때도 쓰인다. 이 방법의 데이터셋인 Occ3D는 여러 시각의 LiDAR 점을 모은 뒤, 광선이 통과하거나 반사된 칸과 그렇지 않은 칸을 구분하여 정답을 만든다.

### 1.4 갱신 방법의 선택

여러 scan의 정보를 사용하는 방법은 다음 네 가지로 나눌 수 있다. 첫 번째는 누적하지 않는 방법이며 비교의 기준이다. 두 번째와 세 번째 방법은 칸마다 점수를 둔다. 광선이 반사된 칸은 점수를 더하고, 통과한 칸은 뺀다. 점수가 클수록 물체가 있을 확률이 높다. 표의 흔적은 물체가 떠난 뒤에도 occupied로 남은 칸을 뜻한다.

| 방법 | 장점 | 단점 | 적합한 경우 |
| --- | --- | --- | --- |
| 마지막 scan만 사용 | 흔적이 남지 않음 | 잘못된 점이 그대로 나타나고, 먼 곳에 unobserved가 많음 | 측정이 촘촘하고 최신 상태만 필요할 때 |
| 모든 scan을 제한 없이 누적 | 잘못된 점의 영향이 작음 | 바뀐 장면을 늦게 반영하거나 반영하지 못함 | 움직이는 물체가 없는 장소의 지도 작성 |
| 점수의 범위를 제한하고, 보이지 않는 칸은 시간이 지나면 unobserved로 되돌림 | 정차하거나 떠난 물체를 정해진 시간 안에 반영 | 설정값에 따라 빠르거나 다가오는 물체를 놓칠 수 있고, 가려진 벽도 지워짐 | 주행 중 차량 주변의 지도 |
| 칸마다 속도까지 추정 | 움직이는 물체를 구분 | 계산량이 많음 | 빠른 물체를 지도만으로 표현해야 할 때 |

_표 2. 여러 scan을 사용하는 방법의 비교._

**주행 중인 차량의 주변 지도에는 점수의 범위를 제한하고, 보이지 않는 칸을 시간이 지나면 unobserved로 되돌리는 방법을 권장한다.** 칸마다 간단한 계산만 하면 되고, 정차한 물체가 나타나고 지워지는 시간을 설정값으로 미리 계산할 수 있기 때문이다. 빠르게 지나가거나 자차 쪽으로 다가오는 물체는 이 방법으로 놓칠 수 있으므로, 객체 검출과 추적의 결과를 함께 사용한다(4.4절).

공개 구현에서도 같은 처리를 찾을 수 있다. 3차원 occupancy 지도를 만드는 라이브러리인 OctoMap은 환경의 변화에 빨리 적응하도록 값의 범위를 제한하고, 자율주행 소프트웨어인 Autoware는 관측하지 않은 칸을 모르는 상태 쪽으로 되돌린다. 다만 문헌이 네 방법을 직접 비교한 결과는 아니며, 이 권장은 2장과 4장의 계산에 따른 것이다.

## 2. 칸 하나의 점유 확률을 갱신하는 원리

### 2.1 광선 하나의 해석

LiDAR의 광선 하나는 지나간 칸마다 정보를 준다. 광선이 통과한 칸에는 물체가 없을 가능성이 높고, 반사된 칸에는 물체가 있을 가능성이 높다. 반사된 칸의 뒤쪽은 보지 못했으므로 값을 바꾸지 않는다. 이렇게 측정값에서 칸의 점유 확률을 정하는 규칙을 inverse sensor model이라고 한다.

![광선 하나가 바꾸는 칸](/assets/img/perc-51-occupancy-grid-map/single-ray.svg){: width="760" }
_그림 1. 광선 하나가 바꾸는 칸과 칸마다 더하는 값. 칸의 크기는 0.5 m다. 더하는 값의 의미는 2.2절에서 설명한다._

OctoMap 논문은 LiDAR의 반사된 칸에 확률 0.7, 통과한 칸에 0.4를 사용했다. 통과한 칸의 확률이 0이 아닌 이유는 측정 하나가 틀릴 수 있기 때문이다.

### 2.2 Log-odds 덧셈

확률을 그대로 합치려면 scan마다 곱셈과 나눗셈을 해야 한다. 확률을 다음과 같이 바꾸면 덧셈만으로 합칠 수 있다.

$$
l=\ln\frac{p}{1-p},\qquad p=1-\frac{1}{1+e^{l}}
$$

$$l$$은 log-odds라고 하며, 물체가 있을 확률 $$p$$와 없을 확률의 비를 로그로 나타낸 값이다. 1.4절에서 점수라고 한 값이 log-odds다. 확률 0.5는 0이 되고, 물체가 있을 가능성이 높으면 양수, 비어 있을 가능성이 높으면 음수가 된다.

Bayes 정리는 새 측정을 얻었을 때 확률을 고치는 규칙이다. 물체가 있을 확률을 없을 확률로 나눈 값을 비라고 하자. 아무 정보가 없는 칸의 확률을 0.5로 두면, 갱신한 뒤의 비는 이전의 비에 이번 측정의 비를 곱한 값이다. 이번 측정의 비는 2.1절의 확률 0.7과 0.4로 계산한다.

로그를 취하면 이 곱셈이 덧셈이 된다. 처음 확률이 0.5가 아니면 측정할 때마다 그 확률의 log-odds를 빼야 하지만, 0.5이면 이 값이 0이므로 다음과 같이 덧셈만 남는다.

$$
l_t=l_{t-1}+\Delta l
$$

$$
\Delta l=\begin{cases}l_{occ}&\text{반사된 칸}\\ l_{free}&\text{통과한 칸}\\ 0&\text{그 밖의 칸}\end{cases}
$$

$$l_{t-1}$$과 $$l_t$$는 갱신하기 전과 후의 값이다. 확률 0.7과 0.4를 바꾸면 $$l_{occ}$$는 약 0.85, $$l_{free}$$는 약 −0.4다. 이 덧셈은 차량의 pose를 정확히 안다는 전제에서 다음 세 가지를 가정한다(Thrun, 2002).

- 합치는 모든 scan에서 칸의 상태가 바뀌지 않는다. 비어 있던 칸은 계속 비어 있고, 물체가 있던 칸에는 계속 물체가 있다.
- 칸의 상태가 정해져 있으면 각 측정의 오차는 서로 독립이다. 같은 오차가 반복되면 확률이 실제보다 0이나 1에 가까워진다.
- 칸의 상태가 이웃한 칸과 관계없다.

주행 환경에서는 첫 번째 가정이 자주 깨진다. 이때 생기는 문제와 처리 방법은 4장에서 다룬다.

### 2.3 세 상태를 정하는 기준

점유 확률이 0.5에 가까우면 물체가 있는지 판단할 수 없다. 한 번도 관측하지 않은 칸과, occupied와 free의 관측이 상쇄된 칸이 여기에 해당한다. 그래서 0 주변에 판단하지 않는 범위를 두고, 기준값 $$l_{th}$$로 상태를 정한다.

| 조건 | 상태 |
| :---: | :---: |
| $$l\ge l_{th}$$ | Occupied |
| $$-l_{th}<l<l_{th}$$ | Unobserved |
| $$l\le -l_{th}$$ | Free |

_표 3. 칸의 상태를 정하는 기준._

이 글에서는 $$l_{th}=0.25$$를 사용한다. 점유 확률이 0.56 이상이면 occupied, 0.44 이하이면 free다. $$l_{free}$$의 크기인 0.4보다 작으므로, 처음 보는 칸은 광선이 한 번만 통과해도 free가 된다.

기준값을 0으로 두면 문제가 생긴다. 4.3절에서는 보이지 않는 칸의 값을 0 쪽으로 조금씩 줄인다. 값을 줄여도 부호는 바뀌지 않으므로, 기준값이 0이면 오래전에 본 칸이 계속 occupied나 free로 남는다.

이 방법은 처음부터 보지 못한 칸과 관측이 엇갈린 칸을 구분하지 않는다. 구분해야 하면 칸마다 관측한 횟수를 따로 저장한다.

### 2.4 칸 하나의 계산 예

다음 표는 처음 보는 칸에서 광선이 다섯 번 반사된 뒤 계속 통과한 결과다. $$l$$의 범위는 OctoMap 논문의 값인 −2에서 3.5로 제한했다. 이 제한을 clamping이라고 하며, 이유는 4.2절에서 설명한다.

| 관측 | Log-odds | 점유 확률 | 상태 |
| :---: | :---: | :---: | :---: |
| 관측 전 | 0 | 0.500 | Unobserved |
| 반사 1회 | 0.85 | 0.701 | Occupied |
| 반사 2회 | 1.70 | 0.846 | Occupied |
| 반사 3회 | 2.55 | 0.928 | Occupied |
| 반사 4회 | 3.40 | 0.968 | Occupied |
| 반사 5회 | 3.50(제한 전 4.25) | 0.971 | Occupied |
| 이후 통과 1회 | 3.10 | 0.957 | Occupied |
| 이후 통과 5회 | 1.50 | 0.818 | Occupied |
| 이후 통과 9회 | −0.10 | 0.475 | Unobserved |
| 이후 통과 10회 | −0.50 | 0.378 | Free |

_표 4. 칸 하나의 갱신. 모의 조건의 계산값이며 실측이 아니다._

반사된 칸에 더하는 값의 크기는 통과한 칸의 두 배를 넘는다. 처음 보는 칸에서 광선이 한 번 반사되었다면, 통과가 두 번 이어져야 unobserved가 되고 세 번 이어져야 free가 된다.

## 3. LiDAR scan 하나를 지도에 반영하는 절차

### 3.1 입력과 전처리

Scan 하나를 반영하려면 점의 좌표와 함께 측정한 시각의 차량 pose가 필요하다. 한 scan의 점도 측정한 시각이 서로 다르므로, 점마다 그 시각의 pose를 사용한다. LiDAR 좌표의 점 $$(u, v)$$를 지도 좌표 $$(x, y)$$로 바꾸는 식은 다음과 같다.

$$
\begin{bmatrix}x\\y\end{bmatrix}=
\begin{bmatrix}\cos\psi&-\sin\psi\\ \sin\psi&\cos\psi\end{bmatrix}
\begin{bmatrix}u\\v\end{bmatrix}+
\begin{bmatrix}x_s\\y_s\end{bmatrix}
$$

$$(x_s, y_s)$$는 지도에서 본 LiDAR의 위치, $$\psi$$는 LiDAR가 향한 방향의 각도로, 지도의 $$x$$축에서 반시계 방향을 양수로 한다. 두 값은 차량의 pose에 차량에서 본 LiDAR의 장착 위치와 방향을 합쳐서 구한다. 차량의 pose를 그대로 넣으면 장착 위치만큼 지도가 어긋난다.

이 식은 LiDAR가 수평일 때의 식이다. 여러 높이로 측정하는 LiDAR는 roll과 pitch를 포함한 3차원 변환으로 점의 높이까지 구한다. 높이로 점을 구분한 뒤 지도에는 $$x$$와 $$y$$만 사용한다. 높이는 지도의 $$z$$가 아니라 차량이나 그 지점의 지면을 기준으로 계산한다. 지도의 $$z$$를 사용하면 오르막에 있는 차량이 높이 제한에 걸려 제외될 수 있다. 차량을 기준으로 해도 앞쪽 도로의 경사가 달라지면 같은 문제가 생기므로, 이때는 그 지점의 지면을 기준으로 한다.

차량용 LiDAR는 여러 높이로 광선을 내보내므로, 2차원 지도에는 다음 처리가 더 필요하다.

- **지면 점의 구분**: 지면의 점을 occupied로 사용하면 도로 전체가 막힌 것으로 나타난다. 지면을 제외한 점만 occupied에 사용한다. 지면까지 도달한 광선은 지나간 높이에 물체가 없다는 정보이므로 free를 정할 때 사용한다. 광선보다 낮은 물체를 놓치는 경우는 6.3절에서 설명한다.
- **장애물 뒤의 처리**: 낮은 물체의 위를 지나 먼 지면에 닿은 광선이 있으면, 물체 바로 뒤의 가려진 공간까지 free가 된다. 처리 방법은 아래에서 설명한다.
- **높이의 제한**: 차량보다 높은 육교나 표지판의 점과 자차에 반사된 점은 occupied와 free의 계산에서 모두 제외한다. 위로 향한 광선으로 free를 표시하면 그 아래에 있는 낮은 물체를 놓친다.

장애물 뒤의 처리는 Autoware의 구현을 예로 들 수 있다. Autoware는 점을 수평 각도의 구간으로 나누고, 구간마다 다음 순서로 칸을 표시한다.

1. 가장 먼 점까지 free로 표시한다.
2. 장애물 점부터, 그 뒤로 일정 거리(기본값 1 m)보다 멀리 떨어진 다음 반사점까지 unknown으로 덮는다.
3. 장애물이 있는 칸을 occupied로 표시한다.

이 방식은 점의 높이를 비교하지 않는다. 차체 밑을 지난 광선이 1 m보다 먼 지면에 닿으면 unknown으로 덮는 구간이 그 점에서 끝나, 차량 뒤쪽이 free로 남을 수 있다. 3.5절의 절차에서는 이 경우를 막는 조건을 추가한다.

지도는 차량을 따라 이동시킨다. 축의 방향은 고정하고 위치만 옮긴다. 이때 지도의 원점은 칸 크기의 정수배로만 옮긴다. 칸 하나보다 작게 옮기면 이전 값을 이웃한 칸에 나누어 넣어야 하므로 경계가 흐려진다. 새로 들어온 칸은 $$l=0$$으로 초기화한다. ROS 2의 주행 소프트웨어인 Nav2와 Autoware의 구현도 원점을 칸에 맞추어 옮긴다.

### 3.2 광선이 지나는 칸 찾기

점의 좌표에서 지도의 원점을 빼고 칸의 크기로 나눈 뒤 내림하면 칸의 번호가 된다. 지도 밖의 점은 occupied로 표시하지 않고, 광선은 지도 안의 칸까지만 free로 표시한다. LiDAR의 칸과 반사된 칸 사이에서 광선이 통과한 칸은 Bresenham 알고리즘으로 찾는다. 두 칸을 잇는 선을 따라가면서 정수의 덧셈과 비교만으로 다음 칸을 정하는 방법이다. Nav2와 Autoware가 이 방식을 사용한다.

Bresenham은 선이 모서리만 조금 지나는 칸을 건너뛴다. 이웃한 광선이 대부분 그 칸을 지나므로 가까운 거리에서는 영향이 작다. 선이 지나는 모든 칸이 필요하면 칸의 경계를 차례로 계산하는 방법을 사용한다.

### 3.3 한 scan 안의 갱신 순서

광선마다 차례로 지도를 갱신하면, 한 광선이 occupied로 바꾼 칸을 이웃한 광선이 free로 낮출 수 있다. 이 문제는 광선과 거의 평행한 벽에서 생긴다. 벽에 닿은 칸 하나를 더 멀리 가는 광선들이 통과하기 때문이다.

![갱신 순서에 따른 벽의 모양](/assets/img/perc-51-occupancy-grid-map/update-order.svg){: width="760" }
_그림 2. 광선과 거의 평행한 벽을 10 scan 관측한 결과. 점선이 벽이다. 벽과 이루는 각도가 8°에서 90°인 광선을 0.5° 간격으로 사용했고, 벽까지의 옆 방향 거리는 2 m다. 모의 조건의 계산값이며 실측이 아니다._

(a)에서는 광선이 반사된 28칸 가운데 3칸이 free로 나타났다. (b)는 한 scan의 광선을 모두 모은 다음 칸마다 한 번만 갱신한 결과이며, 반사된 칸이 모두 occupied다. (b)에서 비어 있는 한 칸은 광선이 통과하기만 하고 반사되지 않은 칸이다. 광선의 간격이 넓어 생긴 것으로, 갱신 순서와 관계없다.

OctoMap도 같은 이유로 한 scan에서 occupied로 갱신한 칸은 free로 갱신하지 않는다. 칸마다 한 번만 갱신하면, 가까운 칸을 지나는 수십 개의 광선을 서로 독립인 측정으로 세는 문제도 막을 수 있다.

### 3.4 반사가 없는 광선

광선이 돌아오지 않는 이유는 여러 가지다. 측정 거리 안에 물체가 없을 수도 있지만, 어두운 물체나 비스듬한 면에서 반사된 빛이 너무 약할 수도 있다. 이 광선을 최대 측정 거리까지 free로 처리하면 검은색 차량이 있는 곳이 빈 공간으로 나타날 수 있다.

따라서 반사가 없는 광선은 기본적으로 사용하지 않는다. Nav2에서 센서로 장애물을 표시하는 obstacle layer도 무한대로 측정된 거리를 유효한 값으로 처리하는 설정이 기본으로 꺼져 있다. 대신 반사할 면이 없는 넓은 공간은 unobserved로 남는다.

### 3.5 단계별 절차

지금까지의 내용을 순서대로 정리하면 다음과 같다. 3.1절처럼 occupied를 마지막에 덮어써도 occupied가 우선하는 결과는 같다.

| 단계 | 작업 | 확인 사항 | 맞지 않을 때 |
| :---: | --- | --- | :---: |
| 1 | 점을 측정 시각의 LiDAR 위치와 방향으로 변환 | 회전하며 주행하는 동안 정지한 벽이 한 겹인지 | 측정 시각, pose, LiDAR 장착값 재확인 |
| 2 | 반사가 없는 광선, 높이 제한을 벗어난 점, 자차에 반사된 점을 제외 | 육교 아래와 자차 주변에 occupied가 없는지 | 높이 범위와 자차 영역 재확인 |
| 3 | 지도의 원점을 칸 단위로 이동 | 새로 들어온 칸이 unobserved인지 | 새 칸의 초기화 확인 |
| 4 | 지면을 제외한 점의 칸을 occupied로 표시 | 평평한 도로에 occupied가 없는지 | 지면 구분의 재조정 |
| 5 | 통과한 칸과 지면에 닿은 칸을 free로 표시 | 차량 뒤쪽이 free로 바뀌지 않는지 | 3.5절의 장애물 뒤 처리 확인 |
| 6 | 표시한 칸마다 한 번씩 더하고 범위를 제한 | 한 scan의 변화량이 $$l_{occ}$$와 $$l_{free}$$를 넘지 않는지 | 같은 칸의 중복 갱신 확인 |
| 7 | 표시하지 않은 칸의 값을 감쇠 | 가려진 칸이 정한 시간 뒤에 unobserved가 되는지 | 감쇠 상수와 기준값 재계산 |
| 8 | 기준값으로 세 상태를 정하여 출력 | 수신하는 쪽이 unobserved를 구분하는지 | 6.2절의 메시지 값 확인 |

_표 5. Scan 하나를 지도에 반영하는 절차. 한 번씩 더하는 이유는 3.3절, 범위 제한과 감쇠의 이유는 4장에서 설명한다._

5단계에서는 다음 두 종류의 칸을 free로 표시하지 않는다.

- 4단계에서 occupied로 표시한 칸
- 장애물 뒤의 칸

장애물 뒤의 칸은 같은 수평 각도 구간에서 장애물 점과 다음 반사점 사이에 있는 칸이다. 다음 조건으로 정한다.

- **다음 반사점**: 장애물 점보다 일정 거리(3.1절의 예에서는 1 m) 넘게 뒤에 있고, 장애물 점에 닿은 광선보다 위쪽 광선이 만든 점이다. 이 점이 있는 칸은 포함하지 않는다. 이런 점이 없으면 지도의 끝까지 제외한다.
- **칸의 판정**: 지도의 칸마다 LiDAR에서 칸 중심까지의 방향과 수평 거리를 계산한다. 방향이 그 구간에 속하고 거리가 장애물 점과 다음 반사점 사이이면 제외한다. Bresenham으로 선을 그어 찾으면 선이 건너뛴 칸이 free로 남을 수 있다.
- **구간의 폭**: LiDAR의 수평 각도 간격보다 넓게 정한다. 더 좁으면 점이 없는 구간이 생겨 가려진 칸이 free로 남는다. 너무 넓으면 물체 옆의 보이는 칸까지 제외된다.

이 칸은 다른 구간의 광선이 통과해도 제외한다. 우선순위는 occupied, 장애물 뒤의 칸, free 순서다.

위쪽 광선만 비교하는 이유는 3.1절에서 설명한 차체 밑의 지면 점을 제외하기 위해서다. Autoware가 선택 사항으로 제공하는 `OccupancyGridMapProjectiveBlindSpot`도 LiDAR와 장애물 점을 잇는 선보다 위쪽에 있는 점을 확인한다. 다만 이 절의 규칙은 Autoware의 방식과 같지 않으며, LiDAR 한 대가 차량을 관측하는 모의 장면에서만 확인했다. 낮은 표지판처럼 아래가 비어 있는 물체는, 그 아래로 보이는 뒤쪽 공간까지 unobserved가 될 수 있다. 여러 LiDAR의 점을 합쳐서 사용할 때는 LiDAR마다 따로 적용한다.

## 4. 움직이는 물체의 흔적과 처리 방법

### 4.1 늦게 나타나고 늦게 지워지는 이유

범위를 제한하지 않고 더하면 오래 관측한 칸일수록 값이 커진다. 상태를 바꾸려면 쌓인 값만큼 반대 관측이 필요하다. 2장의 값으로 계산하면 다음과 같다.

1초에 10번 측정하는 LiDAR가 빈 도로를 5초 동안 관측하면 칸의 값은 −20이 된다. 이 칸에 차량이 정차하면 24 scan, 즉 2.4초가 지나야 occupied가 된다. 5초 뒤에 차량이 떠나면 다시 57 scan이 지나야 free가 된다.

### 4.2 Clamping

Clamping은 누적한 값이 정한 범위를 벗어나지 않게 하는 방법이다.

$$
l_t=\min\bigl(\max(l_{t-1}+\Delta l,\ l_{min}),\ l_{max}\bigr)
$$

$$l_{min}$$은 하한, $$l_{max}$$는 상한이다. 범위가 정해지면, 칸이 매 scan 관측될 때 상태가 바뀌는 데 필요한 scan 수의 최댓값도 정해진다. 하한에 있던 칸이 occupied가 되는 scan 수 $$n_{occ}$$와, 상한에 있던 칸이 free가 되는 scan 수 $$n_{free}$$는 다음과 같다.

$$
n_{occ}=\left\lceil\frac{l_{th}-l_{min}}{l_{occ}}\right\rceil
$$

$$
n_{free}=\left\lceil\frac{l_{max}+l_{th}}{\lvert l_{free}\rvert}\right\rceil
$$

$$\lceil\ \rceil$$는 소수점 아래를 올린다는 뜻이다. OctoMap의 값을 넣으면 $$n_{occ}$$는 3, $$n_{free}$$는 10이다. 10 Hz에서 각각 0.3초와 1.0초다. **하한은 새 물체가 나타나는 시간을 제한하고, 상한은 떠난 물체가 지워지는 시간을 제한한다.** 그림 3의 (a)는 4.1절의 경우와 비교한 것이다.

![칸 하나의 log-odds 변화](/assets/img/perc-51-occupancy-grid-map/cell-history.svg){: width="760" }
_그림 3. 차량이 5초 동안 정차했다가 떠날 때 칸의 값. 회색 띠는 unobserved로 판단하는 범위다. 모의 조건의 계산값이며 실측이 아니다._

### 4.3 보이지 않는 칸의 감쇠

Clamping은 다시 관측되는 칸에만 효과가 있다. 정차한 차량의 뒤쪽처럼 가려진 칸은 갱신되지 않으므로 마지막 값이 그대로 남는다. 그사이 보행자가 그곳으로 들어가도 지도에는 계속 free로 나타난다.

이 문제가 이어지는 시간을 제한하기 위해, 이번 scan에서 갱신하지 않은 칸의 값을 0 쪽으로 줄인다.

$$
l_t=\gamma\,l_{t-1},\qquad \gamma=e^{-\Delta t/\tau}
$$

$$\Delta t$$는 scan의 간격, $$\tau$$는 이전 정보를 유지하는 시간을 정하는 상수다. 값의 크기가 $$l_{th}$$보다 작아지면 unobserved가 된다. 값이 $$l_0$$이던 칸이 unobserved가 되는 시간은 다음과 같다.

$$
t_{forget}=\tau\ln\frac{\lvert l_0\rvert}{l_{th}}
$$

Scan마다 $$\gamma=0.875$$를 곱하면 10 Hz에서 $$\tau$$는 약 0.75초다. 하한 −2에 있던 free 칸은 약 1.6초, 상한 3.5에 있던 occupied 칸은 약 2초 뒤에 unobserved가 된다. 그 전까지는 가려진 곳이 free로 남으므로 이 시간을 짧게 정한다. 그림 3의 (b)가 상한에 있던 칸의 변화다.

감쇠에는 부작용도 있다.

- 정지한 벽이나 정차한 차량도 가려져 있는 동안 지도에서 사라진다. 움직이지 않는 구조물이 필요하면 미리 만든 지도에서 따로 읽는다.
- 광선이 가끔 지나는 먼 칸은 free와 unobserved를 오간다.

따라서 지도를 사용하는 쪽은 unobserved를 free로 처리하지 않아야 한다.

이 식은 계산을 간단하게 하려고 log-odds에 직접 적용한 것이다. Autoware의 기본 방식은 확률을 0.5 쪽으로 되돌리며, 기본값에서는 0.5와의 차이가 scan마다 11분의 1로 줄어 이 글의 예보다 훨씬 빠르다.

### 4.4 지나가는 차량과 dynamic occupancy grid

정차한 차량과 달리 지나가는 차량은 칸 하나를 짧은 시간만 덮는다. 다음 표는 길이 4.5 m인 차량이 LiDAR 앞을 가로질러 옆면이 계속 보일 때, 칸 하나의 변화를 계산한 것이다. 칸은 처음에 하한 −2에 있고 10 Hz로 관측하며, 차량이 칸의 중심을 덮은 scan만 센다. 흔적의 길이는 unobserved로 남은 구간도 포함하여, 칸을 마지막으로 덮은 scan부터 free가 된 scan까지 차량이 이동한 거리다.

| 속도 | 칸을 덮는 scan 수 | Occupied로 바뀌는지 | Free가 될 때까지의 scan 수 | 흔적의 길이 |
| :---: | :---: | :---: | :---: | :---: |
| 5 m/s | 9 | 바뀜 | 10 | 5.0 m |
| 10 m/s | 4~5 | 바뀜 | 5~7 | 5.0~7.0 m |
| 20 m/s | 2~3 | 3회일 때만 바뀜 | 0~2 | 0~4.0 m |

_표 6. 지나가는 차량의 속도에 따른 칸의 변화. 모의 조건의 계산값이며 실측이 아니다._

![지나가는 차량의 흔적](/assets/img/perc-51-occupancy-grid-map/moving-trail.svg){: width="760" }
_그림 4. 오른쪽으로 지나가는 차량이 24 m 위치에 도달했을 때의 칸. 점선 사각형이 차량의 실제 위치다. 모의 조건의 계산값이며 실측이 아니다._

그림 4의 5 m/s와 10 m/s에서 차량의 앞쪽 칸은 아직 충분히 관측되지 않아 free로 남아 있다. 10 m/s의 흔적이 끊어진 이유는 칸마다 덮인 scan 수가 4회와 5회로 다르기 때문이다. 20 m/s에서는 세 번 덮인 칸만 occupied가 된다.

빠른 차량에서는 흔적보다 지도에 나타나지 않는 것이 더 큰 문제다. 이 조건에서 20 m/s로 지나가는 차량은 칸의 약 4분의 3에서 occupied가 되지 못한다. 범위를 제한하지 않고 5초 동안 빈 도로를 관측했다면, 5 m/s인 차량도 나타나지 않는다.

LiDAR 쪽으로 곧장 다가오는 차량은 조건이 더 나쁘다. 보닛과 지붕에서 반사된 점이 없고 앞면만 보인다고 가정하면, 5 m/s인 차량의 앞면은 0.5 m 칸 하나에서 1 scan만 반사된다. 이 칸의 값은 −2에서 −1.15로 오를 뿐이다. 앞면이 지나간 칸은 차체에 가려져 감쇠만 적용되며, unobserved가 되기까지 약 1.1초가 걸린다. 따라서 길이 4.5 m인 차량이 칸 위를 지나가는 0.9초 내내 그 칸은 free로 나타난다.

Autoware 문서도 빠르게 움직이는 물체의 점유 확률이 오르지 않는 것을 한계로 적었다. 대응 방법은 다음과 같다.

- **객체 검출과 추적을 함께 사용**: 움직이는 차량과 보행자는 추적 결과로 처리하고, 지도는 종류를 모르는 정지 장애물과 빈 공간에 사용한다. 객체 검출과 추적을 이미 실행하는 차량에서는 지도의 계산을 늘리지 않고 적용할 수 있으므로 먼저 검토한다.
- **$$l_{occ}$$를 크게 하거나 $$l_{min}$$을 0에 가깝게 설정**: 나타나는 시간이 짧아지지만, 잘못된 점에도 쉽게 반응한다. 하한이 −2일 때 $$l_{occ}$$가 2.25 이상이면 점 하나로도 occupied가 된다.
- **Dynamic occupancy grid**: 칸마다 점유 상태와 속도를 함께 추정한다.

객체 검출과 추적을 함께 사용해도, 추적이 놓친 물체는 지도에서 free로 나타날 수 있다. Free라는 이유만으로 물체가 없다고 판단하지 않고, 최신 scan의 장애물 점도 함께 확인한다.

Nuss 등은 속도를 가정한 입자(particle) 200만 개로 120 m × 120 m, 0.1 m 칸의 dynamic occupancy grid를 계산했다. GTX 980 GPU에서 약 50 ms의 갱신 주기 안에 이 수보다 많은 입자를 처리할 수 있다고 보고했다. 이 방법은 occupied와 free의 증거를 따로 저장하는 Dempster-Shafer 이론을 사용한다. 그래서 관측하지 않은 칸과, occupied와 free의 관측이 엇갈려 확률이 0.5에 가까워진 칸을 구분할 수 있다.

## 5. Python과 C++ 구현

### 5.1 모의 장면

코드는 벽이 있는 16 m × 8 m 공간을 0.5 m 칸으로 나누고, 다음 순서로 관측한다.

1. 벽만 있는 장면을 50 scan 관측한다.
2. 차량이 정차한 장면을 50 scan 관측한다.
3. 차량이 떠난 장면을 100 scan 관측한다.
4. 자차가 scan마다 0.5 m씩 8 m 전진한 뒤, 왼쪽으로 약 37° 회전하여 10 scan 관측한다.

두 언어의 출력을 비교할 수 있도록 난수와 삼각함수를 쓰지 않았다. LiDAR의 방향은 각도 대신 $$\cos\psi$$와 $$\sin\psi$$로 입력한다. 광선은 앞쪽 약 ±43° 범위에 121개이며 각도의 간격은 일정하지 않다. 높이가 없는 2차원 scan이므로 3.1절의 지면 구분, 장애물 뒤의 처리, 높이의 제한은 들어 있지 않다. 자차에 반사된 점도 없으므로 제외하는 처리를 넣지 않았다. 지도도 이동시키지 않는다.

한 scan의 점은 모두 같은 시각에 측정했다고 가정하여 scan마다 pose 하나를 사용한다. 이 pose는 장착 위치를 이미 합친 LiDAR의 위치와 방향이다.

### 5.2 코드

Python 코드다. `Grid.update`가 3.5절의 1단계와 4~7단계, `Grid.state`가 8단계에 해당한다. 2단계 가운데 반사가 없는 광선의 제외는 모의 측정을 만드는 `measure`에서 처리한다. 2단계의 나머지와 3단계는 5.1절에서 밝힌 대로 넣지 않았다.

```python
from __future__ import annotations

import math

WIDTH, HEIGHT, RES = 32, 16, 0.5         # 16 m x 8 m
MAX_RANGE = 20.0
L_OCC, L_FREE = 0.85, -0.4               # OctoMap(2013)
L_TH = 0.25                              # 상태를 정하는 기준
GAMMA = 0.875                            # scan마다 적용하는 감쇠
CAR = (7.25, 3.25, 9.25, 5.25)           # x0, y0, x1, y1
WALL = (14.25, 0.75, 14.75, 6.75)
# LiDAR 좌표의 광선 방향. 앞쪽 약 ±43°
RAYS = [(16.0, 0.25 * (k - 60)) for k in range(121)]

Box = tuple[float, float, float, float]
Cell = tuple[int, int]


def cast(x: float, y: float, dx: float, dy: float, boxes: list[Box]) -> float:
    """가장 가까운 상자까지의 거리를 광선 벡터 (dx, dy)의 길이로 나눈 값. 반사가 없으면 inf."""
    best = math.inf
    for x0, y0, x1, y1 in boxes:
        near, far = 0.0, math.inf
        for p, d, lo, hi in ((x, dx, x0, x1), (y, dy, y0, y1)):
            if d == 0.0:
                if p < lo or p > hi:
                    far = -1.0
                continue
            a, b = (lo - p) / d, (hi - p) / d
            near, far = max(near, min(a, b)), min(far, max(a, b))
        if near <= far:
            best = min(best, near)
    return best if best * best * (dx * dx + dy * dy) <= MAX_RANGE**2 else math.inf


def measure(pose: tuple[float, ...], boxes: list[Box]) -> list[tuple[float, float]]:
    """모의 LiDAR. 반사된 점을 LiDAR 좌표로 돌려준다."""
    x, y, c, s = pose                    # c = cos(yaw), s = sin(yaw)
    points = []
    for u, v in RAYS:
        t = cast(x, y, c * u - s * v, s * u + c * v, boxes)
        if t < math.inf:
            points.append((t * u, t * v))
    return points


def line(a: Cell, b: Cell) -> list[Cell]:
    """Bresenham. 끝점 b는 포함하지 않는다."""
    (x, y), (x1, y1) = a, b
    dx, dy = abs(x1 - x), -abs(y1 - y)
    sx, sy = (1 if x < x1 else -1), (1 if y < y1 else -1)
    err, cells = dx + dy, []
    while (x, y) != (x1, y1):
        cells.append((x, y))
        e2 = 2 * err
        if e2 >= dy:
            err, x = err + dy, x + sx
        if e2 <= dx:
            err, y = err + dx, y + sy
    return cells


class Grid:
    def __init__(self, l_min: float, l_max: float) -> None:
        self.l_min, self.l_max = l_min, l_max
        self.value = [0.0] * (WIDTH * HEIGHT)

    def update(self, pose: tuple[float, ...], points: list[tuple[float, float]]) -> None:
        x, y, c, s = pose
        origin = (math.floor(x / RES), math.floor(y / RES))
        ends = [(math.floor((x + (c * u - s * v)) / RES), math.floor((y + (s * u + c * v)) / RES))
                for u, v in points]
        occupied = set(ends)
        free = {cell for end in ends for cell in line(origin, end)} - occupied
        for iy in range(HEIGHT):
            for ix in range(WIDTH):
                i, cell = iy * WIDTH + ix, (ix, iy)
                if cell in occupied or cell in free:
                    step = L_OCC if cell in occupied else L_FREE
                    self.value[i] = min(self.l_max, max(self.l_min, self.value[i] + step))
                else:
                    self.value[i] *= GAMMA

    def state(self, cell: Cell) -> str:
        value = self.value[cell[1] * WIDTH + cell[0]]
        return "#" if value >= L_TH else "." if value <= -L_TH else "?"


def advance(grid: Grid, pose: tuple[float, ...], boxes: list[Box], scans: int,
            watch: list[tuple[Cell, str]]) -> list[int]:
    """scans번 갱신하고, 칸마다 목표 상태가 된 첫 scan의 번호를 돌려준다."""
    first = [0] * len(watch)
    for n in range(1, scans + 1):
        grid.update(pose, measure(pose, boxes))
        for k, (cell, target) in enumerate(watch):
            if first[k] == 0 and grid.state(cell) == target:
                first[k] = n
    return first


def run(name: str, l_min: float, l_max: float, show: bool) -> None:
    grid, pose = Grid(l_min, l_max), (0.25, 2.25, 1.0, 0.0)
    front, hidden = (14, 8), (28, 11)    # 차량의 앞면, 차량에 가려지는 벽
    advance(grid, pose, [WALL], 50, [])
    appear, lost = advance(grid, pose, [CAR, WALL], 50, [(front, "#"), (hidden, "?")])
    if show:
        for iy in reversed(range(HEIGHT)):
            print("".join(grid.state((ix, iy)) for ix in range(WIDTH)))
    leave = advance(grid, pose, [WALL], 100, [(front, ".")])[0]
    print(f"{name}: appear={appear} hidden={lost} leave={leave}")
    for n in range(1, 17):               # 자차가 scan마다 0.5 m 전진
        pose = (0.25 + 0.5 * n, 2.25, 1.0, 0.0)
        grid.update(pose, measure(pose, [WALL]))
    pose = (8.25, 2.25, 0.8, 0.6)        # 왼쪽으로 약 37° 회전
    advance(grid, pose, [WALL], 10, [])
    cells = [grid.state((ix, iy)) for iy in range(HEIGHT) for ix in range(WIDTH)]
    print(f"{name}: occupied={cells.count('#')} free={cells.count('.')} "
          f"unobserved={cells.count('?')}")


if __name__ == "__main__":
    run("clamped  ", -2.0, 3.5, True)
    run("unclamped", -math.inf, math.inf, False)
```

C++17 코드다. 크기가 정해진 배열만 사용하여 동적 메모리를 쓰지 않으며, 계산 순서는 Python과 같다.

{% raw %}
```cpp
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <iostream>
#include <limits>
#include <string_view>

namespace ogm {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr std::int32_t width{32};  // 16 m x 8 m
constexpr std::int32_t height{16};
constexpr float64_t res{0.5};
constexpr float64_t max_range{20.0};
constexpr float64_t l_occ{0.85};  // OctoMap(2013)
constexpr float64_t l_free{-0.4};
constexpr float64_t l_th{0.25};    // 상태를 정하는 기준
constexpr float64_t gamma{0.875};  // scan마다 적용하는 감쇠
constexpr float64_t inf{std::numeric_limits<float64_t>::infinity()};
constexpr std::size_t ray_count{121U};
constexpr std::size_t cell_count{static_cast<std::size_t>(width) * static_cast<std::size_t>(height)};

struct Point {
  float64_t x{0.0};
  float64_t y{0.0};
};

struct Pose {
  float64_t x{0.0};
  float64_t y{0.0};
  float64_t c{1.0};  // cos(yaw)
  float64_t s{0.0};  // sin(yaw)
};

struct Box {
  Point lo{};
  Point hi{};
};

struct Scan {
  std::array<Point, ray_count> points{};
  std::size_t size{0U};
};

struct Cell {
  std::int32_t x{0};
  std::int32_t y{0};
};

constexpr Box car{{7.25, 3.25}, {9.25, 5.25}};
constexpr Box wall{{14.25, 0.75}, {14.75, 6.75}};

// 한 축에서 광선이 상자 안에 있는 구간으로 [near, far]를 줄인다.
inline void clip(const float64_t p, const float64_t d, const float64_t lo, const float64_t hi,
                 float64_t& near, float64_t& far) noexcept {
  if (std::abs(d) > 0.0) {
    const float64_t a{(lo - p) / d};
    const float64_t b{(hi - p) / d};
    near = std::max(near, std::min(a, b));
    far = std::min(far, std::max(a, b));
  } else if ((p < lo) || (p > hi)) {
    far = -1.0;
  } else {
    // 광선이 이 축과 수직이고 상자의 범위 안에 있으면 구간이 줄지 않는다.
  }
}

// 가장 가까운 상자까지의 거리를 광선 벡터 d의 길이로 나눈 값. 반사가 없으면 inf.
template <std::size_t N>
[[nodiscard]] float64_t cast(const Point& from, const Point& d, const std::array<Box, N>& boxes) noexcept {
  float64_t best{inf};
  for (const Box& box : boxes) {
    float64_t near{0.0};
    float64_t far{inf};
    clip(from.x, d.x, box.lo.x, box.hi.x, near, far);
    clip(from.y, d.y, box.lo.y, box.hi.y, near, far);
    if (near <= far) {
      best = std::min(best, near);
    }
  }
  const float64_t squared{best * best * ((d.x * d.x) + (d.y * d.y))};
  return (squared <= (max_range * max_range)) ? best : inf;
}

// 모의 LiDAR. 반사된 점을 LiDAR 좌표로 돌려준다.
template <std::size_t N>
[[nodiscard]] Scan measure(const Pose& pose, const std::array<Box, N>& boxes) noexcept {
  Scan scan{};
  for (std::size_t k{0U}; k < ray_count; ++k) {
    const Point ray{16.0, 0.25 * (static_cast<float64_t>(k) - 60.0)};
    const Point d{(pose.c * ray.x) - (pose.s * ray.y), (pose.s * ray.x) + (pose.c * ray.y)};
    const float64_t t{cast(Point{pose.x, pose.y}, d, boxes)};
    if (t < inf) {
      scan.points[scan.size] = Point{t * ray.x, t * ray.y};
      ++scan.size;
    }
  }
  return scan;
}

[[nodiscard]] inline Cell to_cell(const float64_t x, const float64_t y) noexcept {
  return Cell{static_cast<std::int32_t>(std::floor(x / res)), static_cast<std::int32_t>(std::floor(y / res))};
}

enum class Mark : std::uint8_t { none, free, occupied };

class Grid {
 public:
  constexpr Grid(const float64_t l_min, const float64_t l_max) noexcept : l_min_{l_min}, l_max_{l_max} {}

  void update(const Pose& pose, const Scan& scan) noexcept {
    const Cell origin{to_cell(pose.x, pose.y)};
    std::array<Cell, ray_count> ends{};
    Marks marks{};
    for (std::size_t k{0U}; k < scan.size; ++k) {
      const Point& p{scan.points[k]};
      ends[k] = to_cell(pose.x + ((pose.c * p.x) - (pose.s * p.y)), pose.y + ((pose.s * p.x) + (pose.c * p.y)));
      mark_line(marks, origin, ends[k]);
    }
    for (std::size_t k{0U}; k < scan.size; ++k) {  // occupied가 우선하도록 나중에 표시한다.
      set(marks, ends[k], Mark::occupied);
    }
    for (std::size_t i{0U}; i < cell_count; ++i) {
      if (marks[i] != Mark::none) {
        const float64_t step{(marks[i] == Mark::occupied) ? l_occ : l_free};
        value_[i] = std::min(l_max_, std::max(l_min_, value_[i] + step));
      } else {
        value_[i] *= gamma;
      }
    }
  }

  [[nodiscard]] char state(const Cell& cell) const noexcept {
    const float64_t value{value_[index(cell)]};
    return (value >= l_th) ? '#' : ((value <= -l_th) ? '.' : '?');
  }

 private:
  using Marks = std::array<Mark, cell_count>;

  [[nodiscard]] static std::size_t index(const Cell& cell) noexcept {
    return (static_cast<std::size_t>(cell.y) * static_cast<std::size_t>(width)) +
           static_cast<std::size_t>(cell.x);
  }

  // Bresenham으로 지나는 칸을 free로 표시한다. 끝점 b는 포함하지 않는다.
  static void mark_line(Marks& marks, const Cell& a, const Cell& b) noexcept {
    Cell p{a};
    const std::int32_t dx{std::abs(b.x - a.x)};
    const std::int32_t dy{-std::abs(b.y - a.y)};
    const std::int32_t sx{(a.x < b.x) ? 1 : -1};
    const std::int32_t sy{(a.y < b.y) ? 1 : -1};
    std::int32_t err{dx + dy};
    while ((p.x != b.x) || (p.y != b.y)) {
      set(marks, p, Mark::free);
      const std::int32_t e2{2 * err};
      if (e2 >= dy) {
        err += dy;
        p.x += sx;
      }
      if (e2 <= dx) {
        err += dx;
        p.y += sy;
      }
    }
  }

  static void set(Marks& marks, const Cell& cell, const Mark mark) noexcept {
    if ((cell.x >= 0) && (cell.x < width) && (cell.y >= 0) && (cell.y < height)) {
      marks[index(cell)] = mark;
    }
  }

  float64_t l_min_;
  float64_t l_max_;
  std::array<float64_t, cell_count> value_{};
};

struct Watch {
  Cell cell{};
  char target{'?'};
  std::int32_t first{0};
};

// scans번 갱신하고, 칸마다 목표 상태가 된 첫 scan의 번호를 기록한다.
template <std::size_t N, std::size_t M>
void advance(Grid& grid, const Pose& pose, const std::array<Box, N>& boxes, const std::int32_t scans,
             std::array<Watch, M>& watch) noexcept {
  for (std::int32_t n{1}; n <= scans; ++n) {
    grid.update(pose, measure(pose, boxes));
    for (Watch& w : watch) {
      const bool reached{grid.state(w.cell) == w.target};
      if (reached && (w.first == 0)) {
        w.first = n;
      }
    }
  }
}

inline void run(const std::string_view name, const float64_t l_min, const float64_t l_max, const bool show) {
  Grid grid{l_min, l_max};
  Pose pose{0.25, 2.25, 1.0, 0.0};
  const Cell front{14, 8};    // 차량의 앞면
  const Cell hidden{28, 11};  // 차량에 가려지는 벽
  const std::array<Box, 1U> empty_scene{wall};
  const std::array<Box, 2U> parked_scene{car, wall};
  std::array<Watch, 0U> none{};
  std::array<Watch, 2U> parked{Watch{front, '#', 0}, Watch{hidden, '?', 0}};
  std::array<Watch, 1U> left{Watch{front, '.', 0}};
  advance(grid, pose, empty_scene, 50, none);
  advance(grid, pose, parked_scene, 50, parked);
  if (show) {
    for (std::int32_t y{height - 1}; y >= 0; --y) {
      for (std::int32_t x{0}; x < width; ++x) {
        std::cout << grid.state(Cell{x, y});
      }
      std::cout << '\n';
    }
  }
  advance(grid, pose, empty_scene, 100, left);
  std::cout << name << ": appear=" << parked[0].first << " hidden=" << parked[1].first
            << " leave=" << left[0].first << '\n';
  for (std::int32_t n{1}; n <= 16; ++n) {  // 자차가 scan마다 0.5 m 전진
    pose.x = 0.25 + (0.5 * static_cast<float64_t>(n));
    grid.update(pose, measure(pose, empty_scene));
  }
  pose.c = 0.8;  // 왼쪽으로 약 37° 회전
  pose.s = 0.6;
  advance(grid, pose, empty_scene, 10, none);
  std::array<std::int32_t, 3U> count{0, 0, 0};
  for (std::int32_t y{0}; y < height; ++y) {
    for (std::int32_t x{0}; x < width; ++x) {
      const char state{grid.state(Cell{x, y})};
      const std::size_t k{(state == '#') ? 0U : ((state == '.') ? 1U : 2U)};
      ++count[k];
    }
  }
  std::cout << name << ": occupied=" << count[0] << " free=" << count[1] << " unobserved=" << count[2] << '\n';
}

}  // namespace ogm

int main() {
  try {
    ogm::run("clamped  ", -2.0, 3.5, true);
    ogm::run("unclamped", -ogm::inf, ogm::inf, false);
  } catch (...) {
    return 1;
  }
  return 0;
}
```
{% endraw %}

### 5.3 출력과 해석

두 코드의 출력은 같다. 지도에서 `#`은 occupied, `.`은 free, `?`는 unobserved다.

```text
????????????????????????????????
????????????????????????????????
????????????????????????????????
????????????????????????????????
????????????????????????????????
?????????????.#?????????????????
???????????...#?????????????????
?????????.....#?????????????????
??????........#?????????....#???
????..........#.#...........#???
??..........................#???
............................#???
?????.......................#???
??????????????..............#???
????????????????????????....#???
????????????????????????????????
clamped  : appear=3 hidden=20 leave=10
clamped  : occupied=13 free=113 unobserved=386
unclamped: appear=24 hidden=39 leave=57
unclamped: occupied=13 free=191 unobserved=308
```

지도는 차량이 정차한 지 50 scan이 지난 상태이며, 그림 5의 (b)와 같다. `appear`는 차량의 앞면이 occupied가 되는 데 걸린 scan 수, `hidden`은 차량에 가려진 벽이 unobserved가 되는 데 걸린 scan 수, `leave`는 차량이 떠난 뒤 free가 되는 데 걸린 scan 수다. `occupied`로 시작하는 값은 자차의 이동과 회전까지 마친 지도의 칸 수이며, `clamped`의 값이 그림 5의 (c)에 해당한다. `unclamped`는 쌓인 값이 커서 감쇠에 시간이 더 걸린다. 그래서 자차가 전진하고 회전하는 동안 시야에서 벗어난 칸이 아직 free로 남아, `clamped`보다 free가 많다.

| 항목 | 범위 제한 있음 | 범위 제한 없음 |
| :---: | :---: | :---: |
| 차량이 나타남 | 3 scan(0.3초) | 24 scan(2.4초) |
| 가려진 벽이 unobserved가 됨 | 20 scan(2.0초) | 39 scan(3.9초) |
| 차량이 지워짐 | 10 scan(1.0초) | 57 scan(5.7초) |

_표 7. 상태가 바뀌는 데 걸린 scan 수. 괄호는 10 Hz일 때의 시간이다. 모의 조건의 계산값이며 실측이 아니다._

두 경우 모두 감쇠는 적용했다. 범위를 제한한 결과는 4.2절과 4.3절의 식으로 계산한 값을 scan 단위로 올린 것과 같다. 범위를 제한하지 않으면 가려진 벽도 늦게 unobserved가 된다. 50 scan 동안 쌓인 값이 42.5여서 감쇠에 시간이 더 걸리기 때문이다.

![누적한 지도의 변화](/assets/img/perc-51-occupancy-grid-map/accumulated-map.svg){: width="700" }
_그림 5. 범위를 제한했을 때의 지도. 화살표는 LiDAR가 향한 방향이다. 모의 조건의 계산값이며 실측이 아니다._

(b)에서 차량 뒤의 벽과 빈 공간은 unobserved로 바뀌었다. 차량의 옆면은 광선과 거의 평행하여 광선 두 개만 닿았고, 그중 하나는 앞면과 같은 칸에 들어간다. 그래서 옆면에서는 한 칸만 따로 occupied로 보인다. 광선이 통과한 나머지 칸은 차량과 겹쳐도 free다. 비스듬한 면에서 반사점의 간격이 넓어지는 현상이며, 6.3절에서 설명한다.

(c)에서는 자차가 이동하고 회전한 뒤에도 벽이 한 겹이다. `Grid.update`의 회전 식에서만 $$\sin\psi$$의 부호를 반대로 바꾸면 free 칸이 113개에서 126개로 달라지므로, 이 장면으로 회전 식의 오류를 확인할 수 있다. 모의 측정을 만드는 `measure`의 식은 그대로 두어야 한다. 자차의 뒤쪽은 보이지 않은 지 16 scan(1.6초)이 지난 칸부터 unobserved로 바뀌었다.

## 6. 설정값과 한계, 검증

### 6.1 설정값을 정하는 순서

공개 구현의 값을 그대로 옮기지 않고, 허용할 시간에서 역산한다. 허용할 시간 $$T$$는 scan의 간격 $$\Delta t$$로 나누고 소수점 아래를 버려 scan 수 $$n$$으로 바꾼다. 코드에서는 0.3/0.1이 3보다 조금 작게 계산될 수 있으므로, 아주 작은 값을 더한 뒤 소수점 아래를 버린다.

1. **칸의 크기**: 지도에서 구분해야 할 가장 작은 물체와 틈을 기준으로 정한다. 칸을 절반으로 줄이면 칸의 수는 4배가 된다.
2. **$$l_{occ}$$, $$l_{free}$$, $$l_{th}$$**: 측정 하나를 얼마나 신뢰할지로 정한다. 잘못된 점이 많으면 $$l_{occ}$$를 작게 한다. $$l_{th}$$는 $$l_{occ}$$와 $$l_{free}$$의 크기보다 작게 정해야 처음 보는 칸의 상태가 관측 한 번으로 정해진다.
3. **$$l_{min}$$**: 물체가 나타날 때까지 허용할 scan 수 $$n$$으로 정한다. $$l_{min}\ge l_{th}-n\,l_{occ}$$를 만족해야 한다.
4. **$$l_{max}$$**: 떠난 물체가 지워질 때까지 허용할 scan 수 $$n$$으로 정한다. $$l_{max}\le n\,\lvert l_{free}\rvert-l_{th}$$를 만족해야 한다.
5. **$$\tau$$**: 가려진 free 칸을 유지할 scan 수 $$n$$으로 정한다. $$\tau\le n\,\Delta t/\ln(\lvert l_{min}\rvert/l_{th})$$를 만족해야 한다. 짧을수록 가려진 곳의 변화를 놓칠 위험이 작지만, 가끔 관측되는 먼 칸도 빨리 unobserved가 된다.

3번과 4번에서는 $$l_{min}<-l_{th}$$와 $$l_{max}>l_{th}$$도 만족해야 한다. 그렇지 않으면 칸이 free나 occupied가 될 수 없다.

3번과 4번의 식은 매 scan 관측되는 칸에만 성립한다. 가끔 관측되는 칸은 정한 시간보다 늦게 바뀔 수 있다. 떠난 물체의 뒤에 반사할 면이 없으면 그 칸은 감쇠로만 바뀐다. 이런 칸도 지워질 때까지 허용할 $$n$$ scan 안에 unobserved로 바꾸려면 $$\tau\le n\,\Delta t/\ln(l_{max}/l_{th})$$도 만족해야 한다.

$$l_{min}$$과 $$l_{max}$$는 만족하는 범위에서 0에서 먼 값을 선택한다. 정한 시간을 지키면서 잘못된 점의 영향을 작게 할 수 있기 때문이다. 다만 경계값을 그대로 넣으면 부동소수점 오차로 1 scan이 늘 수 있으므로 경계보다 조금 0에 가깝게 정한다. 두 조건을 함께 만족하는 값이 없으면 허용할 scan 수를 늘리거나 2번의 값을 다시 정한다.

예를 들어 10 Hz에서 나타나는 데 0.3초, 지워지는 데 0.5초, 가려진 free 칸을 유지하는 데 1초를 허용한다고 가정한다. $$l_{occ}$$, $$l_{free}$$, $$l_{th}$$는 이 글의 값을 사용한다. Scan 수는 각각 3과 5이므로 $$l_{min}$$은 −2.3 이상, $$l_{max}$$는 1.75 이하다. 경계보다 조금 0에 가깝게 −2.2와 1.7로 정하면 $$\tau$$는 약 0.4598초 이하여야 한다. 반올림하면 1 scan이 늘 수 있으므로 내림하여 0.45초로 정한다. 이때 뒤에 반사할 면이 없는 칸은 차량이 떠난 뒤 0.9초 동안 occupied로 남는다. 이런 칸도 0.5초 안에 unobserved로 바꾸려면 $$\tau$$를 0.26초로 줄인다. 대신 가려진 free 칸을 유지하는 시간도 0.6초로 줄어든다.

나타나는 시간을 줄이면 오검출이 늘어난다. 이 글의 값에서 하한에 있던 free 칸은 잘못된 점이 두 번 이어져도 occupied가 되지 않는다. 반사된 칸의 확률을 0.95, 통과한 칸의 확률을 0.2로 바꾸면 $$l_{occ}$$는 2.94, $$l_{free}$$는 −1.39가 된다. 하한 −2와 상한 3.5를 그대로 두면 물체는 1 scan 만에 나타나고 3 scan 만에 지워진다. 대신 비나 먼지에서 반사된 점 하나도 바로 occupied가 된다.

다음 표는 공개 구현의 기본값이다. Cartographer는 LiDAR로 위치 추정과 지도 작성을 함께 하는 소프트웨어다.

| 항목 | OctoMap | Cartographer 2D | Autoware |
| :---: | :---: | :---: | :---: |
| 반사된 칸의 확률 | 0.7 | 0.55 | 0.95 |
| 통과한 칸의 확률 | 0.4 | 0.49 | 0.2 |
| 확률의 범위 | 0.12~0.97 | 0.1~0.9 | 0.004~0.996 |
| 관측하지 않은 칸 | 변화 없음 | 변화 없음 | 0.5로 되돌림 |
| 칸의 크기 | 사용자 지정 | 0.05 m | 0.5 m |

_표 8. 공개 구현의 기본값. OctoMap은 논문(2013)의 값이고, Cartographer와 Autoware는 2027년 1월 2일에 확인한 저장소의 값이다. Autoware는 여러 scan을 누적하는 point cloud 기반 설정이며, 확률의 범위는 코드의 제한값을 환산한 것이다._

OctoMap과 Cartographer는 관측 하나의 영향이 작아 정지한 환경에서 잘못된 점에 덜 반응한다. OctoMap 논문은 −2와 3.5를 대부분 정지한 환경에 맞춘 값이라고 설명했다. Autoware는 관측 하나의 영향이 크고 관측하지 않은 칸의 이전 정보는 한두 scan 만에 지운다. 이 글의 예제는 계산을 따라가기 쉽도록 OctoMap의 값을 사용했으며, 주행 차량에 권장하는 값은 아니다.

### 6.2 출력 메시지의 값

ROS 2에서는 지도를 `nav_msgs/OccupancyGrid`로 주고받는다. 값의 의미는 발행하는 노드마다 다르므로 수신하기 전에 확인해야 한다.

- 현재 ROS 2의 메시지 정의는 값의 의미가 응용에 따라 다르다고 설명한다. 흔한 예로 0은 비어 있음, 1은 확실한 점유, −1은 unknown을 든다. 0~100을 확률로 쓰는 정의는 ROS 1의 메시지에 있던 것이다.
- Nav2의 costmap(칸마다 주행 비용을 저장한 지도)은 0~100의 값을 점유 확률이 아니라 주행 비용으로 사용하고, unknown을 −1로 나타낸다. 다만 `track_unknown_space`가 기본값인 false이면 관측하지 않은 칸도 0으로 출력한다. Nav2가 제공하는 예제 설정은 전체 경로 계획에 쓰는 global costmap에서만 이 값을 true로 바꾸므로, 사용하는 설정 파일을 확인한다.
- Autoware는 1~99의 확률을 출력하므로 관측하지 않은 칸은 −1이 아니라 50 근처의 값이 된다. −1만 확인하는 노드는 이 칸을 찾지 못하므로 50 주변의 범위로 판정한다.

### 6.3 한계

**차량의 pose 오차**는 지도를 어긋나게 한다. 위치 오차는 모든 칸에 같은 크기로, 방향 오차는 먼 칸일수록 크게 나타난다. 방향이 $$\delta\psi$$만큼 틀리면 거리 $$r$$의 점은 옆으로 약 $$r\,\delta\psi$$만큼 어긋난다. 50 m 거리에서 방향이 1° 틀리면 0.87 m로, 0.5 m 칸 하나보다 크다. 오차가 scan마다 달라지면 벽이 두 겹으로 나타난다. 측정 시각이 0.1초 틀리면 20 m/s로 주행하는 차량에서 2 m가 어긋난다. 위치 추정값이 갑자기 보정되어도 이전에 쌓은 칸이 모두 어긋난다. 그래서 짧은 시간의 주변 지도에는 연속으로 변하는 위치 추정값을 사용한다.

**광선의 간격**은 거리에 비례하여 넓어진다. 수평 각도 간격이 0.2°이면 50 m에서 0.17 m, 100 m에서 0.35 m이고, 약 143 m에서 0.5 m 칸보다 넓어진다. 이 값은 광선에 수직인 면의 간격이다. 비스듬한 면에서는 더 넓어져, 면과 광선의 각도가 10°이면 50 m에서도 약 1.0 m가 된다. 간격이 칸보다 넓어지면 광선이 지나지 않는 칸이 생긴다. 빈 칸은 free로 채우지 않고 unobserved로 둔다.

**높이 정보**는 2차원 지도에서 사라진다. 높이 1.8 m에서 내려간 광선이 50 m 앞의 지면에 닿는다고 가정하면, 30 m 지점에서의 높이는 0.72 m다. 이 광선은 30 m 지점에 있는 높이 0.3 m인 물체의 위를 지나가면서 그 칸을 free로 만든다. 물체에 닿는 다른 광선이 있어야 occupied가 된다. 높이 0.3 m인 물체가 차지하는 수직 각도는 약 0.57°이므로, 수직 간격이 이보다 넓은 LiDAR는 물체를 놓칠 수 있다. 반대로 육교와 표지판은 높이로 제외하지 않으면 도로를 막는 장애물로 나타난다.

**칸이 서로 독립이라는 가정**도 실제와 다르다. 차량처럼 이어진 물체는 이웃한 칸이 함께 차 있을 가능성이 높지만, 이 방법은 그 정보를 사용하지 않는다.

### 6.4 검증과 증상별 원인

구현한 뒤에는 차량이 정차했다가 떠나는 장면을 기록한다. 차량 뒤에 벽처럼 반사할 면이 있어 칸이 매 scan 관측되는 장소를 선택하고, LiDAR를 향한 면에서 매 scan 반사되는 칸을 확인한다. 나타나는 시간은 그 칸에서 처음 반사된 scan부터, 지워지는 시간은 차량이 떠난 뒤 광선이 처음 통과한 scan부터 센다. 나타나고 지워지는 scan 수는 4.2절의 식 이하여야 하며, 값이 하한과 상한에 도달한 칸에서는 식과 같아야 한다. 반사할 면이 없는 칸은 4.3절의 시간이 지나면 unobserved가 되는지 확인한다. 다음 표는 지도에 나타난 증상으로 원인을 찾을 때 사용한다.

| 증상 | 가능한 원인 | 확인할 절 |
| :---: | --- | :---: |
| 벽이 두 겹이거나 두꺼움 | 측정 시각과 pose의 불일치, LiDAR 장착값의 오차 | 6.3 |
| 비스듬한 벽에 구멍이 생김 | 광선마다 차례로 갱신, 넓은 광선 간격 | 3.3, 6.3 |
| 떠난 차량이 오래 남음 | 상한이 없거나 너무 큼, 뒤쪽 반사가 없는 칸의 감쇠 누락 | 3.4, 4.2, 4.3 |
| 새 차량이 늦게 나타남 | 하한이 없거나 0에서 너무 멂 | 4.2 |
| 빠른 차량이 나타나지 않음 | 칸을 덮는 scan 수의 부족 | 4.4 |
| 차량 뒤쪽이 free로 나타남 | 장애물 뒤의 처리 누락, 감쇠 누락 | 3.5, 4.3 |
| 도로 전체가 occupied | 지면 점의 구분 실패 | 3.1 |
| 어두운 차량이 있는 곳이 free | 반사가 없는 광선을 free로 처리 | 3.4 |

_표 9. 지도에 나타난 증상과 원인._

## 정리

- Occupancy grid map은 칸마다 점유 확률을 저장하고, 기준값으로 occupied, free, unobserved를 구분한다.
- 확률을 log-odds로 바꾸면 여러 scan을 덧셈으로 합칠 수 있다. 한 scan에서는 칸마다 한 번만 갱신하고 occupied를 우선한다.
- Clamping의 하한은 새 물체가 나타나는 시간을, 상한은 떠난 물체가 지워지는 시간을 제한한다.
- 가려진 칸에는 clamping이 효과가 없으므로, 값을 감쇠시켜 unobserved로 되돌린다.
- 빠르게 지나가는 물체와 자차 쪽으로 다가오는 물체는 지도에 나타나지 않을 수 있으므로, 객체 추적이나 dynamic occupancy grid를 함께 사용하고 최신 scan의 장애물 점도 확인한다.

## 참고 자료

- A. Elfes, "Using Occupancy Grids for Mobile Robot Perception and Navigation," Computer, 22(6), 1989. <https://doi.org/10.1109/2.30720>
- S. Thrun, "Robotic Mapping: A Survey," Carnegie Mellon University, 2002. <https://www.cs.cmu.edu/~thrun/papers/thrun.mapping-tr.html>
- A. Hornung 외, "OctoMap: An Efficient Probabilistic 3D Mapping Framework Based on Octrees," Autonomous Robots, 34(3), 2013. <https://doi.org/10.1007/s10514-012-9321-0>
- D. Nuss 외, "A Random Finite Set Approach for Dynamic Occupancy Grid Maps with Real-Time Application," International Journal of Robotics Research, 37(8), 2018(arXiv판으로 확인). <https://arxiv.org/abs/1605.02406>
- X. Tian 외, "Occ3D: A Large-Scale 3D Occupancy Prediction Benchmark for Autonomous Driving," NeurIPS Datasets and Benchmarks Track, 2023. <https://arxiv.org/abs/2304.14365>
- Autoware Foundation, "autoware_probabilistic_occupancy_grid_map," Autoware Universe Documentation, 2027년 1월 2일 확인. <https://autowarefoundation.github.io/autoware_universe/main/perception/autoware_probabilistic_occupancy_grid_map/>
- Open Navigation, "nav2_costmap_2d," GitHub, 2027년 1월 2일 확인. <https://github.com/ros-navigation/navigation2/tree/main/nav2_costmap_2d>
- Open Navigation, "nav2_params.yaml," GitHub, 2027년 1월 2일 확인. <https://github.com/ros-navigation/navigation2/blob/main/nav2_bringup/params/nav2_params.yaml>
- Cartographer Authors, "Cartographer," GitHub, 2027년 1월 2일 확인. <https://github.com/cartographer-project/cartographer>
- ROS 2, "nav_msgs/msg/OccupancyGrid," GitHub, 2027년 1월 2일 확인. <https://github.com/ros2/common_interfaces/blob/rolling/nav_msgs/msg/OccupancyGrid.msg>
- ROS 1, "nav_msgs/OccupancyGrid," GitHub, 2027년 1월 2일 확인. <https://github.com/ros/common_msgs/blob/noetic-devel/nav_msgs/msg/OccupancyGrid.msg>

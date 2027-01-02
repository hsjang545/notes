---
title: "VLA 모델의 구조와 구성 요소"
description: "자율주행 VLA 모델이 카메라 영상, 차량 상태, 주행 명령으로 trajectory를 출력하는 과정과 vision encoder, language model, action 출력부의 선택 기준을 설명한다."
date: 2027-01-02 09:00:00 +0900
categories: [E2E·VLA, VLA 모델]
tags: [vla, vlm, end-to-end, vision-encoder, action-expert, trajectory, vision-token]
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: 자율주행 VLA 모델이 센서 입력에서 trajectory를 출력하는 과정과 구성 요소별 선택 기준을 설명한다.
> - **대상**: E2E 자율주행과 VLA를 처음 공부하거나 모델의 구성을 정해야 하는 엔지니어와 대학원생
> - **다루는 내용**
>   1. **VLA 모델이 필요해진 배경과 권장 구조**: 배경, 정의, action 출력부의 후보, 대표 모델, 권장
>   2. **입력에서 trajectory까지의 처리 과정**: 전체 흐름, 공개 모델의 token 열
>   3. **Vision encoder와 영상 token 수**: token 수의 계산, 해상도와 먼 대상, token을 줄이는 방법, 사전 학습
>   4. **Language model과 차량 상태, 주행 명령 입력**: 모델의 크기, reasoning 문장, 입력 방법과 주의할 점
>   5. **Action 출력부**: 출력 표현, 생성 방식, 지연과 품질, VLM과 함께 학습하는 방법
>   6. **VLA 구조의 한계와 학습한 모델의 확인**: 영상을 사용하지 않는 문제, 3D 위치와 검증, 확인 절차
> - **기준 자료**: Alpamayo-R1 논문, Alpamayo 1.5의 모델 카드와 설정 파일, SimLingo, AutoVLA, EMMA 논문(2027년 1월 확인)
{: .prompt-summary }

## 1. VLA 모델이 필요해진 배경과 권장 구조

### 1.1 배경과 중요성

자율주행 소프트웨어는 흔히 인지, 예측, planning(주행 계획)을 별도의 모듈로 나눈다. 이 구조에서는 앞 모듈이 넘기지 않은 정보를 뒤 모듈이 사용할 수 없고, 앞 모듈의 오차가 뒤로 쌓인다.

E2E(end-to-end) 모델은 이 문제를 줄이기 위해 센서 입력부터 주행 출력까지를 함께 학습한다. 주행 출력은 앞으로 지나갈 위치를 시간 순서로 나열한 trajectory(주행 궤적)이거나 차량의 제어값이다.

E2E 모델도 학습 데이터에 드문 상황에서는 약하다. 예를 들어 경찰관이 신호등과 다른 수신호를 하는 교차로는 주행 기록에 적게 나오지만, 웹의 영상과 글에는 관련 자료가 있다. 이런 자료로 미리 학습한 모델이 로봇의 움직임까지 출력하게 한 연구가 있었고, 이를 자율주행에 적용한 것이 자율주행 VLA 모델이다.

VLA 모델의 구조를 모르면 다음과 같은 문제의 원인을 찾기 어렵다.

- 카메라를 추가하거나 해상도를 올렸더니 계산 시간이 크게 늘었다.
- 평가 점수는 높은데 앞의 장애물에 반응하지 않는다.

### 1.2 VLA 모델의 정의

영상과 글을 입력받아 글을 출력하는 모델을 VLM(vision-language model)이라고 한다. VLA(vision-language-action) 모델은 여기에 로봇이나 차량의 움직임인 action의 출력을 더한 모델이며, 보통 사전 학습한 VLM을 바탕으로 만든다. 2023년의 로봇 연구 RT-2가 이 이름을 사용했다.

자율주행 VLA는 센서 입력에서 주행 출력까지를 한 모델로 연결하므로 E2E 모델의 한 종류다. Action은 보통 몇 초 길이의 trajectory이고, 제어기가 이를 따라가도록 조향과 가감속을 정한다. 모델은 세 부분으로 나눌 수 있다.

- **Vision encoder**: 카메라 영상을 language model이 처리할 수 있는 형태로 바꾼다.
- **Language model**: 영상, 차량 상태, 주행 명령을 함께 참조하여 상황을 파악한다. 차량 상태(ego status)는 속도, 가속도, 과거 위치 같은 자기 차량의 값이다.
- **Action 출력부**: Language model의 결과에서 trajectory를 만든다. 별도의 모듈을 두지 않고 language model이 직접 출력하는 모델도 있다.

### 1.3 Action 출력부의 후보

세 부분 가운데 action 출력부는 선택에 따라 지연이 크게 달라진다. Token은 모델이 한 단위로 처리하는 입력이나 출력의 조각이며, 글에서는 단어나 단어의 일부다.

- **Language model이 token으로 출력(순차 생성, 5.2절)**: 문장을 쓰듯 trajectory를 token으로 하나씩 출력한다. VLM의 구조를 거의 그대로 쓸 수 있지만, 출력 token이 많을수록 느리다. 출력 token이 적을 때 적합하다.
- **Regression(회귀) 출력부**: 작은 신경망을 붙여 trajectory의 모든 좌표를 한 번에 계산한다. 경로 하나만 출력해도 되고 구현을 간단히 할 때 적합하다. 출력 하나를 정답과의 거리 오차로 학습하면, 왼쪽과 오른쪽으로 모두 피할 수 있는 상황에서 두 경로의 중간값을 낼 수 있다.
- **Action expert**: Language model의 중간 결과를 입력받아 trajectory만 출력하는 별도의 작은 모델이다. 무작위 값을 몇 번에 걸쳐 trajectory로 바꾸는 flow matching(5.3절)과 함께 쓰면, 적은 반복으로 서로 다른 trajectory를 만들 수 있다. 지연을 줄이면서 여러 경로를 표현해야 할 때 적합하지만, VLM과 함께 학습하는 방법을 정해야 한다.

### 1.4 대표적인 VLA 모델

괄호 안은 개발 기관과 논문을 처음 공개한 연도다.

- **로봇 모델**
  - **RT-2**(Google DeepMind, 2023): 로봇의 움직임을 token으로 출력한다.
  - **OpenVLA**(Stanford 대학교 등, 2024): 움직임을 token으로 출력하며, 학습한 모델이 공개되어 있다.
  - **π0**(Physical Intelligence, 2024): VLM에 flow matching을 사용하는 action expert를 붙였다.
- **자율주행 모델**
  - **EMMA**(Waymo, 2024): Trajectory의 좌표를 글로 출력한다.
  - **SimLingo**(Wayve 등, 2025): Trajectory의 좌표를 regression으로 한 번에 출력한다.
  - **ORION**(화중과기대, Xiaomi EV, 2025): Language model의 결과를 조건으로 받는 별도의 생성 모델이 trajectory를 출력한다.
  - **OpenDriveVLA**(뮌헨 공과대학교 등, 2025): 3D 인지 결과를 token으로 입력받아 trajectory를 순차 생성한다.
  - **AutoVLA**(UCLA, 2025): 짧은 움직임을 나타내는 token으로 trajectory를 순차 생성한다.
  - **Alpamayo**(NVIDIA, 2025): 판단의 이유를 글로 쓴 뒤 action expert가 flow matching으로 trajectory를 출력한다. 첫 모델 Alpamayo-R1은 이후 Alpamayo 1로 이름이 바뀌었다.

### 1.5 권장 구조

**사전 학습한 VLM을 backbone(기반 모델)으로 사용하고, 별도의 action expert가 flow matching으로 가속도와 curvature(곡률)를 출력하는 구조를 권장한다.** 이유는 다음과 같다.

- **사전 학습한 VLM**: 드문 상황의 지식과 언어 지시를 활용하기 위해서다. 파라미터(학습으로 정해지는 값)가 5B(50억 개)인 RT-2 모델에서 처음 보는 물체, 배경, 환경의 평균 성공률은 처음부터 학습했을 때 9 %, 사전 학습한 VLM을 더 학습했을 때 42 %였다. 로봇의 결과이므로 주행에서도 같은지는 확인해야 한다.
- **지연과 품질**: Alpamayo-R1 논문이 차량용이 아닌 GPU에서 측정한 trajectory 생성 시간은 순차 생성(127 token)이 222 ms, flow matching이 8.75 ms였다. 순차 생성을 6개 token으로 압축하면 속도 차이는 1.16배로 줄지만, 주행 품질은 flow matching이 나았다(5.4절).
- **여러 경로의 표현**: 시작하는 무작위 값에 따라 왼쪽으로 피하는 경로와 오른쪽으로 피하는 경로를 따로 낼 수 있다.
- **이어지는 trajectory**: 가속도와 curvature를 적분하면 현재 위치와 속도에서 이어지는 trajectory를 얻는다(5.1절).

Language model은 계산량과 메모리를 늘린다. 언어 지시나 설명이 필요 없고 차량 컴퓨터의 연산 성능이 부족하면, 사전 학습한 language model이 없는 E2E 모델부터 검토한다. SimLingo는 CARLA 시뮬레이터에서 주행하는 모델이다. 저자들이 함께 만든 SimLingo-BASE는 vision encoder만 사전 학습한 것을 쓰고, 0.5B language model 대신 50M(5천만 개) 파라미터의 모델을 처음부터 학습한다. CARLA의 평가인 Bench2Drive에서 점수는 85.94로 SimLingo의 85.07±0.95와 비슷했다. 다만 두 모델은 vision encoder와 학습 방법도 다르며, 드문 상황만 비교한 결과는 아니다.

## 2. 입력에서 trajectory까지의 처리 과정

### 2.1 전체 흐름

VLA 모델은 종류가 다른 입력을 모두 token으로 바꾸고, 하나의 열로 이어서 language model에 넣는다. 영상은 vision encoder가, 글과 숫자는 tokenizer라는 모듈이나 작은 신경망이 token으로 바꾼다. 다음 그림은 action expert를 사용하는 모델의 흐름이다.

```mermaid
flowchart TD
    A[카메라 영상] --> B[Vision encoder]
    B --> C[Token 열]
    D[차량 상태,<br/>주행 명령] --> C
    C --> E[Language model]
    E -. 선택 .-> F[Reasoning 문장]
    F -.-> E
    E -- 중간 결과 --> G[Action expert]
    G --> H[Trajectory]
    H --> I[제어기]
```

_그림 1. VLA 모델의 처리 흐름. 점선은 생략할 수 있는 단계다._

Reasoning 문장은 모델이 판단의 이유를 적은 글이다. 예를 들어 앞차가 멈추어 속도를 줄인다고 적는다. 문장을 쓰면 그 내용이 language model의 중간 결과에 더해진다. Action expert는 이 중간 결과만 참조하여 trajectory를 만든다.

모델 안에서 token 하나는 정해진 길이의 벡터인 embedding으로 표현된다. 영상, 글, 숫자를 길이가 같은 벡터로 바꾸므로 하나의 열로 처리할 수 있다.

Language model은 attention이라는 연산으로 다른 token의 정보를 모은다. Attention은 각 token이 다른 token을 얼마나 참조할지 비율을 정하고, 그 비율로 정보를 모아 자신의 벡터를 갱신한다. Language model에서는 자신과 앞의 token만 참조한다. Transformer는 attention과, token마다 따로 적용하는 작은 신경망을 번갈아 쌓은 구조다. 많은 vision encoder도 이 구조를 사용한다.

입력 token은 한 번에 처리하지만, 출력 token은 앞의 token을 만들어야 다음 token을 만들 수 있다. 따라서 수가 같으면 출력 token이 지연을 더 크게 늘린다.

### 2.2 공개 모델의 token 열

Alpamayo 1.5를 예로 들어 token 열의 구성과 크기를 설명한다. Alpamayo 1.5는 Alpamayo-R1의 구조를 확장하고 주행 명령 입력을 추가한 모델이다. 설정 파일이 공개되어 있어 입력 token의 수를 계산할 수 있다.

Alpamayo 1.5의 VLM은 파라미터가 8.2B, action expert는 2.3B다. 입력은 모델의 역할을 적은 글, 영상, 과거 움직임, 주행 명령, 출력할 내용을 알리는 지시문의 순서로 들어간다.

| 입력 | 구성 | Token 수 |
| :---: | :---: | :---: |
| 영상 | 카메라 4대, 4프레임씩, 576×320픽셀 | 2,880 |
| 과거 움직임 | 10 Hz 시점 16개의 x, y, z 위치 변화량 | 48 |
| 주행 명령 | 문장(선택) | 문장 길이에 따라 다름 |

_표 1. Alpamayo 1.5 기본 구성의 입력 token. 영상의 token 수는 공개된 설정으로 계산한 값이다(3.1절). 카메라 이름, 프레임 번호, 지시문처럼 짧은 글의 token은 제외했다._

영상과 과거 움직임을 더한 2,928개 가운데 영상이 약 98 %다. 입력 token을 줄이려면 영상부터 검토한다.

Reasoning 문장을 쓴 뒤 action expert가 0.1초 간격의 시각 64개에 대한 가속도와 curvature를 출력하고, 이를 적분하여 6.4초 길이의 trajectory를 얻는다.

## 3. Vision encoder와 영상 token 수

### 3.1 영상이 token이 되는 과정

많이 쓰이는 vision encoder인 ViT(vision transformer)는 영상을 patch라는 작은 정사각형 조각으로 나누고, 조각마다 벡터를 만든다. 이웃한 patch를 합쳐 token의 수를 줄이는 모델도 많다. Alpamayo 1.5가 바탕으로 한 Qwen3-VL 계열은 한 변이 16픽셀인 patch를 가로 2개, 세로 2개씩 합친다. 따라서 token 하나가 영상의 32×32픽셀을 나타낸다.

카메라 구성에 따른 입력의 크기는 token 수로 비교한다. 프레임을 한 장씩 넣을 때, 영상 한 장의 token 수 $$N_{\text{img}}$$와 전체 영상의 token 수 $$N$$은 다음과 같다.

$$
\begin{aligned}
N_{\text{img}}&=\frac{W}{p\,m}\cdot\frac{H}{p\,m}\\
N&=N_{\text{cam}}\,N_{\text{frame}}\,N_{\text{img}}
\end{aligned}
$$

$$W$$와 $$H$$는 모델에 들어가는 영상의 가로와 세로 픽셀 수, $$p$$는 patch 한 변의 픽셀 수, $$m$$은 한 변에서 합치는 patch의 수다. $$N_{\text{cam}}$$은 카메라 수, $$N_{\text{frame}}$$은 카메라마다 넣는 프레임 수다. Qwen3-VL 계열은 영상의 가로와 세로를 $$p\,m=32$$의 배수로 반올림하고, 설정한 최대 픽셀 수를 넘으면 영상을 줄인다.

$$p=16$$, $$m=2$$로 계산하면 다음과 같다.

- **576×320픽셀, 카메라 4대, 4프레임**: 한 장이 18×10 = 180개이므로 전체는 2,880개다.
- **1920×1080픽셀을 줄이지 않고 카메라 4대, 4프레임을 넣은 경우**: 세로가 1,088픽셀로 반올림되어 한 장이 60×34 = 2,040개, 전체는 32,640개다. 첫 번째 구성의 약 11배다.

### 3.2 해상도와 먼 대상

Token을 줄이기 위해 영상을 축소하면 먼 대상이 작아진다. 50 m 앞에 있는 키 1.7 m의 보행자가 몇 픽셀로 보이는지 계산한다. 대상의 픽셀 수는 픽셀 단위의 초점거리에 대상의 높이를 곱하고 거리로 나눈 값이다.

초점거리는 가로 픽셀 수를 rad 단위의 FoV(시야각)로 나눈 값으로 가정했다. 넓은 렌즈에서는 상의 위치가 각도에 비례한다는 이 가정(equidistant 투영)이 왜곡이 없는 렌즈의 식보다 실제에 가깝다 ([차량용 카메라의 종류와 선정 방법]({% post_url 2027-01-02-sensor-02-camera-types %})).

![같은 token 수에서 FoV에 따라 달라지는 보행자의 크기](/assets/img/e2e-20-vla-architecture/token-grid.svg){: width="560" }
_그림 2. 576×320픽셀 영상에서 50 m 앞의 보행자가 차지하는 크기. 카메라 높이를 1.5 m로 가정한 모의 조건의 계산값이며 실측이 아니다._

| 모델에 넣는 영상 | 크기 | Token 수(한 장) | 초점거리 | 50 m 보행자의 높이 |
| :---: | :---: | :---: | :---: | :---: |
| 120° 전체 | 576×320 | 180 | 275픽셀 | 9.4픽셀 |
| 120° 전체 | 2304×1280 | 2,880 | 1,100픽셀 | 37.4픽셀 |
| 120°의 정면만 자름 | 576×320 | 180 | 917픽셀 | 31.2픽셀 |
| 30° 전체 | 576×320 | 180 | 1,100픽셀 | 37.4픽셀 |

_표 2. 모델에 넣는 영상에 따른 보행자의 크기. 세 번째 행은 가로 1,920픽셀 원본에서 잘라 낸 영상이다. 모의 조건의 계산값이며 실측이 아니다._

120° 영상을 그대로 축소하면 50 m 앞의 보행자는 token 한 칸 높이의 약 30 %다. 더 크게 보는 방법은 세 가지다.

- **전체 해상도 올리기**: 가로와 세로를 네 배로 올리면 모든 방향의 대상이 커지지만 token이 16배가 된다. 가로 2,304픽셀 이상의 카메라도 필요하다.
- **정면만 잘라 추가**: 원본에서 정면의 576×320픽셀을 줄이지 않고 넣으면 한 장에 180개, 4프레임이면 720개만 늘어난다. 카메라를 추가하지 않아도 되지만 원본 해상도보다 크게 볼 수는 없다.
- **FoV가 좁은 카메라 추가**: 늘어나는 token 수는 같고, 원본 해상도의 한계를 넘어 크게 볼 수 있다. 카메라의 장착과 캘리브레이션이 필요하다.

**정면의 먼 대상을 봐야 하면 정면만 잘라 추가하거나 FoV가 좁은 카메라를 추가하는 구성을 권장한다.** 모든 영상의 해상도를 올리는 것보다 적은 token으로 대상을 크게 볼 수 있기 때문이다. 원본에서 대상이 충분히 크게 보이면 자르는 방법을, 그렇지 않으면 카메라를 선택한다.

필요한 픽셀 수는 바탕으로 사용할 VLM에 크기가 다른 대상의 영상을 넣어 미리 가늠하고, 학습한 뒤 다시 확인한다.

### 3.3 Token을 줄이는 방법

카메라와 프레임이 많으면 여러 영상을 함께 압축하여 token을 줄일 수 있다. 다음 표의 triplane은 여러 카메라의 특징을 위, 앞, 옆에서 본 세 평면에 모으고, 평면을 patch로 나누어 token을 만든다. 평면의 크기가 정해져 있으므로 카메라가 늘어도 token 수는 그대로다. Flex는 query라는 학습한 벡터로 여러 영상의 정보를 모으며, query의 수가 곧 출력 token의 수가 된다.

| 방법 | Token 수를 정하는 값 | 적합한 경우 |
| :---: | :---: | :---: |
| 영상별 처리 | 해상도, 카메라 수, 프레임 수 | 적은 카메라, 짧은 과거 영상 |
| Triplane | 평면과 patch의 크기, 프레임 수 | 많은 카메라, 짧은 과거 영상 |
| Query로 요약(Flex) | Query의 수 | 많은 카메라, 긴 과거 영상 |

_표 3. 영상 token을 만드는 방법의 비교. 적합한 경우는 Alpamayo-R1 논문의 설명을 따랐다._

Alpamayo-R1 논문은 카메라 4대를 사용한 open-loop 평가로 세 방식을 비교했다. Open-loop 평가는 기록된 데이터의 정답과 모델의 출력을 비교하고, closed-loop 평가는 모델의 출력이 다음 입력을 바꾸도록 시뮬레이션한다. 지표인 minADE는 모델이 만든 여러 trajectory 가운데 정답에 가장 가까운 것의 평균 거리 오차이며, 작을수록 좋다. 압축하기 전은 영상당 160개다. 저자들은 압축한 결과도 이와 비슷한 수준으로 정리했다. 다음은 영상당으로 환산한 token 수와 minADE의 변화다.

- **Triplane**: 104개에서 3 % 감소, 45개에서 4 % 증가
- **Flex**: 50개에서 8개까지 모두 2~3 % 감소

압축의 영향은 모델과 평가에 따라 다르다. DriveZip 연구는 두 자율주행 VLA 모델의 영상 token을 각각 10 %로 줄였다.

- **Qwen-Drive**: NAVSIM의 점수가 92.01에서 87.55로 낮아지고, 지연은 약 25 % 줄었다. NAVSIM은 기록된 영상으로 한 번 출력한 trajectory를 4초 길이의 시뮬레이션으로 채점하는 평가다.
- **OmniDrive-L**: nuScenes 데이터의 open-loop 평가에서 평균 충돌률이 약 40 % 줄었다.

**영상별 처리로 시작하고, 측정한 지연에서 영상 처리와 입력 token 처리의 비중(5.4절)이 클 때 압축을 검토하는 것을 권장한다.** 압축 모듈을 더 학습해야 하고 점수가 낮아질 수 있기 때문이다. 압축한 뒤에는 먼 보행자처럼 작은 대상이 나오는 장면을 따로 평가한다.

### 3.4 사전 학습한 vision encoder의 사용

Vision encoder는 처음부터 학습하지 않고 사전 학습한 것을 사용한다. 학습량이 같은 SimLingo-BASE의 실험에서, 영상과 글의 짝으로 사전 학습한 encoder를 쓴 모델은 6.87점, 처음부터 학습한 모델은 0.45점이었다. 100점 만점인 CARLA Leaderboard 2.0의 점수이며, Bench2Drive 점수와는 비교할 수 없다.

사전 학습한 encoder를 고정할지, 주행 데이터로 더 학습할지는 연구마다 결과가 다르다. 고정은 학습하는 동안 가중치를 바꾸지 않는 것이다.

- **OpenVLA**: 로봇 데이터로 이미 학습한 로봇 조작 모델이다. 시연이 50개와 150개인 두 과제로 더 학습했을 때 평균 성공률은 전체를 학습한 모델이 69.7 %, encoder를 고정한 모델이 47.0 %, LoRA를 쓴 모델이 68.2 %였다. LoRA는 원래 가중치를 고정하고, 추가한 작은 행렬만 학습하는 방법이다.
- **FROST-Drive**: Language model 없이 vision encoder만 가져온 E2E 주행 모델이다. Waymo 데이터의 open-loop 평가에서, 14B VLM의 encoder를 고정한 모델과 더 학습한 모델의 점수는 8.17과 8.13으로 비슷했다. 기록된 trajectory에서 벗어난 정도로 계산한 10점 만점의 점수다.

**데이터가 적으면 vision encoder와 language model 전체에 LoRA를 적용하는 설정부터 시작하는 것을 권장한다.** OpenVLA에서 파라미터의 1.4 %만 학습하고도 전체를 학습한 것과 비슷한 성공률을 얻었기 때문이다. 다만 VLM에서 시작한 SimLingo는 encoder 전체를 학습하고 language model에만 LoRA를 썼다. 주행 데이터로는 encoder 전체를 학습한 설정과 고정한 설정도 함께 비교한다.

## 4. Language model과 차량 상태, 주행 명령 입력

### 4.1 Language model의 크기와 reasoning 문장

Language model을 키우면 정확도가 높아질 수 있다. Alpamayo-R1 논문에서 language model이 0.5B인 모델을 7B 모델로 바꾸자 6.4초 trajectory의 minADE가 11 % 줄었다. 두 모델은 vision encoder도 다르므로 크기만의 효과는 아니다. 차량용으로 공개된 Alpamayo 2 Edge의 VLM은 약 2.5B다.

**허용 지연을 먼저 정하고, 그 안에서 실행되는 모델 가운데 정확도가 높은 것을 선택하는 방법을 권장한다.** 5.4절의 측정에서 reasoning 문장이 전체 지연의 약 71 %를 차지했으므로, 이 문장을 만들지부터 정한다.

Reasoning 문장의 효과는 연구마다 다르다. Alpamayo-R1의 0.5B 모델은 어려운 장면의 open-loop 평가에서, reasoning 문장까지 학습하자 minADE가 0.994 m에서 0.868 m로 줄었다. SimLingo의 저자들은 closed-loop 평가에서 통계적으로 뚜렷한 개선을 확인하지 못했다. 따라서 reasoning 문장 없이 시작하고, 어려운 장면의 closed-loop 평가에서 개선될 때 추가한다.

### 4.2 차량 상태

출력할 trajectory는 현재 속도에서 이어져야 하지만, 짧은 영상만으로는 속도를 정확히 알기 어렵다. 그래서 차량 상태를 다음 방법으로 넣는다.

- **글로 적음**: EMMA는 과거 위치의 좌표를, SimLingo는 속도를 글로 넣는다. VLM을 바꾸지 않아도 되지만 숫자 하나에 여러 token이 필요할 수 있다.
- **전용 token**: 값을 미리 정한 단계로 나누고, 단계마다 token을 정해 둔다. Alpamayo 1.5는 과거 움직임을 이 방법으로 나타낸다. 값 하나가 token 하나로 일정하지만, 단계보다 작은 차이는 사라지고 새 token의 뜻을 학습해야 한다.
- **작은 신경망으로 변환**: 숫자를 단계로 나누지 않고 embedding으로 바로 바꾼다. 여러 값을 token 하나로 합칠 수도 있지만, 변환할 신경망을 추가로 학습해야 한다.

**속도처럼 값이 한두 개이면 글로, 과거 움직임처럼 값이 많으면 전용 token이나 작은 신경망으로 넣는 것을 권장한다.** 값이 적으면 VLM을 그대로 쓰는 이점이 크기 때문이다. 값이 많으면 모듈을 추가하지 않는 전용 token부터 쓰고, 나눌 때의 오차가 문제이면 작은 신경망을 쓴다. 과거 움직임은 48개뿐이므로 token을 줄이는 효과는 작다. 비교 실험이 아니라 원리에 따른 권장이다.

### 4.3 주행 명령

갈림길에서는 같은 영상에 대해 좌회전과 직진이 모두 정답일 수 있다. 정해진 목적지로 가야 하면 영상만으로는 방향을 정할 수 없으므로 주행 명령을 넣는다. Alpamayo-R1 논문의 0.5B 모델에 경로 정보를 넣자 open-loop 평가의 minADE가 0.955 m에서 0.794 m로 줄었다.

명령은 "turn left" 같은 글이나 경로 위의 점으로 넣는다. SimLingo의 Bench2Drive 점수는 두 형식에서 비슷했다(86.08±1.76, 85.07±0.95). 따라서 내비게이션에서 안정적으로 얻을 수 있는 형식을 선택한다.

명령을 넣어도 모델이 명령을 무시하도록 학습될 수 있다. 갈림길이 아닌 곳에서는 영상만으로 정답이 정해지는 장면이 많기 때문이다. 예를 들어 앞차가 멈춘 장면에 "정지" 명령을 붙이면, 모델은 앞차만 보아도 정답을 맞힌다.

SimLingo는 경로 명령 외에 가감속, 차선 변경, 특정 물체로 주행하기 같은 언어 지시도 받는다. 이를 위해 같은 장면에 서로 다른 지시와 그에 맞는 action을 짝지은 데이터를 추가했다. 시뮬레이터 데이터의 open-loop 평가에서 평균 성공률은 81.13 %였고, CARLA의 기본 명령으로만 학습한 모델은 24.52 %였다. 뒤의 값에는 배우지 않은 종류의 지시도 포함되므로, 모두 명령을 무시한 결과는 아니다.

## 5. Action 출력부

### 5.1 출력 표현

Trajectory를 나타내는 방법은 두 가지다. 하나는 시각마다의 위치인 waypoint를 바로 출력하는 방법이다. 다른 하나는 시각마다의 가속도 $$a$$와 curvature $$\kappa$$를 출력하고, 이를 적분하여 위치를 구하는 방법이다. Curvature는 경로가 휘는 정도이며 선회 반경의 역수다.

두 번째 방법은 현재 속도와 방향에서 시작하여 다음 시각의 상태를 차례로 계산한다. Alpamayo-R1은 차량이 옆으로 미끄러지지 않고 향한 방향으로만 움직인다고 가정하는 unicycle 모델을 사용한다.

$$
\begin{aligned}
v_{i+1}&=v_i+a_i\,\Delta T\\
\theta_{i+1}&=\theta_i+\kappa_i v_i\,\Delta T+\tfrac{1}{2}\kappa_i a_i\,\Delta T^2\\
x_{i+1}&=x_i\\
&\quad+\tfrac{\Delta T}{2}\left(v_i\cos\theta_i+v_{i+1}\cos\theta_{i+1}\right)\\
y_{i+1}&=y_i\\
&\quad+\tfrac{\Delta T}{2}\left(v_i\sin\theta_i+v_{i+1}\sin\theta_{i+1}\right)
\end{aligned}
$$

$$v$$는 속도, $$\theta$$는 yaw angle, $$x$$와 $$y$$는 위치, $$\Delta T$$는 시간 간격으로 0.1초다. 첨자 $$i$$는 시각의 순서다. $$\tfrac{1}{2}\kappa_i a_i\,\Delta T^2$$ 항은 yaw rate $$\kappa v$$를 속도가 변하는 구간에서 적분하여 생긴다. Curvature와 steering angle의 관계는 kinematic bicycle 모델로 구할 수 있다 ([Kinematic Bicycle 모델의 운동방정식과 유효 범위]({% post_url 2026-12-26-vdyn-02-kinematic-bicycle %})).

**가속도와 curvature로 출력하는 방법을 권장한다.** 위치를 시각마다 따로 예측하면 이웃한 점이 들쭉날쭉할 수 있다. 가속도와 curvature를 적분하면 위치와 방향이 현재 상태에서 끊기지 않고 이어진다. Alpamayo-R1의 저자들도 waypoint를 직접 학습하면 센서 noise에 민감했다고 설명했다.

주의할 점은 다음과 같다.

- **정답 만들기**: 학습에 쓸 가속도와 curvature는 기록된 위치에서 역산해야 한다. 그대로 미분하면 noise가 커지므로, Alpamayo-R1은 값이 급하게 변하지 않도록 제한한 최소제곱법으로 구했다. 정지에 가까운 구간은 이동 거리가 거의 없어 curvature가 정해지지 않으므로 따로 처리한다.
- **차량의 한계**: 식에는 타이어의 마찰 한계와 조향 속도가 없다. 가속도, lateral acceleration(횡가속도) $$v^2\kappa$$, curvature의 변화율을 따로 검사한다.
- **오차의 누적**: 초기 속도나 curvature의 작은 오차도 적분하면 뒤쪽 위치에서 커진다.

### 5.2 Token으로 순차 생성하는 방식

Autoregressive 생성(순차 생성)은 앞에서 만든 token을 입력에 더하여 다음 token을 하나씩 만드는 방식이다. 시간은 만들 token의 수에 비례한다. Alpamayo-R1의 trajectory는 시각이 64개이고 시각마다 가속도와 curvature가 있으므로, 값 하나를 token 하나로 나타내면 128개가 필요하다.

Token 하나에 더 긴 움직임을 담으면 수를 줄일 수 있다. AutoVLA는 0.5초 동안의 움직임을 token 하나로 나타내어, 5초 길이의 trajectory를 10개로 출력한다. 대신 미리 정한 2,048개의 움직임만 표현할 수 있다. 다음 token을 확률에 따라 뽑으면 이 방식도 여러 trajectory를 만들 수 있다.

### 5.3 Action expert와 flow matching

Action expert는 VLM보다 작은 transformer이며, 영상을 다시 처리하지 않는다. 대신 VLM이 입력과 reasoning 문장을 처리하면서 저장한 중간 결과인 KV cache를 참조한다.

Flow matching은 무작위 값을 정답에 가까운 값으로 조금씩 옮기는 방향을 학습하는 방법이다. Inference(학습한 모델의 실행)에서는 무작위 값에서 시작하여, 모델이 예측한 방향으로 몇 번 나누어 이동한다. 이동할 때마다 모든 시각의 값을 한꺼번에 고치므로, 지연은 주로 시각의 수가 아니라 이동 횟수로 정해진다. 시작하는 무작위 값을 바꾸면 서로 다른 trajectory를 얻는다.

### 5.4 생성 방식에 따른 지연과 품질

생성 방식이 지연에 주는 영향을 보기 위해 전체 지연 $$T$$를 단계별로 나눈다.

$$
\begin{aligned}
T&=T_{\text{enc}}+T_{\text{prefill}}\\
&\quad+N_{\text{reason}}\,t_{\text{tok}}+N_{\text{iter}}\,t_{\text{iter}}
\end{aligned}
$$

- $$T_{\text{enc}}$$: vision encoder의 시간. 해상도나 카메라 수를 줄이면 줄어든다.
- $$T_{\text{prefill}}$$: language model이 입력 token 전체를 한 번에 처리하는 prefill 단계의 시간. 영상 token을 압축하면 줄어든다.
- $$N_{\text{reason}}\,t_{\text{tok}}$$: reasoning 문장의 token 수와 token 하나를 만드는 시간의 곱.
- $$N_{\text{iter}}\,t_{\text{iter}}$$: trajectory를 만드는 반복 횟수와 한 번의 시간의 곱. 반복 횟수는 순차 생성에서는 token 수, flow matching에서는 이동 횟수다.

다음은 Alpamayo-R1 논문의 측정값이다.

| 구성 | Vision encoder (ms) | Prefill (ms) | Reasoning 문장 (ms) | Trajectory (ms) | Trajectory 반복 횟수 | 합계 (ms) |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Flow matching, reasoning 없음 | 3.43 | 16.54 | – | 8.75 | 5 | 29 |
| Flow matching, reasoning 있음 | 3.43 | 16.54 | 70 | 8.75 | 5 | 99 |
| 순차 생성, reasoning 있음 | 3.43 | 16.54 | 70 | 222 | 127 | 312 |

_표 4. Alpamayo-R1의 단계별 지연. Reasoning 문장은 40 token이다. 순차 생성의 반복 횟수 127은 논문의 값이다(5.2절의 계산으로는 128). 출처: Alpamayo-R1 논문의 Table 14. NVIDIA RTX 6000 Pro Blackwell GPU에서 측정한 값이며, 차량용 컴퓨터의 지연이 아니다._

표의 값으로 계산하면 순차 생성의 token 하나와 flow matching의 이동 한 번에 모두 약 1.75 ms가 걸린다. 따라서 trajectory 생성 시간의 차이는 반복 횟수에서 나온다.

순차 생성의 token을 줄이면 속도 차이는 작아진다. 같은 논문에서 trajectory를 6개의 token으로 압축한 순차 생성 모델과 비교하면, flow matching의 생성 속도는 1.16배에 그쳤다. 그러나 closed-loop 점수는 순차 생성이 0.59±0.17 km, flow matching이 1.27±0.34 km로 flow matching이 나았다. 이 점수는 도로 이탈이나 자기 차량의 책임으로 생긴 근접 상황이 한 번 생길 때까지 주행한 평균 거리다. 두 모델은 출력 표현도 다르므로 생성 방식만의 효과로 볼 수는 없다.

### 5.5 VLM과 action expert의 학습

Action expert는 대개 무작위 가중치에서 학습을 시작한다. 이때 action expert의 gradient(오차를 줄이도록 가중치를 고칠 방향과 크기)가 VLM까지 전달되면, 사전 학습한 지식이 손상될 수 있다. 그렇다고 language model까지 VLM 전체를 고정하면 action에 필요한 특징을 배우지 못한다. 로봇 연구 knowledge insulation에서 이렇게 학습한 모델은 셔츠 접기 과제의 수행 점수가 0 %였다.

이 연구가 제안한 방법은 action expert의 gradient가 VLM에 전달되지 않게 막는 것이다. Action expert는 KV cache를 그대로 참조하지만, 그 오차로 VLM의 가중치를 고치지는 않는다. 대신 같은 학습 과정에서 VLM이 trajectory를 나타내는 action token을 맞히도록 학습한다. Alpamayo-R1도 이 방법을 사용하며, inference에서는 action token을 만들지 않는다.

Hancock 등은 gradient를 막는 것과 action token으로 학습하는 것의 효과를 나누어 비교했다. 다음 표는 사전 학습한 VLM과 무작위 가중치의 action expert를 첫 단계부터 함께 학습한 결과다.

| VLM의 action token 학습 | Gradient를 막음 | Gradient를 전달 |
| :---: | :---: | :---: |
| 있음 | 0.600 | 0.703 |
| 없음 | 0.425 | 0.601 |

_표 5. Closed-loop 시뮬레이터 AlpaSim의 경로 진행률. 장면 827개에서 기록된 주행 경로 가운데 모델이 도달한 비율이며, 사고나 도로 이탈 뒤와 기록된 경로에서 4 m 넘게 벗어난 뒤의 주행은 제외한다. 출처: Hancock et al., 2026, Table 3._

Gradient를 막든 전달하든 action token을 함께 학습한 쪽의 진행률이 높았다. Gradient의 효과는 학습 순서에 따라 달랐다. Action token을 쓰고 처음부터 함께 학습하면 전달한 쪽의 진행률이 높았고, 자기 차량의 책임으로 충돌한 비율은 0.087(막음)과 0.090(전달)이었다. VLM을 먼저 학습한 뒤 action expert를 붙이면 진행률은 거의 같았고, 충돌 비율은 0.076과 0.117이었다. 조건마다 한 번씩만 학습한 결과다.

**VLM이 action token을 맞히는 학습을 함께 하는 것을 권장한다.** 진행률이 높아지고, inference에서는 action token을 만들지 않아 지연이 늘지 않기 때문이다. Gradient를 막을지는 같은 데이터로 진행률과 충돌률을 비교하여 정한다.

## 6. VLA 구조의 한계와 학습한 모델의 확인

### 6.1 영상을 사용하지 않는 문제

VLA 모델은 영상을 거의 사용하지 않고 trajectory를 출력할 수 있다. 주행 데이터에는 직진하거나 속도를 유지하는 장면이 많아, 차량 상태와 주행 명령만으로도 정답에 가까운 답을 낼 수 있기 때문이다. Li 등의 분석에서 nuScenes 데이터셋은 73.9 %가 직진 장면이었다. 학습하기 쉬운 입력에 의존하는 이런 현상을 shortcut learning이라고 한다. 다음 두 시험은 영상을 바꾸어도 결과가 거의 달라지지 않은 예다.

- **입력을 바꾸거나 뺀 시험**: Song 등은 nuPlan 데이터로 학습한 모델을, 주변 차량이 반응하지 않는 closed-loop 시뮬레이션으로 평가했다. Reasoning 문장을 쓰는 모델의 점수는 92.38이었고, 평가할 때 영상을 모순되는 장면으로 바꾸어도 92.27이었다. 반면 차량 상태와 명령을 빼고 학습하면 79.19로 낮아졌다.
- **영상에 차량을 합성한 시험**: Park과 Shim은 nuScenes 영상의 바로 앞에 차량을 합성하고 다른 입력은 그대로 두었다. 3초 뒤 도달 위치의 평균 변화는 Alpamayo-R1이 −0.12 m, OpenDriveVLA가 −0.06 m였다. 저자들이 제안한 모델은 −1.04 m였다. 음수는 덜 나아간 것이며, 늘어난 경우와 줄어든 경우를 함께 평균한 값이다.

1.5절의 권장 구조도 이 문제를 막지 못한다. Action expert가 참조하는 KV cache에 차량 상태와 주행 명령의 정보가 들어 있기 때문이다.

Park과 Shim의 모델은 action 출력부에 현재 영상의 token과, language model이 예측한 미래 영상의 token만 넣는다. 그래도 차량 상태와 명령이 language model을 거쳐 전달되는 간접적인 경로는 남는다. 원리로 보면 학습 데이터에서 직진 장면의 비중을 줄이고, 영상을 보아야 맞힐 수 있는 장면을 늘리는 것도 도움이 된다.

영상에 반응한다는 것만으로 영상을 올바르게 사용한다고 볼 수는 없다. Park과 Shim은 제안한 모델에서 같은 크기의 차량을 먼 도로와 하늘에 각각 합성했다. 도달 위치의 평균 변화는 도로 −0.54 m, 하늘 +0.10 m였다. 절댓값의 평균은 1.81 m와 1.04 m로, 하늘에 합성했을 때도 출력이 달라졌다. 따라서 변화의 방향과 크기를 함께 보고, 반응하지 않아야 할 위치와 비교한다.

### 6.2 3D 위치와 검증의 한계

VLM은 주로 2D 영상과 글로 사전 학습하므로 대상의 3D 위치를 정확히 다루는 데 한계가 있다. 거리의 정확도가 부족하면 3D 인지를 학습한 encoder나 기존의 3D 인지 모듈을 함께 사용한다. OpenDriveVLA는 앞의 방법으로 장면, 물체, 지도의 token을 만들고, DriveVLM-Dual은 뒤의 방법을 사용한다.

Reasoning 문장이 옳아도 trajectory의 안전은 따로 검증해야 한다. EMMA의 저자들은 모델이 함께 내는 출력들이 항상 일치한다는 보장은 없다고 밝혔다. 따라서 출력 trajectory를 충돌과 도로 이탈 같은 규칙으로 검사하고, 통과하지 못할 때 사용할 대체 trajectory나 감속 동작을 정해 둔다.

### 6.3 확인 절차

구성을 바꾸면 다시 학습해야 하므로, 대상의 크기와 지연은 학습 전에 확인한다.

| 시점 | 단계 | 확인할 것 | 만족하지 못할 때 |
| :---: | :---: | --- | --- |
| 학습 전 | 1. 대상의 크기 | 모델에 넣는 해상도에서 필요한 거리의 대상이 차지하는 픽셀 수 | 정면 영상 추가나 카메라 구성 변경(3.2절) |
| | 2. 지연 | 사용할 컴퓨터에서 측정한 단계별 지연의 합과 허용 지연의 비교 | 비중이 큰 단계부터 단축(5.4절) |
| 학습 후 | 3. 영상 반응 | 영상만 바꾸었을 때 trajectory의 변화 | 출력부의 입력과 학습 데이터의 구성 변경(6.1절) |
| | 4. 명령 반응 | 명령만 바꾸었을 때 trajectory의 변화 | 같은 장면에 다른 명령을 짝지은 데이터 추가(4.3절) |
| | 5. Trajectory 검사 | 충돌, 도로 이탈, 가속도, lateral acceleration, curvature의 변화율 | 출력 범위 제한, 정답 데이터 점검(5.1절) |

_표 6. VLA 모델의 확인 절차._

3단계와 4단계에서는 먼저 시험할 입력을 준비한다.

- **다른 장면의 영상**: 속도와 명령이 비슷하고 정답 trajectory만 다른 장면끼리 영상을 바꾼다.
- **차량을 합성한 영상**: 앞이 비어 있고 주행 중인 장면을 고른다. 같은 크기의 차량을 도로와 하늘에 각각 합성하며, 그 위치가 보이는 모든 카메라와 프레임에 넣는다.
- **다른 명령**: Trajectory의 길이 안에 갈림길이 있는 장면에서 명령만 바꾼다.

다음으로 입력을 바꾸기 전후의 trajectory를 비교한다.

1. 같은 입력과 난수로 두 번 실행하여 출력이 재현되는지 확인한다. 이때 생기는 차이보다 작은 변화는 입력의 영향으로 보지 않는다.
2. 난수는 그대로 두고 입력만 바꾸어 차이를 구한다. Reasoning 문장이 달라지면 난수의 사용 순서도 달라질 수 있으므로, action expert가 시작하는 무작위 값은 따로 고정한다.
3. 여러 난수와 장면으로 반복하여 반응한 비율, 차이의 방향과 절댓값을 구한다. Trajectory 자체를 평균하면 왼쪽과 오른쪽으로 피한 경로가 상쇄되므로 평균하지 않는다.

판정 기준은 다음과 같다.

- **다른 장면의 영상으로 바꾼 경우**: Trajectory의 변화가 두 장면의 정답 차이보다 훨씬 작으면 영상을 거의 사용하지 않을 가능성이 크다.
- **차량을 합성한 경우**: 도로에 합성했을 때의 감속이나 회피가 하늘에 합성했을 때의 변화보다 뚜렷이 커야 한다.
- **명령만 바꾼 경우**: 명령한 방향으로 trajectory가 바뀌어야 한다.

카메라나 모델의 구성을 바꾸면 1단계부터 다시 확인한다. 학습 데이터만 바꾸어도 reasoning 문장의 길이가 달라질 수 있으므로 2단계의 지연부터 확인한다. 주행 성능은 이 절차와 별도로 closed-loop 시뮬레이션으로 평가한다. Language model을 사용한 이유인 드문 상황은 그런 장면만 모아 따로 평가한다.

## 정리

- VLA 모델은 영상, 차량 상태, 주행 명령을 하나의 token 열로 만들고, language model을 거쳐 trajectory를 출력한다.
- 입력 token은 영상이 가장 많다. 정면의 먼 대상은 정면만 잘라 추가하거나 FoV가 좁은 카메라를 추가하여 확보한다.
- 사전 학습한 VLM과 action expert를 함께 사용하고, flow matching으로 가속도와 curvature를 출력한다.
- VLM이 action token을 맞히는 학습을 함께 하게 한다.
- 평가 점수가 높아도 영상을 사용하지 않을 수 있으므로, 영상과 명령을 바꾸어 출력이 달라지는지 확인한다.

## 참고 자료

- B. Zitkovich et al., "RT-2: Vision-Language-Action Models Transfer Web Knowledge to Robotic Control," CoRL, 2023. <https://arxiv.org/abs/2307.15818>
- Y. Wang et al.(NVIDIA), "Alpamayo-R1: Bridging Reasoning and Action Prediction for Generalizable Autonomous Driving in the Long Tail," 2025. <https://arxiv.org/abs/2511.00088>
- NVIDIA, "Alpamayo 1.5," 모델 카드와 설정 파일, 2026. <https://huggingface.co/nvidia/Alpamayo-1.5-10B>
- NVIDIA, "Alpamayo 1.5," 소스코드, 2026. <https://github.com/NVlabs/alpamayo1.5>
- NVIDIA, "Alpamayo 2 Edge," 모델 카드, 2026. <https://huggingface.co/nvidia/Alpamayo2-Edge>
- NVIDIA, "AlpaSim," 소스코드. <https://github.com/NVlabs/alpasim>
- S. Bai et al., "Qwen3-VL Technical Report," 2025. <https://arxiv.org/abs/2511.21631>
- K. Renz, L. Chen, E. Arani, O. Sinavski, "SimLingo: Vision-Only Closed-Loop Autonomous Driving with Language-Action Alignment," CVPR, 2025. <https://arxiv.org/abs/2503.09594>
- J.-J. Hwang et al., "EMMA: End-to-End Multimodal Model for Autonomous Driving," TMLR, 2025. <https://arxiv.org/abs/2410.23262>
- Z. Zhou et al., "AutoVLA: A Vision-Language-Action Model for End-to-End Autonomous Driving with Adaptive Reasoning and Reinforcement Fine-Tuning," NeurIPS, 2025. <https://arxiv.org/abs/2506.13757>
- D. Dauner et al., "NAVSIM: Data-Driven Non-Reactive Autonomous Vehicle Simulation and Benchmarking," NeurIPS Datasets and Benchmarks, 2024. <https://arxiv.org/abs/2406.15349>
- L. Sha et al., "DriveZip: Geometry- and Semantics-Guided Visual Token Compression for Driving Vision-Language-Action Models," 2026. <https://arxiv.org/abs/2612.06007>
- K. Black et al., "π0: A Vision-Language-Action Flow Model for General Robot Control," 2024. <https://arxiv.org/abs/2410.24164>
- H. Fu et al., "ORION: A Holistic End-to-End Autonomous Driving Framework by Vision-Language Instructed Action Generation," 2025. <https://arxiv.org/abs/2503.19755>
- M. J. Kim et al., "OpenVLA: An Open-Source Vision-Language-Action Model," CoRL, 2024. <https://arxiv.org/abs/2406.09246>
- Z. Dong, Y. Zhu, Y. Wu, Y. Sun, "FROST-Drive: Scalable and Efficient End-to-End Driving with a Frozen Vision Encoder," 2026. <https://arxiv.org/abs/2601.03460>
- D. Driess et al., "Knowledge Insulating Vision-Language-Action Models: Train Fast, Run Fast, Generalize Better," NeurIPS, 2025. <https://arxiv.org/abs/2505.23705>
- A. J. Hancock et al., "Should the Action Expert Train the VLM? Action-Token Supervision and Gradient Routing in Mixture-of-Transformer VLAs," 2026. <https://arxiv.org/abs/2611.05249>
- Z. Li et al., "Is Ego Status All You Need for Open-Loop End-to-End Autonomous Driving?," CVPR, 2024. <https://arxiv.org/abs/2312.03031>
- X. Song, S. Huai, J. Jiang, J. Kong, J. Luo, "More Than Meets the Eye? Uncovering the Reasoning-Planning Disconnect in Training Vision-Language Driving Models," NeurIPS, 2026. <https://arxiv.org/abs/2510.04532>
- J. Park, H. Shim, "Grounding Driving VLA via Inverse Kinematics," 2026. <https://arxiv.org/abs/2605.21061>
- X. Tian et al., "DriveVLM: The Convergence of Autonomous Driving and Large Vision-Language Models," CoRL, 2024. <https://arxiv.org/abs/2402.12289>
- X. Zhou et al., "OpenDriveVLA: Towards End-to-end Autonomous Driving with Large Vision Language Action Model," AAAI, 2026. <https://arxiv.org/abs/2503.23463>

---
title: "카메라의 구조와 스펙 보는 법"
description: "렌즈, 이미지 센서, ISP가 영상을 만드는 과정과 셔터, FPS, 화질, 컬러 스페이스를 설명하고, 차량용 카메라의 공개 데이터시트로 스펙을 읽고 계산하는 방법을 정리한다."
date: 2027-01-01 09:00:00 +0900
categories: [센서, 카메라]
group: 구조와 선정
tags: [camera, image-sensor, lens, field-of-view, rolling-shutter, fps, dynamic-range, hdr, color-space, yuv, isp, datasheet]
series: sensor
series_order: 1
math: true
---

> **이 글의 내용**
>
> - **목적**: 카메라가 영상을 만드는 과정을 이해하고, 데이터시트의 스펙으로 카메라의 성능을 판단하는 방법을 설명한다.
> - **대상**: 차량용 카메라를 처음 다루거나 선정하는 엔지니어와 대학원생
> - **다루는 내용**
>   1. **카메라 스펙을 이해해야 하는 이유**: 스펙과 영상 문제의 관계
>   2. **카메라의 구조**: 렌즈, 이미지 센서, ISP의 역할
>   3. **렌즈**: 초점거리와 FoV, 대상의 픽셀 수, F값, 왜곡, 해상력
>   4. **이미지 센서, 셔터, FPS**: 해상도, 셔터 방식, 노출 시간
>   5. **화질**: SNR, dynamic range, HDR, LED flicker, 자동 노출과 초점
>   6. **컬러 스페이스와 출력 형식**: RAW, RGB, YUV의 차이, 데이터양, 확인할 항목
>   7. **스펙 보는 법**: 데이터시트를 읽는 순서와 실제 예
> - **기준 자료**: SENSING JV8S-AR0820C, onsemi AR0820AT와 AR0233AT 데이터시트, EMVA 1288 측정 보고서
{: .prompt-summary }

## 1. 카메라 스펙을 이해해야 하는 이유

### 1.1 배경과 중요성

카메라는 차선, 신호등, 표지판처럼 색과 모양으로 구분하는 대상을 인식하는 센서다. 인식 알고리즘은 카메라가 기록한 정보만 사용할 수 있다. 멀리 있는 보행자가 몇 픽셀로만 기록되거나 터널 출구가 하얗게 포화되면, 뒤에서 알고리즘을 바꾸어도 사라진 정보를 되살릴 수 없다.

해상도, 렌즈, 셔터 방식은 카메라를 선정할 때 정해지며, 촬영한 뒤에는 바꿀 수 없다. 그래서 구매하기 전에 데이터시트를 읽고, 필요한 성능을 만족하는지 계산해야 한다.

카메라의 특성을 알면 영상 문제의 원인도 구분할 수 있다. 회전할 때 기둥이 기울어 보이는 현상은 셔터 때문에 생길 수 있다. 이를 캘리브레이션 오류로 판단하면 정상인 파라미터를 고치게 된다.

### 1.2 영상의 증상과 관련 스펙

다음 표는 영상에서 자주 보는 증상의 대표적인 원인과 확인할 스펙을 연결한 것이다. 표에 나오는 용어는 오른쪽에 적은 절에서 설명한다.

| 증상 | 대표적인 원인 | 확인할 스펙 | 설명 |
| :---: | :---: | :---: | :---: |
| 먼 물체가 흐릿함 | 적은 픽셀 수, 초점, 렌즈 해상력 | 해상도, 초점거리, MTF | 3장, 4.1절 |
| 회전할 때 기둥이 기울어짐 | 행마다 다른 노출 시각 | 셔터 방식, readout 시간 | 4.2절 |
| 움직이는 물체가 번짐 | 긴 노출 | 노출 시간 | 4.3절 |
| 밝은 곳이나 어두운 곳이 사라짐 | 좁은 밝기 범위, 맞지 않는 노출 | Dynamic range, 자동 노출 | 5.2절, 5.4절 |
| LED 신호등이 깜박임 | LED의 점멸과 짧은 노출 | LED flicker 완화(LFM) | 5.3절 |
| 색이 다르게 보임 | 필터, 화이트밸런스, 컬러 스페이스 해석 오류 | 필터, 출력 형식, 변환 계수 | 2장, 6장 |

_표 1. 영상의 증상과 관련 스펙._

## 2. 카메라의 구조

### 2.1 빛이 영상이 되는 과정

카메라는 렌즈로 빛을 모으고, 이미지 센서에서 빛을 전기 신호로 바꾼다. 이미지 센서가 출력한 값을 RAW라고 하며, 일반적인 컬러 센서의 RAW에는 픽셀마다 한 가지 색의 밝기만 들어 있다. ISP는 RAW를 사람이나 알고리즘이 사용할 영상으로 처리한다.

처리한 영상은 serializer를 거쳐 컴퓨터로 전송된다. Serializer는 영상 신호를 고속의 직렬 신호로 바꾸어 긴 케이블로 보내는 회로다. GMSL과 FPD-Link는 이때 사용하는 차량용 전송 방식이다. 다음 그림은 빛과 신호가 지나는 순서를 나타낸다.

![렌즈에서 ISP까지 빛이 영상으로 바뀌는 과정](/assets/img/sensor-01-camera-specs/pipeline.svg){: width="860" }
_그림 1. 카메라의 구조와 신호의 흐름. 개념도이며 실제 크기의 비율이 아니다._

| 구성 요소 | 역할 | 관련 스펙 |
| :---: | :---: | :---: |
| 렌즈 | 빛을 센서 면에 모음 | 초점거리, FoV, F값, 왜곡, MTF |
| IR 차단 필터 | 적외선을 막아 색을 보존 | 필터의 유무, 투과 파장 |
| 컬러 필터 | 픽셀마다 정해진 파장의 빛을 통과 | RGGB, RCCB, RGB-IR |
| 이미지 센서 | 빛을 전자로 바꾸고 디지털 값으로 변환 | 해상도, 픽셀 크기, 셔터, FPS, dynamic range |
| ISP | RAW를 컬러 영상으로 처리 | 출력 형식, HDR, 자동 노출 |
| Serializer | 영상을 긴 케이블로 전송 | GMSL, FPD-Link, 전송 속도 |

_표 2. 카메라의 구성 요소와 관련 스펙._

적외선 조명을 사용하는 실내 카메라는 IR 차단 필터 대신 조명의 파장을 통과시키는 필터를 사용한다. 같은 이미지 센서를 사용해도 필터가 다르면 용도가 달라지므로, 센서 이름만으로 카메라를 비교하지 않는다.

### 2.2 ISP의 역할

ISP(image signal processor)는 RAW를 영상으로 바꾸는 회로다. 같은 이미지 센서를 사용한 카메라라도 ISP의 설정이 다르면 밝기, 색, 선명도가 다르다. 다음 표의 디모자이킹은 이웃 픽셀의 값을 이용하여 각 픽셀에 없는 색을 추정하는 과정이다.

| 처리 | 하는 일 | 주의할 점 |
| :---: | :---: | :---: |
| Black level 보정 | 빛이 없을 때의 값을 0으로 맞춤 | 어두운 곳의 색에 영향 |
| 디모자이킹 | 이웃 픽셀로 빠진 색을 채움 | 가는 무늬에 가짜 색 발생 |
| 화이트밸런스 | 조명 색의 영향을 보정 | 영상마다 색이 달라질 수 있음 |
| 색 보정 | 센서의 색을 표준 색에 맞춤 | Noise 증가 |
| Noise 제거 | 불규칙한 밝기 변화를 줄임 | 작은 무늬도 함께 사라짐 |
| 톤 매핑 | 넓은 밝기 범위를 압축 | 밝기 값의 비율이 달라짐 |
| 샤프닝 | 윤곽을 강조 | 윤곽 옆에 밝은 띠가 생김 |

_표 3. ISP의 주요 처리. 순서와 포함된 기능은 제품마다 다르다._

ISP는 카메라 안에 있을 수도 있고, 영상을 받는 컴퓨터에 있을 수도 있다. ISP가 내장된 카메라는 바로 쓸 수 있는 영상을 출력하지만, RAW를 함께 출력하지 않는 제품이 많다. ISP의 설정을 바꾸면서 인식 성능을 높이려면 RAW 출력을 지원하는지 데이터시트에서 확인한다.

## 3. 렌즈

이 장부터는 공개된 차량용 카메라 모듈 SENSING JV8S-AR0820C를 계산의 예로 사용한다. 해상도는 3840×2160, 픽셀 크기는 2.1 µm이고, 같은 이미지 센서에 세 가지 렌즈를 선택할 수 있다.

### 3.1 센서 면의 크기와 렌즈

렌즈가 담는 범위는 렌즈와 이미지 센서의 크기가 함께 정한다. 센서 면의 폭은 가로 픽셀 수와 픽셀 크기의 곱이다.

$$
w = W\,p
$$

$$w$$는 센서 면의 폭, $$W$$는 가로 픽셀 수, $$p$$는 픽셀 하나의 폭이다. 예로 든 카메라의 센서 면은 폭 8.06 mm, 높이 4.54 mm이고 대각선은 9.25 mm다.

이 센서는 데이터시트에 1/2인치로 표기되어 있지만, 대각선은 12.7 mm가 아니다. 1/2인치 같은 표기(optical format)는 과거에 사용하던 촬상관의 바깥지름에서 온 것이며, 실제 센서 면의 크기가 아니다. 렌즈를 선택할 때는 표기 대신 계산한 대각선 길이를 사용하고, 렌즈가 만드는 상(image circle)의 지름이 이보다 큰지 확인한다.

### 3.2 초점거리와 FoV

초점거리는 렌즈가 물체의 상을 얼마나 크게 만드는지를 정하는 값이다. FoV(field of view, 시야각)는 카메라가 한 번에 볼 수 있는 각도다. 왜곡이 없는 렌즈의 수평 FoV는 센서 면의 폭 $$w$$와 초점거리 $$f_{mm}$$로 구한다.

$$
\mathrm{HFoV} = 2\arctan\frac{w}{2 f_{mm}}
$$

초점거리가 길면 FoV가 좁아지고 먼 물체가 크게 보인다. 초점거리가 짧으면 넓게 보이지만, 같은 물체가 차지하는 픽셀 수는 줄어든다.

대상이 몇 픽셀로 보이는지 계산하려면 초점거리를 픽셀 단위로 바꾼다. 초점거리를 픽셀 크기로 나눈 값이 픽셀 단위의 초점거리 $$f$$다. 높이가 $$h$$인 대상이 거리 $$R$$에 있을 때의 세로 픽셀 수 $$n$$은 다음과 같다.

$$
f = \frac{f_{mm}}{p}, \qquad n = \frac{f\,h}{R}
$$

초점거리가 7.87 mm이면 $$f$$는 3,748픽셀이고, 40 m 떨어진 1.7 m 높이의 보행자는 세로로 약 159픽셀을 차지한다. 이 식은 영상 중앙 부근에서 사용한다. 다음 그림과 표는 세 렌즈를 비교한 것이다.

![같은 이미지 센서에 세 가지 렌즈를 장착했을 때의 FoV](/assets/img/sensor-01-camera-specs/fov.svg){: width="760" }
_그림 2. 렌즈에 따른 수평 FoV와 1.7 m 높이의 보행자가 40 m 거리에서 차지하는 픽셀 수. 픽셀 수는 영상 중앙의 계산값이다._

| 표기 HFoV | 초점거리 | F값 | 최대 왜곡 | 식으로 구한 HFoV | 픽셀 단위 초점거리 |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 30° | 15.3 mm | 1.6 | −2.7 % | 29.5° | 7,286픽셀 |
| 60° | 7.87 mm | 1.8 | −14 % | 54.3° | 3,748픽셀 |
| 120° | 4.01 mm | 1.6 | −57.9 % | 90.3° | 1,910픽셀 |

_표 4. JV8S-AR0820C의 렌즈별 사양과 계산값. 왼쪽 네 열은 데이터시트의 값이고, 오른쪽 두 열은 계산값이다. 음의 왜곡은 상이 안쪽으로 눌린 것을 뜻한다._

30° 렌즈에서는 식의 결과가 표기와 비슷하지만, 120° 렌즈에서는 약 30° 차이가 난다. 광각 렌즈는 가장자리를 안쪽으로 압축하여 더 넓은 범위를 담기 때문이다. 60° 렌즈도 표기 FoV에서 초점거리를 역산하면 3,326픽셀이 되어 실제보다 약 11 % 작다. 따라서 **초점거리는 표기 FoV에서 역산하지 않고, 제조사의 값을 사용하거나 캘리브레이션으로 구한다.**

### 3.3 F값과 초점 범위

F값은 초점거리를 렌즈 구경으로 나눈 값이다. 센서 면의 밝기는 F값의 제곱에 반비례한다. 렌즈의 투과율과 노출 시간이 같으면 F1.6 렌즈의 영상 중앙은 F2.0 렌즈보다 약 1.6배 밝다.

F값이 작으면 초점이 맞는 거리의 범위가 좁아진다. 차량용 카메라는 초점을 공장에서 고정하는 경우가 많으므로, 필요한 거리 전체가 초점 범위에 들어야 한다. 이때 기준이 되는 거리가 hyperfocal distance(과초점 거리) $$H$$다.

$$
H = \frac{f_{mm}^2}{N c} + f_{mm}
$$

$$N$$은 F값, $$c$$는 허용하는 번짐의 크기이며, 길이는 모두 mm로 넣는다. 초점을 $$H$$에 맞추면 $$H/2$$부터 먼 곳까지 번짐이 $$c$$ 이내로 유지된다.

번짐을 1픽셀(0.0021 mm)까지 허용하면 F1.6인 30° 렌즈의 $$H$$는 69.7 m이고, 120° 렌즈는 4.8 m다. 2픽셀까지 허용하면 약 절반으로 줄어든다. 이 값은 초점에 의한 번짐만 고려한 계산값이며, 회절과 렌즈 수차는 포함하지 않는다. 망원 렌즈일수록 가까운 물체가 흐려지기 쉽고 FoV도 좁으므로, 가까운 영역은 광각 카메라가 함께 담당하는 것이 좋다.

### 3.4 렌즈 왜곡

렌즈 왜곡은 직선이 영상에서 휘어 보이는 현상이다. 광각 렌즈에서는 가장자리가 안쪽으로 눌리는 barrel 왜곡이 크게 나타난다.

![Barrel 왜곡과 pincushion 왜곡의 격자 모양](/assets/img/sensor-01-camera-specs/distortion-grid.svg){: width="760" }
_그림 3. 왜곡의 종류. 식으로 그린 개념도다._

왜곡은 캘리브레이션으로 구한 파라미터를 이용하여 보정할 수 있으므로, 왜곡이 큰 카메라가 나쁜 카메라라는 뜻은 아니다. 그러나 가장자리를 펴면 픽셀이 늘어나 흐려진다. 왜곡이 큰 렌즈는 그에 맞는 카메라 모델도 필요하다.

### 3.5 MTF와 해상력

MTF(modulation transfer function)는 가는 무늬의 명암 차이가 얼마나 유지되는지를 나타낸다. 1에 가까우면 무늬가 선명하고, 0이면 구분되지 않는다. 렌즈의 데이터시트에는 렌즈만의 MTF가 나온다. 카메라 전체의 해상력은 ISO 12233에 정의된 방법으로 측정하며, 이 결과에는 이미지 센서와 ISP의 영향도 들어 있다. 샤프닝에 따라 결과가 달라지므로 렌즈의 MTF와 직접 비교하지 않는다.

이미지 센서가 올바르게 기록할 수 있는 가장 가는 무늬는 픽셀 간격이 정하며, 이 한계를 Nyquist 주파수라고 한다. 이보다 가는 무늬는 실제와 다른 무늬로 나타날 수 있다.

$$
\nu_{N} = \frac{1}{2p}
$$

픽셀 크기가 2.1 µm이면 $$\nu_N$$은 238 lp/mm다. lp/mm는 1 mm 안에 들어가는 흑백 선의 쌍을 뜻한다. 이 값은 컬러 필터가 없는 센서를 기준으로 한다. RGGB 배열에서는 빨강과 파랑 픽셀의 간격이 두 배이므로, 두 색의 한계는 절반인 119 lp/mm다.

픽셀이 작을수록 렌즈도 더 가는 무늬를 전달해야 한다. 렌즈의 해상력이 부족하면 해상도를 높여도 세부 형태는 거의 선명해지지 않는다. MTF는 영상 중앙과 가장자리에서 다르므로, 데이터시트에 중앙의 값만 있으면 가장자리의 값을 요청한다.

## 4. 이미지 센서, 셔터, FPS

### 4.1 해상도와 픽셀 크기

해상도는 가로와 세로 픽셀의 수다. **해상도가 높다고 항상 좋은 카메라는 아니다.** 센서 면의 크기가 같으면 픽셀 수가 늘수록 픽셀 하나가 작아져 받는 빛이 줄어든다. 데이터양과 처리 시간도 늘어난다.

따라서 필요한 거리에서 대상이 몇 픽셀로 보여야 하는지 먼저 정한다. 그다음 3.2절의 식으로 조건을 만족하는 픽셀 단위의 초점거리를 구하고, 필요한 FoV까지 담을 수 있는 해상도를 선택한다.

### 4.2 Rolling shutter와 global shutter

셔터 방식은 센서의 각 행이 언제 빛을 받는지를 정한다. 빛을 받은 뒤 행의 값을 읽어 내는 과정을 readout이라고 한다.

![Rolling shutter와 global shutter의 행별 노출](/assets/img/sensor-01-camera-specs/shutter-timing.svg){: width="760" }
_그림 4. 행별 노출과 readout의 순서. 시간 축은 실제 비율이 아니다._

| 항목 | Rolling shutter | Global shutter |
| :---: | --- | --- |
| 노출 | 행마다 차례로 시작 | 모든 행이 동시에 시작 |
| 장점 | 간단한 픽셀 구조, 감도와 dynamic range에 유리 | 움직임에 의한 기울어짐 없음 |
| 단점 | 회전하거나 빠르게 움직이면 형태 왜곡 | 픽셀 안의 저장 공간 때문에 감도에 불리 |
| 주된 용도 | 외부 인식, 주차 | 실내 IR 카메라, 고속 측정 |

_표 5. 셔터 방식의 비교._

Rolling shutter에서 첫 행과 마지막 행의 노출 시각은 영상 전체의 readout 시간 $$T_r$$만큼 다르다. 차량이 yaw rate(수직축 회전 각속도) $$\omega$$로 회전하면 그동안 카메라의 방향이 바뀌므로 수직 기둥이 기울어 보인다. 영상 중앙 부근에서 첫 행과 마지막 행 사이에 어긋나는 양은 다음과 같다.

$$
\Delta u \approx f\,\omega\,T_r
$$

$$f$$는 픽셀 단위의 초점거리이고, $$\omega$$의 단위는 rad/s다. 표 4의 60° 렌즈($$f$$ = 3,748픽셀)에서 yaw rate가 20°/s, readout 시간이 20 ms이면 약 26픽셀이 어긋난다. 기둥이 영상 세로의 일부만 차지하면 어긋나는 양도 그 비율만큼 줄어든다. 40 m 앞의 6 m 높이 기둥은 세로 562픽셀이므로 위와 아래가 약 7픽셀 어긋난다. 이 값들은 가정한 조건의 계산값이며 실측이 아니다.

Readout 시간은 데이터시트의 요약표에 나오지 않는 경우가 많으므로 제조사에 문의한다. LiDAR 점을 영상에 투영하려면 timestamp가 어느 행의 노출 시각인지도 함께 확인한다.

### 4.3 FPS와 노출 시간

FPS(frames per second)는 1초에 촬영하는 영상의 수다. FPS가 높으면 영상 사이의 간격이 짧아져 새로운 물체를 더 빨리 발견하고, 물체를 추적하기도 쉽다. 다음 표는 영상 사이의 간격 동안 차량이 이동하는 거리다.

| FPS | 영상 간격 | 60 km/h의 이동 거리 | 100 km/h의 이동 거리 |
| :---: | :---: | :---: | :---: |
| 10 | 100 ms | 1.67 m | 2.78 m |
| 30 | 33.3 ms | 0.56 m | 0.93 m |
| 60 | 16.7 ms | 0.28 m | 0.46 m |

_표 6. FPS에 따른 영상 간격과 차량의 이동 거리. 식으로 계산한 값이다._

FPS와 노출 시간은 다른 값이다. 노출 시간은 영상 한 장을 촬영하는 동안 빛을 받는 시간이고, 일반적으로 영상 간격보다 짧다. **같은 움직임이라면 영상이 번지는 정도는 FPS가 아니라 노출 시간이 결정한다.** 번짐은 대상이 영상에서 움직이는 속도(픽셀/s)에 노출 시간을 곱한 값이다. 앞의 60° 렌즈를 장착한 차량이 20°/s로 회전하면 번짐은 노출 1 ms에서 1.3픽셀, 10 ms에서 13픽셀이다.

FPS를 높이면 가능한 노출 시간의 상한이 줄어들어 야간 영상이 어두워질 수 있다. 데이터양도 FPS에 비례하여 늘어난다. 데이터시트의 최대 FPS는 특정 해상도와 bit 수에서만 가능한 값이므로, HDR을 켠 상태의 FPS도 확인한다.

## 5. 화질

### 5.1 SNR

SNR(signal-to-noise ratio)은 신호와 noise의 비다. SNR이 낮으면 어두운 영상에 거친 점이 나타나고 물체의 윤곽이 noise에 묻힌다.

픽셀에 들어오는 빛의 양은 같은 조건에서도 불규칙하게 변한다. 이 때문에 생기는 noise를 shot noise라고 하며, 그 분산은 모인 전자의 수와 같다. 픽셀에 모인 신호 전자의 수가 $$N_e$$, 빛이 없을 때의 noise가 전자 $$\sigma_d$$개이면 SNR은 다음과 같다. Noise 가운데 비중이 작은 양자화 오차와 픽셀 사이의 감도 차이는 생략했다.

$$
\mathrm{SNR} = \frac{N_e}{\sqrt{N_e + \sigma_d^2}}
$$

빛을 많이 받을수록 SNR이 높아진다. 그래서 큰 픽셀, 작은 F값, 긴 노출이 야간 영상에 유리하다. 신호를 증폭하는 비율인 gain을 높이면 영상은 밝아지지만 noise도 함께 커지고, 픽셀이 받은 빛의 양은 늘어나지 않는다. 밝은 곳이 더 빨리 포화되는 단점도 있다.

### 5.2 Dynamic range와 HDR

Dynamic range(DR)는 한 영상에서 구분할 수 있는 가장 밝은 값과 가장 어두운 값의 비다. 터널 출구처럼 밝은 곳과 어두운 곳이 함께 있는 장면에서 중요하다.

$$
\mathrm{DR} = 20\log_{10}\frac{N_{sat}}{N_{min}}\ [\mathrm{dB}]
$$

$$N_{sat}$$는 출력이 포화되기 직전까지 기록할 수 있는 전자 수이고, $$N_{min}$$은 구분할 수 있는 최소 전자 수다. 20 dB마다 밝기의 비가 10배 늘어난다. 120 dB는 100만 배에 해당한다.

$$N_{min}$$의 정의는 문서마다 다르다. Sony IMX530을 사용한 산업용 카메라의 측정 보고서를 예로 든다. 이 보고서는 카메라 성능의 측정 방법을 정한 EMVA 1288 표준을 따르며, $$N_{sat}$$는 9,503개다. 신호와 noise가 같아지는 전자 수인 2.86개를 $$N_{min}$$으로 사용하면 70.4 dB이고, 이것이 EMVA 1288의 DR이다. 빛이 없을 때의 noise인 2.19개를 사용하면 72.7 dB가 된다. 같은 센서의 DR도 정의에 따라 달라지므로, 제품을 비교할 때는 정의부터 확인한다.

HDR(high dynamic range)은 일반적인 픽셀을 한 번 노출할 때보다 넓은 밝기 범위를 기록하는 기술이다. 여러 번 노출하는 방식과, 한 번의 노출 안에서 픽셀의 구조로 범위를 넓히는 방식이 있다. 표의 LOFIC은 lateral overflow integration capacitor의 약자다.

| 방식 | 원리 | 단점 |
| :---: | --- | --- |
| Multi-exposure | 길이가 다른 여러 노출을 합침 | 움직이는 물체의 윤곽이 겹침, 짧은 노출의 LED flicker |
| Split pixel | 감도가 다른 두 영역을 한 픽셀에 배치 | 어두운 곳에 쓰는 면적 감소, 두 영역의 색 차이 |
| LOFIC | 넘친 전자를 픽셀 안의 축전기에 보관 | 축전기를 넣을 면적 필요, 고온에서 noise 증가 |

_표 7. HDR 방식의 비교._

세 방식 모두 서로 다른 신호를 이어 붙이는 밝기에서 SNR이 떨어질 수 있다. 따라서 DR과 함께 이 구간의 SNR도 확인한다.

### 5.3 LED flicker와 LFM

LED 신호등과 차량 등화는 빠르게 켜지고 꺼지면서 밝기를 조절하는 경우가 있다. 노출 시간이 LED가 꺼져 있는 시간보다 짧으면 켜진 신호등이 꺼진 것으로 기록될 수 있다. 켜진 구간과 겹치는 영상과 겹치지 않는 영상이 번갈아 나오면 신호등이 깜박이는 것처럼 보인다.

![LED의 점멸과 카메라 노출 시간의 관계](/assets/img/sensor-01-camera-specs/led-flicker.svg){: width="760" }
_그림 5. 노출 시간에 따른 LED의 기록. LED 주파수 90 Hz, 켜진 시간의 비율 25 %, 30 FPS로 가정한 예다. 파란 띠는 노출 구간이며, 0.5 ms의 띠는 잘 보이도록 넓게 그렸다._

노출이 언제 시작되더라도 LED가 켜진 구간과 겹치려면 노출 시간 $$T_e$$가 꺼져 있는 시간보다 길어야 한다. $$T$$는 점멸 주기, $$D$$는 켜진 시간의 비율이다.

$$
T_e > (1 - D)\,T
$$

이 식은 최소 조건이다. 겹치는 시간이 짧으면 LED가 어둡게 기록되므로, 노출을 한 주기 $$T$$ 이상으로 정하는 것이 안전하다. 주파수가 90 Hz이면 한 주기는 11.1 ms다.

낮에는 포화를 막기 위해 노출을 짧게 해야 하므로 이 조건을 만족하기 어렵다. LFM(LED flicker mitigation)은 긴 노출에서도 포화를 막아 LED가 꺼진 것으로 기록되는 문제를 줄이는 기능이다. 그러나 밝기의 변동은 남을 수 있고, 노출이 길어진 만큼 움직이는 물체가 더 번진다(4.3절).

LFM 모드의 최대 DR은 multi-exposure 모드보다 낮을 수 있다. 다른 차량용 이미지 센서인 onsemi AR0233AT의 DR은 노출 한 번에서 95 dB 초과, LFM 모드에서 120 dB, multi-exposure 모드에서 140 dB 초과다. "140 dB, LFM 지원"이라는 요약만 보고 두 성능을 동시에 얻는다고 판단하면 안 된다.

### 5.4 자동 노출과 자동 초점

자동 노출(AE)은 장면의 밝기에 따라 노출 시간과 gain을 바꾼다. 주행 중에는 밝기가 크게 변하므로 AE가 필요하다. 그러나 노출 시간이 바뀌면 timestamp와 실제 측정 시각의 차이도 변한다. 측정 시각은 보통 노출 구간의 중간으로 정하기 때문이다. Timestamp가 노출의 시작 시각이면, 노출이 1 ms에서 10 ms로 길어질 때 이 차이는 4.5 ms 늘어난다. 따라서 영상마다 실제 노출 시간을 기록하고, timestamp가 노출 시작과 영상 수신 가운데 어느 시각인지 확인한다.

초점은 캘리브레이션할 때의 위치로 고정하고, 운용 중에도 바꾸지 않는다. 초점을 바꾸면 초점거리와 왜곡이 조금씩 변하기 때문이다. 자동 초점 카메라는 초점을 고정할 수 있는 제품만 측정 용도로 사용한다.

## 6. 컬러 스페이스와 출력 형식

### 6.1 RAW, RGB, YUV

컬러 스페이스는 색을 숫자로 나타내는 규칙이다. 같은 숫자도 규칙을 다르게 해석하면 다른 색이 된다. 학습에 사용한 영상과 차량에서 받은 영상의 규칙이 다르면, 카메라가 정상이어도 인식 성능이 떨어질 수 있다.

카메라의 데이터시트에는 주로 RAW, RGB, YUV 가운데 하나가 출력 형식으로 적혀 있다.

- **RAW**: 이미지 센서가 측정한 값이다. 센서의 정보를 보존하지만, 색을 얻으려면 ISP 처리가 필요하다. 컬러 필터의 배열도 확인해야 한다. 가장 널리 알려진 배열은 빨강 1개, 초록 2개, 파랑 1개로 이루어진 Bayer(RGGB)다. 초록 대신 투명 필터를 사용하는 RCCB는 빛을 더 많이 받지만, 색을 정확하게 재현하기 어렵다.
- **RGB**: 픽셀마다 빨강, 초록, 파랑의 값이 있다. 화면 표시와 딥러닝 입력에 사용한다.
- **YUV**: 밝기(Y)와 색 차이(U, V)로 나눈 값이다. 사람의 눈은 색보다 밝기의 세부 변화에 민감하므로, U와 V의 수를 줄여 데이터양을 낮춘다.

![Bayer 배열과 YUV의 색 정보 배치](/assets/img/sensor-01-camera-specs/color-sampling.svg){: width="860" }
_그림 6. Bayer 배열과 YUV 형식의 비교. 점 하나는 U와 V 한 쌍을 나타내며, 실제 표본 위치는 형식마다 다르다._

### 6.2 출력 형식별 데이터양

출력 형식은 카메라가 1초에 보내는 데이터의 양을 정한다. 다음 표는 3840×2160 영상을 30 FPS로 보낼 때의 값이다. RGB888은 색마다 8 bit, RAW12는 픽셀마다 12 bit를 사용한다는 뜻이다.

| 형식 | 색 정보의 수 | 픽셀당 bit | 데이터양 |
| :---: | --- | :---: | :---: |
| RGB888, YUV 4:4:4 | 픽셀마다 | 24 | 5.97 Gbit/s |
| YUV 4:2:2 | 가로 2픽셀마다 | 16 | 3.98 Gbit/s |
| YUV 4:2:0 | 2×2픽셀마다 | 12 | 2.99 Gbit/s |
| RAW12 | – | 12 | 2.99 Gbit/s |

_표 8. 출력 형식별 데이터양. YUV는 성분마다 8 bit로 계산했으며, 전송에 추가되는 데이터는 제외했다._

4:2:0에서는 작은 신호등이나 가는 차선의 색이 주변과 섞일 수 있다. 4:2:2는 세로 방향의 섞임만 줄이며, 가로 방향은 4:2:0과 같다. 멀리 있는 등화의 색이 중요하면 4:4:4나 RAW도 검토한다.

카메라의 출력 형식과 파일의 저장 형식은 다르다. YUV 4:2:2는 카메라가 내보내는 픽셀 값의 배열이고, PNG, JPEG, H.264, H.265는 이미지나 영상을 압축하여 저장하는 방식이다. 표 8의 4:2:2 영상을 압축하지 않고 기록하면 1시간에 약 1.8 TB가 된다. 장시간 주행을 기록할 때는 저장 형식도 카메라와 함께 정한다.

### 6.3 색을 해석할 때 확인할 항목

영상을 받는 프로그램은 카메라와 같은 규칙으로 값을 해석해야 한다. 다음 항목을 데이터시트와 드라이버 설정에서 확인하고, 영상을 저장할 때 함께 기록한다.

- **채널 순서**: OpenCV는 컬러 영상을 BGR 순서로 읽는다. RGB로 학습한 모델에 그대로 넣으면 빨강과 파랑이 서로 바뀐다.
- **변환 계수**: YUV를 RGB로 바꾸는 계수는 표준마다 다르며, BT.601과 BT.709가 대표적이다. 영상을 만들 때와 읽을 때 같은 계수를 사용한다.
- **값의 범위**: 8 bit full range는 Y에 0~255를 모두 사용하고, limited range는 검은색을 16, 흰색을 235로 나타낸다. 범위를 잘못 해석하면 검은색이 회색으로 보이거나, 밝은 곳과 어두운 곳이 뭉개진다.

## 7. 스펙 보는 법

### 7.1 데이터시트를 읽는 순서

데이터시트에는 이미지 센서, 렌즈, 카메라 모듈의 값이 섞여 있다. 다음 순서로 읽으면 필요한 성능과 비교하기 쉽다.

| 단계 | 확인할 항목 | 계산하거나 판단할 내용 |
| :---: | :---: | --- |
| 1. 대상 | 센서, 모듈 중 무엇의 문서인지 | 완성된 카메라에서도 가능한 값인지 |
| 2. 시야 | 해상도, 픽셀 크기, HFoV, 초점거리, 왜곡 | 필요한 거리에서 대상의 픽셀 수 |
| 3. 움직임 | 셔터, readout 시간, FPS, 노출 시간 | 기울어짐과 번짐의 크기 |
| 4. 밝기 | DR, HDR, LFM, F값 | 동시에 사용할 수 있는 기능 |
| 5. 출력 | 형식, bit 수, 인터페이스, 지원 플랫폼 | 링크의 여유, 수신 보드와 드라이버의 유무 |
| 6. 동기화 | 외부 trigger, frame sync | 다른 카메라, LiDAR와 동시 촬영 가능 여부 |
| 7. 환경 | 동작 온도, 방수 등급, 전원 | 장착할 위치의 조건 |

_표 9. 데이터시트를 읽는 순서._

2단계가 조건을 만족하지 않으면 렌즈나 해상도를 바꾸어 다시 계산한다. 5단계에서 데이터양이 링크의 한계를 넘으면 출력 형식이나 FPS를 바꾸고 3단계부터 다시 확인한다.

### 7.2 데이터시트 읽기의 예

다음 표는 JV8S-AR0820C의 60° 렌즈 모델을 앞의 순서로 읽은 결과다. 특정 제품을 권장하는 것이 아니라 읽는 방법을 보이기 위한 예다.

| 항목 | 데이터시트의 값 | 해석 |
| :---: | :---: | :---: |
| 문서의 대상 | 카메라 모듈, 이미지 센서 AR0820 | 센서 문서도 함께 확인 |
| 해상도, 픽셀 크기 | 3840×2160, 2.1 µm | 센서 면 8.06 × 4.54 mm |
| 렌즈 | 60°, 7.87 mm, F1.8 | 40 m의 보행자가 세로 약 159픽셀 |
| 셔터 | 표기 없음 | 센서 문서에 rolling shutter |
| Readout 시간 | 표기 없음 | 제조사 문의 |
| FPS | 30 | 60 km/h에서 영상마다 0.56 m 이동 |
| HDR | 지원, DR 수치 없음 | 센서 문서에 140 dB, 모듈의 값은 문의 |
| LFM | "/"로 표기 | 제조사 문의 |
| 출력 | YUV422, 8 bit | 데이터양 3.98 Gbit/s |
| 인터페이스 | GMSL2, 6 Gbit/s | 유효 전송량 약 5.2 Gbit/s의 77 % 사용 |
| 동기화 | 다중 카메라 동기화 지원 | 수신 보드의 frame sync 출력 확인 |
| 전원 | 9~16 V, 케이블로 공급(PoC) | 수신 보드의 전원 공급 능력 확인 |
| 동작 온도, 방수 | −40~85 °C, IP67(렌즈) | 장착 위치의 온도와 방수 조건과 비교 |

_표 10. 차량용 카메라 모듈의 데이터시트 읽기. 픽셀 수, 이동 거리, 데이터양은 계산값이다. 유효 전송량은 같은 GMSL2 방식의 수신 칩 MAX9296A 데이터시트의 값이다._

링크의 표기 속도를 모두 영상에 사용할 수는 없으므로, 데이터양은 유효 전송량과 비교한다.

**모듈의 데이터시트에 없는 값은 먼저 이미지 센서의 문서에서 찾고, 남은 항목을 제조사에 문의한다.** AR0820AT의 문서에는 rolling shutter와 140 dB HDR이 적혀 있다. 그러나 이 값은 센서의 최대 성능이며, 모듈에서도 같은 성능이 나온다는 보장은 없다. 모듈의 DR과 HDR 설정, readout 시간은 구매하기 전에 확인한다.

### 7.3 오해하기 쉬운 표기

- **최대값**: 최대 FPS, 최대 DR, 최고 해상도는 같은 설정에서 동시에 얻지 못할 수 있다. AR0820AT는 3-exposure HDR에서 최대 40 FPS, 4-exposure HDR에서 30 FPS를 지원한다.
- **이미지 센서의 값**: 센서의 최대 FPS가 카메라의 FPS는 아니다. 위의 예에서도 센서는 최대 40 FPS를 지원하지만 모듈은 30 FPS로 표기되어 있다.
- **Automotive grade와 ASIL**: 이미지 센서가 차량용이라고 해서 카메라 전체가 차량용 시험을 통과했다는 뜻은 아니다. 센서 문서의 ASIL 표기도 카메라 모듈의 기능안전 등급을 뜻하지 않는다.
- **화질**: 해상도와 DR이 같아도 렌즈와 ISP에 따라 영상이 다르다. 차량용 카메라의 화질을 객관적으로 측정하는 방법은 IEEE 2020-2024에 정리되어 있다.

데이터시트만으로 화질을 확정할 수 없으므로, 후보를 줄인 뒤에는 샘플 카메라로 야간, 역광, LED 신호등을 직접 촬영하여 비교한다.

### 7.4 스펙 계산 코드

다음 코드는 해상도, 픽셀 크기, 초점거리에서 센서의 폭, 왜곡이 없을 때의 HFoV, 대상의 픽셀 수, 데이터양을 구한다. 입력은 표 10의 값이다.

**Python**

```python
import math


def sensor_width_mm(width_px: int, pixel_um: float) -> float:
    return width_px * pixel_um / 1000.0


def hfov_deg(width_mm: float, focal_mm: float) -> float:
    return math.degrees(2.0 * math.atan(width_mm / (2.0 * focal_mm)))


def target_px(height_m: float, distance_m: float, focal_px: float) -> float:
    return focal_px * height_m / distance_m


def data_rate_gbps(width_px: int, height_px: int, fps: float, bits: float) -> float:
    return width_px * height_px * fps * bits / 1e9


if __name__ == "__main__":
    width, height, pixel, focal = 3840, 2160, 2.1, 7.87
    w_mm = sensor_width_mm(width, pixel)
    f_px = focal * 1000.0 / pixel
    print(f"sensor width: {w_mm:.2f} mm")
    print(f"pinhole HFoV: {hfov_deg(w_mm, focal):.1f} deg")
    print(f"focal length: {f_px:.0f} px")
    print(f"pedestrian at 40 m: {target_px(1.7, 40.0, f_px):.0f} px")
    print(f"data rate: {data_rate_gbps(width, height, 30.0, 16.0):.2f} Gbit/s")
```

**C++17**

```cpp
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace camera {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr float64_t pi{3.14159265358979323846};

[[nodiscard]] inline float64_t sensor_width_mm(const float64_t width_px,
                                               const float64_t pixel_um) noexcept {
  return (width_px * pixel_um) / 1000.0;
}

[[nodiscard]] inline float64_t hfov_deg(const float64_t width_mm,
                                        const float64_t focal_mm) noexcept {
  return (2.0 * std::atan(width_mm / (2.0 * focal_mm)) * 180.0) / pi;
}

[[nodiscard]] inline float64_t target_px(const float64_t height_m, const float64_t distance_m,
                                         const float64_t focal_px) noexcept {
  return (focal_px * height_m) / distance_m;
}

[[nodiscard]] inline float64_t data_rate_gbps(const float64_t width_px, const float64_t height_px,
                                              const float64_t fps, const float64_t bits) noexcept {
  return (width_px * height_px * fps * bits) / 1.0e9;
}

inline void print_report() {
  constexpr float64_t width{3840.0};
  constexpr float64_t height{2160.0};
  constexpr float64_t pixel{2.1};
  constexpr float64_t focal{7.87};
  const float64_t w_mm{sensor_width_mm(width, pixel)};
  const float64_t f_px{(focal * 1000.0) / pixel};
  std::cout << std::fixed << std::setprecision(2);
  std::cout << "sensor width: " << w_mm << " mm\n";
  std::cout << std::setprecision(1) << "pinhole HFoV: " << hfov_deg(w_mm, focal) << " deg\n";
  std::cout << std::setprecision(0) << "focal length: " << f_px << " px\n";
  std::cout << "pedestrian at 40 m: " << target_px(1.7, 40.0, f_px) << " px\n";
  std::cout << std::setprecision(2)
            << "data rate: " << data_rate_gbps(width, height, 30.0, 16.0) << " Gbit/s\n";
}

}  // namespace camera

int main() {
  std::int32_t status{0};
  try {
    camera::print_report();
  } catch (...) {
    status = 1;
  }
  return status;
}
```

두 프로그램의 출력은 같다.

```text
sensor width: 8.06 mm
pinhole HFoV: 54.3 deg
focal length: 3748 px
pedestrian at 40 m: 159 px
data rate: 3.98 Gbit/s
```

## 정리

- 카메라의 영상은 렌즈, 이미지 센서, ISP가 함께 결정한다. 이미지 센서의 이름이나 해상도만으로 카메라를 비교하지 않는다.
- 먼 대상이 몇 픽셀로 보이는지는 픽셀 단위의 초점거리로 계산한다. 표기 FoV에서 초점거리를 역산하지 않는다.
- 같은 움직임에서 기울어짐은 셔터 방식과 readout 시간, 번짐은 노출 시간이 결정한다.
- DR은 정의와 동작 모드에 따라 달라진다. HDR, LFM, 최대 FPS를 동시에 사용할 수 있는지 확인한다.
- 색을 올바르게 해석하려면 출력 형식, 변환 계수, 값의 범위, 채널 순서를 함께 기록한다.
- 모듈의 데이터시트에 없는 항목은 이미지 센서의 문서와 제조사에서 확인하고, 마지막에는 샘플로 직접 촬영하여 비교한다.

## 참고 자료

- SENSING, "JV8S-AR0820C-5300-G2A-Hxxx 8MP GMSL2 Camera," Rev. 3, 2024. <https://nnz-ipc.ru/files/documentation/sensing/jv8s-ar0820c-5300-g2a-hxxx_en.pdf>
- onsemi, "AR0820AT Product Overview." <https://www.onsemi.com/parametrics/AR0820AT/create-overview-pdf>
- onsemi, "AR0233AT Product Overview." <https://mm.digikey.com/Volume0/opasdata/d220001/medias/docus/7169/AR0233AT-3688810.pdf>
- Maxim Integrated, "MAX9296A Data Sheet." <https://atta.szlcsc.com/upload/public/pdf/source/20220810/75AA1D3B85D263291249875EF82149C5.pdf>
- S. Velichko et al., "Automotive 3 µm HDR Image Sensor With LFM and Distance Functionality," onsemi TND6372/D, 2023. <https://www.onsemi.com/pub/collateral/tnd6372-d.pdf>
- S. Velichko, "Super-Exposure Pixels Mitigate LED Flicker in the Most Demanding Automotive Environments," onsemi TND6449/D, 2024. <https://www.onsemi.com/download/white-papers/pdf/tnd6449-d.pdf>
- Matrix Vision, "EMVA 1288 Data Sheet m0999: BVS CA-BN4-0246ZC," 2022. <https://assets.balluff.com/EMVA1288/PDF/emva1288_report_BVS-CA-BN4-0246ZC_short.pdf>
- ISO, "ISO 12233:2024 Digital cameras — Resolution and spatial frequency responses," 2024. <https://www.iso.org/standard/88626.html>
- IEEE, "IEEE 2020-2024 IEEE Standard for Automotive System Image Quality," 2025. <https://standards.ieee.org/ieee/2020/6765/>
- Linux Kernel, "Detailed Colorspace Descriptions." <https://docs.kernel.org/userspace-api/media/v4l/colorspaces-details.html>
- Linux Kernel, "Buffers." <https://docs.kernel.org/userspace-api/media/v4l/buffer.html>
- OpenCV, "Image file reading and writing." <https://github.com/opencv/opencv/blob/4.x/modules/imgcodecs/include/opencv2/imgcodecs.hpp>

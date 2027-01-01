---
title: "Allan 분산으로 IMU noise 파라미터 구하기"
description: "IMU를 정지시켜 기록한 데이터에서 센서 융합 필터에 입력할 noise density와 bias random walk를 구하는 방법. Allan 분산의 원리, 그래프 판독, 측정 절차, 공개 기록에 적용한 예, Python·C++ 코드."
date: 2026-12-26 20:40:00 +0900
categories: [센서, GNSS·IMU]
tags: [imu, allan-variance, noise-density, angle-random-walk, bias-instability, sensor-fusion]
series: sensor
series_order: 13
math: true
---

> **이 글의 내용**
>
> - **목적**: 센서 융합 필터에 입력할 IMU의 noise 파라미터를 Allan 분산으로 구하는 방법을 설명한다.
> - **대상**: EKF, factor graph, visual-inertial odometry 등에서 IMU의 noise 값을 설정하는 개발자
> - **다루는 내용**
>   1. **Noise 파라미터**: 필요한 이유와 구하는 값
>   2. **Allan 분산의 원리**: 계산 방법과 그래프 판독
>   3. **측정 절차**: 기록 조건, 기록 길이, 단계별 작업
>   4. **적용 예**: 공개된 BMI160 기록에서 구한 값
>   5. **계산 코드**: Python과 C++
>   6. **필터 입력**: 샘플링 주기에 따른 변환과 배율
>   7. **데이터시트와의 비교**: 정의의 차이
> - **기준 자료**: TUM VI 데이터셋의 정지 기록, NIST SP 1065, Kalibr 문서
{: .prompt-summary }

## 1. Noise 파라미터

### 1.1 필요한 이유

센서 융합 필터는 IMU로 예측한 움직임을 GNSS나 카메라의 측정값으로 보정한다. 예측과 측정값이 서로 다르면 필터는 둘 가운데 어느 쪽을 더 신뢰할지 정해야 한다. 이 판단의 기준이 되는 값이 IMU의 noise 파라미터이며, 사용자가 직접 입력한다.

| 입력한 값 | 필터의 동작 | 결과 |
| :---: | --- | --- |
| 실제보다 작음 | IMU를 지나치게 신뢰한다 | GNSS나 카메라의 보정이 거의 반영되지 않는다 |
| 실제보다 큼 | 다른 센서를 지나치게 신뢰한다 | 추정값이 다른 센서의 noise를 따라 흔들린다 |

_표 1. Noise 파라미터를 잘못 입력했을 때의 결과._

### 1.2 구하는 값

정지한 IMU의 실제 각속도는 0이다. 그런데 출력은 0이 아니며 계속 변한다. 이 변화는 성질이 다른 두 가지 오차로 나눌 수 있다.

- **White noise**: 샘플마다 불규칙하게 달라지는 오차다. 여러 샘플을 평균하면 줄어든다.
- **Bias의 변화**: 출력이 한쪽으로 치우친 정도(bias)가 시간에 따라 천천히 달라지는 오차다. 오래 평균해도 줄지 않는다.

필터에는 두 오차의 크기를 각각 입력한다.

| 파라미터 | 기호 | 나타내는 오차 | Gyro 단위 | 가속도계 단위 |
| :---: | :---: | :---: | :---: | :---: |
| Noise density | $$N$$ | White noise의 크기 | rad/s/√Hz | m/s²/√Hz |
| Bias random walk | $$K$$ | Bias가 변하는 정도 | rad/s²/√Hz | m/s³/√Hz |

_표 2. 센서 융합 필터에 입력하는 IMU noise 파라미터. 가속도계와 gyro에 각각 필요하다._

두 오차는 출력에 섞여 있으므로 표준편차 하나로는 구분할 수 없다. Allan 분산은 평균하는 시간을 바꾸면서 출력의 변화를 계산하여 두 오차를 분리하는 방법이다. Bias 자체의 값과 scale factor를 보정하는 방법은 [IMU 캘리브레이션 방법과 절차]({% post_url 2026-12-26-sensor-07-imu %})에서 다룬다.

### 1.3 구하는 방법의 선택

| 방법 | 장점 | 단점 | 적합한 경우 |
| :---: | --- | --- | :---: |
| 데이터시트 | 측정이 필요 없다 | $$K$$가 표기되지 않은 제품이 많고, 정의가 제품마다 다르다(7장) | 센서 선정 |
| Allan 분산 | 실제 센서와 설정에서 $$N$$과 $$K$$를 모두 구한다 | 수 시간의 정지 기록이 필요하다 | 필터의 초기값 |
| 필터 튜닝 | 진동과 온도 변화의 영향까지 반영한다 | 초기값이 필요하고, 결과가 해당 주행 조건에만 맞는다 | 최종값 |

_표 3. Noise 파라미터를 구하는 방법의 비교._

**Allan 분산으로 초기값을 구하고, 주행 기록으로 필터를 튜닝하여 최종값을 정하는 순서를 권장한다.** 정지 기록에는 주행 중의 진동과 온도 변화가 포함되지 않으므로, 최종값은 일반적으로 Allan 분산으로 구한 값보다 크다.

## 2. Allan 분산의 원리

### 2.1 계산 방법

Allan 분산은 다음 순서로 계산한다.

1. 정지 기록을 길이가 $$\tau$$초인 구간으로 나눈다.
2. 구간마다 출력을 평균한다. $$k$$번째 구간의 평균을 $$\bar\omega_k$$라 한다.
3. 이웃한 두 구간의 평균의 차이를 구한다.
4. 차이의 제곱을 모두 평균하고 2로 나눈다.

$$
\sigma^2(\tau)=\frac{1}{2}\left\langle(\bar\omega_{k+1}-\bar\omega_k)^2\right\rangle
$$

$$\langle\cdot\rangle$$은 전체 구간에 대한 평균이다. $$\sigma^2(\tau)$$의 제곱근 $$\sigma(\tau)$$를 Allan deviation이라고 하며, 그래프는 보통 Allan deviation으로 그린다. $$\tau$$를 0.01초에서 수천 초까지 바꾸면서 이 계산을 반복하면 곡선 하나가 얻어진다.

$$\tau$$에 따라 $$\sigma(\tau)$$가 달라지는 이유는 두 오차의 성질이 다르기 때문이다.

- **$$\tau$$가 짧을 때**: 평균하는 샘플이 적어 white noise가 많이 남는다. $$\tau$$를 늘리면 white noise가 평균되어 $$\sigma(\tau)$$가 감소한다.
- **$$\tau$$가 길 때**: White noise는 거의 사라지지만, 이웃한 두 구간 사이에 bias가 변한다. $$\tau$$를 늘리면 bias의 변화가 커져 $$\sigma(\tau)$$가 증가한다.

따라서 곡선은 감소하다가 최솟값을 지나 다시 증가하는 모양이 된다.

### 2.2 그래프 판독

가로축과 세로축을 모두 로그 눈금으로 그리면 오차의 종류에 따라 곡선의 기울기가 달라진다.

![Allan deviation의 기울기와 N, B, K를 읽는 위치](/assets/img/sensor-13-allan-variance/slopes.svg){: width="720" }
_그림 1. Allan deviation 곡선의 구성을 나타낸 개념도. 검은 실선이 전체 곡선이고, 점선은 각 오차가 차지하는 부분이다._

| 구간 | 기울기 | 주된 오차 | Allan deviation | 구하는 값 |
| :---: | :---: | :---: | :---: | --- |
| 왼쪽 | −1/2 | White noise | $$N/\sqrt{\tau}$$ | $$\tau=1$$초에서 직선의 값이 $$N$$이다 |
| 가운데 | 0 | Bias instability | $$0.664\,B$$ | 곡선의 최솟값 $$\sigma_{\min}$$을 읽는다 |
| 오른쪽 | +1/2 | Bias random walk | $$K\sqrt{\tau/3}$$ | $$\tau=3$$초까지 연장한 직선의 값이 $$K$$다 |

_표 4. Allan deviation 곡선의 구간별 판독 방법. Bias instability $$B$$는 flicker noise에 의한 bias 변화의 크기다._

$$\tau=1$$초와 $$\tau=3$$초를 쓰는 이유는 식에 있다. $$N/\sqrt{\tau}$$에 $$\tau=1$$을 대입하면 $$N$$이 되고, $$K\sqrt{\tau/3}$$에 $$\tau=3$$을 대입하면 $$K$$가 된다.

$$K$$는 곡선의 값이 아니라 **직선을 연장한 값**이라는 점에 유의한다. $$\tau=3$$초에서 곡선 자체는 대부분 white noise에 의한 값이다.

### 2.3 최솟값으로 K를 계산하는 방법

오른쪽의 기울기 +1/2 구간은 $$\tau$$가 수천 초일 때 나타나므로, 기록이 짧으면 보이지 않는다. 이때는 곡선의 최솟값 $$\sigma_{\min}$$으로 $$K$$를 계산한다.

필터는 IMU의 오차가 white noise와 bias random walk의 합이라고 가정한다. 이 가정에 따른 Allan 분산은 다음과 같다.

$$
\sigma^2(\tau)=\frac{N^2}{\tau}+\frac{K^2\tau}{3}
$$

이 식은 $$\tau=\sqrt{3}\,N/K$$에서 최솟값 $$2NK/\sqrt{3}$$을 갖는다. 이 값이 측정한 최솟값 $$\sigma_{\min}^2$$과 같다고 두고 $$K$$에 대해 풀면 다음 식을 얻는다.

$$
K=\frac{\sqrt{3}\,\sigma_{\min}^2}{2N}
$$

두 방법으로 구한 $$K$$는 서로 다르다. 어느 값을 사용할지는 센서 융합의 조건에 따라 정한다.

| $$K$$를 구하는 방법 | 특징 | 적합한 경우 |
| :---: | --- | :---: |
| 최솟값으로 계산 | 수 초에서 수 분 사이의 bias 변화에 맞는다. 긴 시간의 변화는 실제보다 크게 예상한다 | GNSS나 카메라가 자주 보정하는 필터 |
| +1/2 직선의 연장 | 수천 초에 걸친 변화에 맞는다. 짧은 시간의 변화는 실제보다 작게 예상한다 | 센서의 특성 분석 |

_표 5. K를 구하는 두 방법의 비교._

일반적인 센서 융합에는 최솟값으로 계산한 $$K$$를 권장한다. Kalibr 문서도 white noise와 bias random walk가 주된 오차일 때 최솟값과 $$N$$으로 bias 파라미터를 정할 수 있다고 설명한다.

## 3. 측정 절차

### 3.1 단계별 작업

| 단계 | 작업 | 이유 |
| :---: | --- | --- |
| 1. 설정 | 출력 주기, 측정 범위, 내부 filter를 실제 사용 조건과 동일하게 설정한다. 자동 bias 제거 기능은 끈다 | 설정에 따라 noise의 크기가 달라진다 |
| 2. 설치 | 진동과 바람이 없는 장소에 IMU를 고정한다 | 외부의 움직임이 noise로 계산된다 |
| 3. 예열 | 전원을 켠 뒤 내부 온도가 일정해질 때까지 기다린다 | 온도가 변하면 bias도 변한다 |
| 4. 기록 | 가속도, 각속도, 온도, 센서의 측정 시각을 기록한다 | 온도와 누락 여부를 나중에 확인한다 |
| 5. 점검 | 샘플의 누락, 중복, 포화를 확인한다. 누락이 있으면 누락이 없는 가장 긴 구간만 사용한다 | 샘플이 누락되면 $$\tau$$가 실제 시간과 달라진다 |
| 6. 계산 | 축마다 Allan deviation을 계산한다 | 축마다 noise의 크기가 다르다 |
| 7. 판독 | $$N$$, $$\sigma_{\min}$$, $$K$$를 구한다 | – |
| 8. 변환 | 필터가 요구하는 단위와 형식으로 변환한다(6장) | 필터마다 입력 형식이 다르다 |
| 9. 튜닝 | 주행 기록으로 배율을 조정한다(6장) | 정지 기록에 없는 오차를 반영한다 |

_표 6. 정지 기록에서 필터 입력값을 구하는 절차._

### 3.2 기록 길이

필요한 기록 길이는 구하려는 값에 따라 다르다. $$N$$은 $$\tau$$가 1초 이하인 구간에서 구하므로 짧은 기록으로도 충분하다. 최솟값과 $$K$$는 $$\tau$$가 수십 초에서 수천 초인 구간에서 구하므로 긴 기록이 필요하다.

$$\tau$$가 길어질수록 기록에서 얻을 수 있는 구간의 수가 줄어 결과의 불확도가 커진다. 표 7은 기록 길이가 $$\tau$$의 몇 배인지에 따라 실제 값이 있을 수 있는 범위를 나타낸다.

| 기록 길이 ÷ $$\tau$$ | 실제 값의 범위(95%) | $$\tau=1000$$초일 때의 기록 길이 |
| :---: | :---: | :---: |
| 5 | 계산값의 0.60~2.93배 | 1.4시간 |
| 10 | 계산값의 0.69~1.78배 | 2.8시간 |
| 20 | 계산값의 0.77~1.42배 | 5.6시간 |
| 50 | 계산값의 0.85~1.22배 | 13.9시간 |
| 100 | 계산값의 0.89~1.14배 | 27.8시간 |

_표 7. 기록 길이에 따른 Allan deviation의 95% 신뢰구간. Bias instability가 지배하는 구간에 대해 NIST SP 1065 Table 5의 근사식으로 계산했다._

공개 도구의 문서는 allan_variance_ros가 3시간 이상, Kalibr가 약 15~24시간, OpenVINS가 20시간 이상의 기록을 권장한다.

### 3.3 구간을 겹쳐서 계산하는 방법

기록을 겹치지 않게 나누면 $$\tau$$가 길 때 구간이 몇 개만 남는다. 구간의 시작점을 샘플 하나씩 이동하면서 모든 구간을 사용하면 같은 기록에서 더 안정적인 결과를 얻는다. 이 방법을 overlapping Allan 분산이라고 하며, NIST SP 1065도 이 방법의 신뢰도가 더 높다고 설명한다.

샘플 간격을 $$\tau_0$$, 구간 하나의 샘플 수를 $$m$$, 각속도를 적분한 각도를 $$\theta_k$$($$k=0,\dots,L$$)라 하면 $$\tau=m\tau_0$$이고 계산식은 다음과 같다.

$$
\begin{aligned}
\Delta_k&=\theta_{k+2m}-2\theta_{k+m}+\theta_k\\[1ex]
\sigma^2(\tau)&=\frac{1}{2\tau^2(L-2m+1)}\sum_{k=0}^{L-2m}\Delta_k^2
\end{aligned}
$$

구간의 평균은 양 끝 각도의 차이를 $$\tau$$로 나눈 값이므로, 구간마다 평균을 다시 계산할 필요가 없다. 5장의 코드는 이 식을 사용한다.

## 4. 적용 예

### 4.1 데이터와 결과

TUM VI 데이터셋의 `imu-static`은 Bosch BMI160 IMU를 정지시켜 약 200 Hz로 기록한 데이터다. 처음 12시간(8,640,625샘플)에 3.3절의 식을 적용했다.

![BMI160 gyro의 Allan deviation과 N, K의 판독](/assets/img/sensor-13-allan-variance/allan-tumvi.svg){: width="720" }
_그림 2. TUM VI `imu-static`의 처음 12시간으로 계산한 gyro의 Allan deviation. 점선은 세 축의 RMS 곡선에 맞춘 기울기 −1/2, +1/2 직선이다._

$$\tau$$가 수 초보다 짧은 구간에서는 곡선이 기울기 −1/2 직선을 따라 감소한다. 약 20초에서 500초 사이는 거의 평평하고, 1,000초보다 긴 구간에서는 증가한다. 2장에서 설명한 세 구간이 모두 나타난다.

| 센서 | 값 | x | y | z | 세 축 RMS |
| :---: | :---: | :---: | :---: | :---: | :---: |
| Gyro | $$N$$ [10⁻⁵ rad/s/√Hz] | 8.79 | 7.45 | 7.83 | 8.04 |
| | 최솟값 $$\sigma_{\min}$$ [10⁻⁵ rad/s] | 3.69 | 2.05 | 1.79 | 2.80 |
| | $$K$$, 직선 [10⁻⁶ rad/s²/√Hz] | 2.29 | 1.28 | 1.59 | 1.77 |
| 가속도계 | $$N$$ [10⁻³ m/s²/√Hz] | 1.33 | 1.15 | 1.53 | 1.35 |
| | 최솟값 $$\sigma_{\min}$$ [10⁻⁴ m/s²] | 3.36 | 5.01 | 4.46 | 4.62 |
| | $$K$$, 직선 [10⁻⁵ m/s³/√Hz] | 5.84 | 5.75 | 2.28 | 4.95 |

_표 8. BMI160의 12시간 기록에서 구한 값. $$N$$은 0.02~1초, 직선의 $$K$$는 1,000~4,900초 구간에서 구했다. 세 축 RMS는 세 축의 Allan 분산을 평균한 곡선에서 구한 값이다._

- **$$N$$의 검증**: 데이터셋 논문(Schubert 등, 2018)은 111시간 전체 기록으로 gyro 8.0×10⁻⁵ rad/s/√Hz, 가속도계 1.4×10⁻³ m/s²/√Hz를 보고했다. 12시간 기록으로 구한 값과 4% 이내로 일치한다.
- **축별 차이**: Gyro x축의 최솟값은 y축과 z축의 약 두 배다. 세 축에 같은 값을 입력하면 x축의 bias 변화를 실제보다 작게 예상하게 된다.
- **$$K$$의 한계**: 가속도계는 오른쪽 구간의 기울기가 축마다 0.24~0.84로, +1/2과 일치하지 않는다. 이 경우 직선에서 구한 $$K$$는 대략적인 크기로만 사용한다.

### 4.2 최솟값으로 계산한 K

표 8의 gyro 세 축 RMS 값을 2.3절의 식에 대입하면 다음과 같다.

$$
\begin{aligned}
K&=\frac{\sqrt{3}\,(2.80\times10^{-5})^2}{2\times8.04\times10^{-5}}\\[1ex]
&=8.4\times10^{-6}\ \mathrm{rad/s^2/\sqrt{Hz}}
\end{aligned}
$$

직선에서 구한 1.77×10⁻⁶의 약 4.8배다. 어느 값이 필터에 적합한지 확인하기 위해, 1초에서 1,000초 사이에서 각 $$K$$로 계산한 곡선과 실제 곡선을 비교했다.

| $$K$$를 구한 방법 | $$K$$ [rad/s²/√Hz] | 실제 값 ÷ 계산값의 최대 |
| :---: | :---: | :---: |
| +1/2 직선의 연장 | 1.77×10⁻⁶ | 2.2배($$\tau$$ 82초) |
| 최솟값으로 계산 | 8.44×10⁻⁶ | 1.15배($$\tau$$ 9초) |

_표 9. 두 K로 계산한 곡선과 실제 Allan deviation의 비교. 세 축 RMS 기준이다._

직선에서 구한 $$K$$를 입력하면 필터는 82초 동안의 bias 변화를 실제의 절반 이하로 예상한다. 최솟값으로 계산한 $$K$$를 입력하면 실제 값이 예상보다 큰 정도가 최대 15%로 줄어든다. 반대로 긴 시간에서는 예상이 지나치게 커진다. 1,000초에서는 계산값이 실제 값의 약 4.6배이므로, GNSS가 오래 단절되면 필터가 오차를 실제보다 크게 예상한다.

### 4.3 온도의 영향

같은 12시간 기록을 3시간씩 나누어 계산하면 온도의 영향을 확인할 수 있다.

| 구간 | 내부 온도 | $$\sigma(1\,\mathrm{s})$$ | $$\sigma(1000\,\mathrm{s})$$ |
| :---: | :---: | :---: | :---: |
| 0~3시간 | 31.6~33.5°C | 8.29 | 4.32 |
| 3~6시간 | 31.5~32.2°C | 8.35 | 2.78 |
| 6~9시간 | 31.2~31.5°C | 8.27 | 2.54 |
| 9~12시간 | 30.9~31.3°C | 8.27 | 2.42 |

_표 10. 기록 구간별 gyro의 Allan deviation [10⁻⁵ rad/s]. 세 축의 RMS이고, 온도는 1분 평균의 범위다._

$$\tau=1$$초의 값은 네 구간에서 1% 이내로 일치한다. White noise는 이 정도의 온도 변화에 영향을 받지 않는다. 반면 $$\tau=1000$$초의 값은 온도가 약 2°C 변한 첫 구간에서 나머지 구간의 1.6~1.8배다. 온도 변화에 따라 bias가 변한 영향으로 해석할 수 있다. 그러므로 예열한 뒤에 기록하고, 결과에는 기록 중의 온도 범위를 함께 표기한다.

## 5. 계산 코드

다음 코드는 Allan deviation, 최솟값으로 계산한 $$K$$, 6장에서 설명할 이산 시간의 표준편차를 계산한다. 출력의 처음 두 줄은 계산이 올바른지 확인한 결과다. NIST SP 1065에 실린 시험 데이터 9개를 입력했으며, 문서의 값은 $$m=1$$에서 91.22945, $$m=2$$에서 85.95287이다. 나머지 세 줄에는 4장에서 구한 BMI160 gyro의 값을 입력했다.

```python
from __future__ import annotations

import math

import numpy as np


def overlapping_adev(rate: np.ndarray, fs_hz: float, m: int) -> float:
    """tau = m / fs_hz의 overlapping Allan deviation. 단위는 rate와 같다."""
    if m < 1 or rate.size < 2 * m:
        raise ValueError("샘플이 2m개 이상 필요하다")
    theta = np.concatenate(([0.0], np.cumsum(rate - rate.mean()))) / fs_hz
    diff = theta[2 * m:] - 2.0 * theta[m:-m] + theta[:-2 * m]
    tau = m / fs_hz
    return float(np.sqrt(np.mean(diff**2) / 2.0) / tau)


def bias_walk_from_floor(noise_density: float, floor: float) -> float:
    """N+K 모델의 최솟값이 바닥값과 같아지는 K."""
    return math.sqrt(3.0) * floor**2 / (2.0 * noise_density)


def discrete_sigmas(noise_density: float, bias_walk: float, fs_hz: float) -> tuple[float, float]:
    """연속 시간의 N, K를 샘플 간격 1 / fs_hz의 표준편차로 바꾼다."""
    return noise_density * math.sqrt(fs_hz), bias_walk / math.sqrt(fs_hz)


if __name__ == "__main__":
    nist = np.array([892.0, 809.0, 823.0, 798.0, 671.0, 644.0, 883.0, 903.0, 677.0])
    for m in (1, 2):
        print(f"m={m} adev={overlapping_adev(nist, 1.0, m):.5f}")

    n_gyro = 8.04e-5  # rad/s/sqrt(Hz)
    k_gyro = bias_walk_from_floor(n_gyro, 2.80e-5)
    sigma_d, sigma_bd = discrete_sigmas(n_gyro, k_gyro, 199.374)
    print(f"K={k_gyro:.3e} rad/s^2/sqrt(Hz)")
    print(f"sigma_d={sigma_d:.3e} rad/s")
    print(f"sigma_bd={sigma_bd:.3e} rad/s")
```

```cpp
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace imu {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

struct DiscreteSigmas {
  float64_t white{0.0};
  float64_t bias_step{0.0};
};

// tau = m / fs_hz의 overlapping Allan deviation. 단위는 rate와 같다.
template <std::size_t Size>
[[nodiscard]] float64_t overlapping_adev(const std::array<float64_t, Size>& rate,
                                         const float64_t fs_hz, const std::size_t m) {
  if ((m < 1U) || (Size < (2U * m))) {
    throw std::invalid_argument("rate needs at least 2m samples");
  }
  float64_t sum{0.0};
  for (const float64_t value : rate) {
    sum += value;
  }
  const float64_t mean{sum / static_cast<float64_t>(Size)};

  std::array<float64_t, Size + 1U> theta{};
  for (std::size_t i{0U}; i < Size; ++i) {
    theta[i + 1U] = theta[i] + ((rate[i] - mean) / fs_hz);
  }

  const std::size_t count{(Size + 1U) - (2U * m)};
  float64_t square_sum{0.0};
  for (std::size_t k{0U}; k < count; ++k) {
    const float64_t diff{(theta[k + (2U * m)] - (2.0 * theta[k + m])) + theta[k]};
    square_sum += (diff * diff);
  }
  const float64_t tau{static_cast<float64_t>(m) / fs_hz};
  return std::sqrt(square_sum / (2.0 * static_cast<float64_t>(count))) / tau;
}

// N+K 모델의 최솟값이 바닥값과 같아지는 K.
[[nodiscard]] inline float64_t bias_walk_from_floor(const float64_t noise_density,
                                                    const float64_t floor) {
  return (std::sqrt(3.0) * (floor * floor)) / (2.0 * noise_density);
}

// 연속 시간의 N, K를 샘플 간격 1 / fs_hz의 표준편차로 바꾼다.
[[nodiscard]] inline DiscreteSigmas discrete_sigmas(const float64_t noise_density,
                                                    const float64_t bias_walk,
                                                    const float64_t fs_hz) {
  const float64_t root_fs{std::sqrt(fs_hz)};
  return DiscreteSigmas{noise_density * root_fs, bias_walk / root_fs};
}

}  // namespace imu

int main() {
  std::int32_t status{0};
  try {
    constexpr std::array<imu::float64_t, 9U> nist{892.0, 809.0, 823.0, 798.0, 671.0,
                                                  644.0, 883.0, 903.0, 677.0};
    constexpr std::array<std::size_t, 2U> factors{1U, 2U};
    std::cout << std::fixed << std::setprecision(5);
    for (const std::size_t m : factors) {
      std::cout << "m=" << m << " adev=" << imu::overlapping_adev(nist, 1.0, m) << '\n';
    }

    constexpr imu::float64_t n_gyro{8.04e-5};  // rad/s/sqrt(Hz)
    const imu::float64_t k_gyro{imu::bias_walk_from_floor(n_gyro, 2.80e-5)};
    const imu::DiscreteSigmas sigmas{imu::discrete_sigmas(n_gyro, k_gyro, 199.374)};
    std::cout << std::scientific << std::setprecision(3);
    std::cout << "K=" << k_gyro << " rad/s^2/sqrt(Hz)\n";
    std::cout << "sigma_d=" << sigmas.white << " rad/s\n";
    std::cout << "sigma_bd=" << sigmas.bias_step << " rad/s\n";
  } catch (...) {
    status = 1;
  }
  return status;
}
```

두 프로그램의 출력은 같다.

```text
m=1 adev=91.22945
m=2 adev=85.95287
K=8.445e-06 rad/s^2/sqrt(Hz)
sigma_d=1.135e-03 rad/s
sigma_bd=5.981e-07 rad/s
```

C++ 함수는 배열을 스택에 두므로 짧은 기록용이다. 수백만 샘플이면 `theta`를 정적 저장소에 두거나 파일을 나누어 읽는다.

## 6. 필터 입력

### 6.1 샘플링 주기에 따른 변환

$$N$$과 $$K$$는 샘플링 주기와 관계없이 센서의 특성을 나타내는 값이다. 반면 필터는 샘플 간격 $$\Delta t$$마다 한 번씩 계산하므로, 샘플 하나에 해당하는 표준편차가 필요하다. 변환식은 다음과 같다.

$$
\sigma_d=\frac{N}{\sqrt{\Delta t}},\qquad \sigma_{bd}=K\sqrt{\Delta t}
$$

$$\sigma_d$$는 샘플 하나에 포함된 white noise의 표준편차이고, $$\sigma_{bd}$$는 한 샘플 간격 동안 bias가 변하는 양의 표준편차다. 필터에 따라 입력하는 값이 다르다.

| 필터가 요구하는 값 | 입력 | 예 |
| :---: | :---: | --- |
| 연속 시간의 noise density | $$N$$, $$K$$ | Kalibr |
| 이산 시간의 표준편차 | $$\sigma_d$$, $$\sigma_{bd}$$ | 샘플마다 공분산을 직접 입력하는 EKF |

_표 11. 필터의 입력 형식에 따라 사용하는 값._

두 형식을 혼동하면 오차가 크다. 200 Hz에서 $$\sigma_d$$를 넣을 자리에 $$N$$을 넣으면 white noise가 실제의 $$1/\sqrt{200}$$, 약 14분의 1로 입력된다. 문서에서 단위를 확인하면 구분할 수 있다. 단위에 √Hz가 있으면 연속 시간의 값이다.

4장의 결과를 Kalibr 형식으로 작성하면 다음과 같다. 두 random walk는 모두 최솟값으로 계산한 $$K$$다.

```yaml
accelerometer_noise_density: 1.35e-3   # m/s^2/sqrt(Hz)
accelerometer_random_walk: 1.37e-4     # m/s^3/sqrt(Hz)
gyroscope_noise_density: 8.04e-5       # rad/s/sqrt(Hz)
gyroscope_random_walk: 8.44e-6         # rad/s^2/sqrt(Hz)
update_rate: 200.0                     # Hz
```

### 6.2 배율 조정

정지 기록에는 주행 중에 발생하는 다음 오차가 포함되지 않는다.

- 차량의 진동에 의한 noise
- 온도 변화에 의한 bias 변화
- Scale factor와 축 비정렬에 의한 오차

따라서 Allan 분산으로 구한 값에 배율을 곱해 입력한다. Kalibr 문서는 저가 센서에서 10배 이상이 필요할 수 있다고 설명하고, OpenVINS 문서는 10~20배를 권장한다.

배율은 주행 기록으로 정한다. 필터는 GNSS나 카메라의 측정값이 들어올 때마다 예측값과의 차이(innovation)를 계산하고, 그 차이의 예상 크기도 공분산으로 계산한다. 두 크기를 비교하여 배율을 조정한다.

| Innovation의 실제 크기 | 의미 | 조정 |
| :---: | :---: | :---: |
| 예상 크기보다 계속 큼 | 필터가 IMU의 오차를 작게 예상함 | 배율을 높임 |
| 예상 크기와 비슷함 | 설정이 적절함 | 유지 |
| 예상 크기보다 계속 작음 | 필터가 IMU의 오차를 크게 예상함 | 배율을 낮춤 |

_표 12. Innovation을 이용한 배율 조정._

GNSS나 카메라의 noise 설정이 잘못되어도 innovation의 예상 크기가 달라진다. 그러므로 해당 센서의 설정을 먼저 확인한 뒤 IMU의 배율을 조정한다. 공분산을 입력하는 필터에는 배율의 제곱을 곱한다.

## 7. 데이터시트와의 비교

데이터시트의 값은 정의가 다를 수 있으므로 $$N$$이나 $$K$$로 바로 사용하기 전에 확인해야 한다.

| 데이터시트 항목 | 정의의 차이 | 확인 방법 |
| :---: | --- | --- |
| Noise density | $$N$$과 같은 값을 표기한 제품과, $$\sqrt{2}\,N$$을 표기한 제품이 있다 | RMS noise를 noise density로 나누어 제곱한 값이 출력 주기의 절반과 같으면 $$\sqrt{2}\,N$$이다 |
| Bias instability | 곡선의 최솟값을 표기한 제품과, 이를 0.664로 나눈 $$B$$를 표기한 제품이 있다 | Allan deviation 그래프가 있으면 최솟값을 직접 읽는다 |

_표 13. 데이터시트 값의 정의 차이._

Noise density에 $$\sqrt{2}$$의 차이가 생기는 이유는 noise의 크기를 주파수에 나누어 표기하는 방법이 두 가지이기 때문이다. 양의 주파수와 음의 주파수에 반씩 나누면 $$N$$이 되고, 양의 주파수에 모두 표기하면 $$\sqrt{2}\,N$$이 된다.

BMI160의 데이터시트는 gyro의 noise density를 0.007°/s/√Hz로 표기한다. 단위를 변환하면 1.22×10⁻⁴ rad/s/√Hz로, 4장에서 구한 $$N$$의 1.5배다. 같은 데이터시트의 RMS noise 0.07°/s를 0.007로 나누어 제곱하면 100 Hz이며, 이는 출력 주기 200 Hz의 절반이다. 따라서 이 값은 $$\sqrt{2}\,N$$에 해당하고, $$\sqrt{2}$$로 나눈 8.6×10⁻⁵는 4장의 결과와 8% 이내로 일치한다.

Bias instability는 단위가 rad/s이므로 $$K$$와 다른 값이다. $$K$$의 자리에 그대로 입력하지 않고, 최솟값으로 환산한 뒤 2.3절의 식으로 $$K$$를 계산한다.

단위 변환에는 다음 식을 사용한다.

| 변환 | 식 |
| :---: | :---: |
| ARW [°/√h] | $$60\times N\,[^\circ/\mathrm{s}/\sqrt{\mathrm{Hz}}]$$ |
| VRW [m/s/√h] | $$60\times N\,[\mathrm{m/s^2}/\sqrt{\mathrm{Hz}}]$$ |
| 1 µg/√Hz | $$9.807\times10^{-6}\,\mathrm{m/s^2}/\sqrt{\mathrm{Hz}}$$ |
| 1 °/h | $$4.848\times10^{-6}\,\mathrm{rad/s}$$ |

_표 14. Noise 파라미터의 단위 변환. ARW(angle random walk)와 VRW(velocity random walk)는 각각 gyro와 가속도계의 $$N$$을 달리 부르는 이름이다._

## 정리

- 센서 융합 필터에는 white noise의 크기 $$N$$과 bias가 변하는 정도 $$K$$를 입력한다.
- $$N$$은 Allan deviation 곡선의 기울기 −1/2 직선에서 $$\tau=1$$초의 값으로 구한다.
- $$K$$는 곡선의 최솟값과 $$N$$으로 계산한다. 직선을 연장한 값은 짧은 시간의 bias 변화를 실제보다 작게 예상한다.
- 예열한 뒤 온도가 일정한 상태에서 기록하고, 구하려는 $$\tau$$의 10배 이상을 기록한다.
- 정지 기록으로 구한 값은 초기값이다. 주행 기록의 innovation을 확인하면서 배율을 조정한다.

## 참고 자료

- W. J. Riley, "Handbook of Frequency Stability Analysis," NIST Special Publication 1065, 2008. <https://tf.nist.gov/general/pdf/2220.pdf>
- D. Schubert et al., "The TUM VI Benchmark for Evaluating Visual-Inertial Odometry," IROS 2018. <https://arxiv.org/abs/1804.06120>
- TUM VI 데이터셋과 `imu-static` 기록(CC BY 4.0). <https://cvg.cit.tum.de/data/datasets/visual-inertial-dataset>
- Kalibr wiki, "IMU Noise Model." <https://github.com/ethz-asl/kalibr/wiki/IMU-Noise-Model>
- OpenVINS, "Sensor Calibration." <https://docs.openvins.com/gs-calibration.html>
- allan_variance_ros. <https://github.com/ori-drs/allan_variance_ros>
- Bosch Sensortec, "BMI160 Data sheet," BST-BMI160-DS000-09, Rev. 1.0, 2020. <https://www.bosch-sensortec.com/media/boschsensortec/downloads/datasheets/bst-bmi160-ds000.pdf>

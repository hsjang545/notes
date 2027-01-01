---
title: "GNSS/INS의 single antenna와 dual antenna 선택"
description: "시험 조건에 따라 GNSS 안테나를 1개로 할지 2개로 할지 정하는 기준. 속도와 baseline에 따른 heading 오차, 제조사가 공개한 정지 상태의 heading 오차, 측정점과 대상 위치에 생기는 횡방향 오차."
date: 2026-12-26 19:22:00 +0900
categories: [센서, GNSS·IMU]
tags: [gnss, ins, dual-antenna, heading, baseline, lever-arm, slip-angle, multipath]
series: sensor
series_order: 12
math: true
---

> **이 글의 내용**
>
> - **목적**: GNSS/INS의 single antenna와 dual antenna의 차이와 시험 조건에 맞는 안테나 수를 설명한다.
> - **대상**: GNSS/INS를 차량에 설치해 주행 시험의 기준 데이터를 얻는 사람
> - **다루는 내용**
>   1. **안테나 수의 선택**: 시험 조건별 권장과 이유, 두 방식의 차이
>   2. **Heading 오차**: 속도와 baseline에 따른 오차의 크기
>   3. **횡방향 위치 오차**: 시험에 필요한 heading 정확도 계산
>   4. **설치와 초기화**: 설치 조건과 기록 전 확인
> - **기준 자료**: OxTS RT User Manual(190204), VectorNav VN-300과 u-blox ZED-F9P의 공개 사양
{: .prompt-summary }

GNSS/INS에 두 번째 안테나를 달면 차체가 향하는 방향인 heading을 정지 상태에서도 측정할 수 있다. 위치 정확도는 달라지지 않는다. 안테나 수는 시험에 필요한 heading 정확도와 그때의 주행 상태로 정한다.

## 1. 안테나 수의 선택

**주행 궤적과 속도만 필요하거나 가감속과 선회가 이어지는 일반 주행이면 안테나 1개로 충분하다. 정지, 저속, 긴 정속 직진, 미끄러운 노면에서 정확한 heading이 필요하면 2개를 쓴다.** 안테나 1개로는 속도 벡터의 방향과 IMU로 heading을 추정하므로 이런 조건에서 오차가 커진다.

### 1.1 시험 조건별 권장

표의 course는 속도 벡터의 방향, slip은 course와 heading이 어긋나는 미끄러짐이다. Baseline은 두 안테나 사이의 간격이고, multipath는 건물 등에 반사된 신호가 섞여 들어오는 현상이다.

| 시험 조건 | 선택 | 이유 |
| --- | :---: | --- |
| 주행 궤적과 속도만 필요 | 1개 | 위치 정확도는 같다 |
| 가감속과 선회가 이어지는 일반 주행 | 1개 | 동적 조건에서 사양을 만족한다 |
| 정지 상태에서 시작해 heading이 바로 필요 | 2개 | 움직이지 않고 초기화할 수 있다 |
| 저속·주차 시험 | 2개 | 5 km/h의 course 오차가 1°를 넘는다 |
| 긴 정속 직진 중 먼 대상의 횡위치 평가 | 2개 | 가속도가 없어 heading을 보정할 정보가 적다 |
| 빙판 등 slip이 큰 노면 | 2개 | Course와 heading이 크게 다르다 |
| 건물과 나무가 가까운 곳에서만 시험 | 비교 시험 후 결정 | Dual antenna도 multipath로 오차가 커진다 |
| 지붕에 1 m 간격을 두기 어려움 | 1개를 먼저 검토 | Baseline이 짧으면 오차가 반비례로 커진다 |

_표 1. 시험 조건에 따른 안테나 수._

### 1.2 권장을 다시 따져 볼 경우

- 안테나 1개를 유지할 수도 있다. OxTS는 정차 중에 heading을 고정하는 기능과 slip 보정 기능(2.1)을 쓰면 대부분의 도로 차량에서 single antenna로 충분하다고 설명한다. 저속 차량과 마찰이 낮은 노면은 예외다.
- 안테나 2개로도 부족할 수 있다. 50 m 앞에서 횡위치 10 cm가 필요하면 heading 오차가 0.11° 안이어야 하는데, 1 m baseline의 사양은 0.2~0.4°다(2.2).
- 건물이나 나무 바로 옆에서는 1 m baseline으로 정지했을 때의 heading 오차가 2°(3σ)까지 커진다(2.2). 이런 곳에서만 시험한다면 두 방식을 비교 시험한 뒤 정한다.

### 1.3 항목별 차이

Single antenna는 속도 벡터의 방향(course)과 IMU로 heading을 추정하고, dual antenna는 두 안테나를 잇는 방향으로 heading을 직접 측정한다.

![Single antenna의 course와 heading, dual antenna의 baseline](/assets/img/sensor-12-gnss-dual-antenna/heading-principle.svg){: width="720" }
_그림 1. 위에서 본 두 방식의 개념도. (a) 속도 방향과 차체 방향은 slip angle $$\beta$$만큼 다르다. (b) 안테나 2의 횡방향 오차 $$\sigma_\perp$$가 heading 오차 $$\sigma_\psi$$가 된다. 각도는 실제보다 크게 그렸다._

| 구분 | 항목 | Single antenna | Dual antenna |
| :---: | :---: | --- | :---: |
| 정확도 | 위치 | 같다 | 같다 |
| | Heading 오차를 정하는 것 | 속도에 반비례 | 안테나 간격(baseline)에 반비례 |
| | 공개 사양에 따른 크기 | Course 오차 50 km/h에서 0.11°, 5 km/h에서 1.15° | Baseline 1 m에서 0.2~0.4° |
| 조건 | 정지 상태 | Gyro의 적분에 의존 | 정확도를 유지 |
| | 불리한 조건 | 정지, 저속, 정속 직진, 마찰이 낮은 노면 | 건물과 나무 근처의 multipath |
| 설치 | 초기화 | 가감속과 선회를 섞어 주행 | 움직이지 않고 가능 |
| | 설치 때 측정할 것 | – | 안테나 사이의 거리, INS 축과의 각도 |

_표 2. Single antenna와 dual antenna의 차이. 두 방식 모두 안테나의 위치(lever arm)는 측정한다. 수치의 조건은 2장에 있다._

## 2. Heading 오차

### 2.1 Single antenna

#### 속도에 따른 course 오차

안테나 하나가 주는 것은 위치와 속도다. 속도 벡터의 방향은 차가 나아가는 방향(course)이고, 차체가 향하는 방향(heading)과는 slip angle만큼 다르다. 두 각도는 진북을 기준으로 시계 방향을 양수로 맞춘 뒤 비교한다. ISO 8855의 yaw는 위에서 볼 때 반시계 방향이 양수라서 부호가 반대다.

속도의 진행 방향에 수직인 성분에 $$\sigma_v$$의 오차가 있으면 course의 오차는 다음과 같다. 단위는 rad이다.

$$
\sigma_{\mathrm{course}} \approx \frac{\sigma_v}{v}
$$

OxTS의 RT 시리즈(v2) 매뉴얼은 속도 정확도를 모델에 따라 0.05~0.1 km/h(RMS)로 적는다. 표 3은 0.1 km/h를 넣은 결과다.

| 속도 | Course 오차 |
| :---: | :---: |
| 100 km/h | 0.06° |
| 50 km/h | 0.11° |
| 20 km/h | 0.29° |
| 5 km/h | 1.15° |
| 2 km/h | 2.86° |

_표 3. 속도에 따른 course 오차. 사양값을 식에 넣은 계산값이다._

같은 매뉴얼은 50 km/h의 track 정확도를 모델에 따라 0.07~0.15°(1σ)로 적는다.

#### INS의 보완

INS는 여기에 IMU를 더해 heading을 구한다. 차가 가속하거나 선회하면 IMU가 측정한 가속도와 GNSS의 속도 변화를 비교할 수 있고, 두 방향의 차이에서 heading 오차가 드러난다. 정지해 있거나 일정한 속도로 직진하면 비교할 가속도가 없어 gyro의 적분에 의존한다. OxTS 매뉴얼은 single antenna의 heading 사양이 동적 조건에서만 나오고, 고속도로 주행처럼 움직임이 적으면 나빠진다고 적는다. VectorNav도 충분한 움직임을 조건으로 단다.

OxTS에는 정차 중에 heading을 고정하는 기능(Heading lock)과, 옆으로 미끄러지지 않는 바퀴의 위치로 heading을 보정하는 기능(Advanced slip)이 있다. 같은 매뉴얼은 저속 차량에서 single antenna의 heading 정확도가 떨어질 수 있다고 적고, 빙판처럼 마찰이 낮은 노면에서는 dual antenna를 권한다.

### 2.2 Dual antenna

#### Baseline에 따른 오차

두 안테나의 carrier phase를 비교하면 안테나 사이의 상대 위치 벡터를 mm 단위로 구할 수 있다. 이 벡터(baseline)의 방향이 heading이 된다. 상대 위치의 횡방향 오차가 $$\sigma_\perp$$이고 baseline 길이가 $$L$$이면 다음과 같다.

$$
\sigma_\psi \approx \frac{\sigma_\perp}{L}
$$

OxTS 매뉴얼은 heading이 정확하려면 상대 위치를 약 3 mm로 측정해야 한다고 적는다. Baseline 1 m를 식에 넣으면 0.003 rad, 즉 0.17°로 사양값 0.2°(1σ)와 비슷하다. 길이를 두 배로 하면 오차는 절반이 된다.

그림 2는 이 사양을 2.1의 course 오차와 비교한 것이다. Dual antenna의 오차는 baseline이 1 m이면 약 29 km/h, 2 m이면 약 57 km/h보다 느릴 때 course 오차보다 작다. Single antenna의 INS는 IMU로도 heading을 보정하므로, 실제 heading 오차는 course 오차와 다르다.

![속도에 따른 course 오차와 dual antenna의 heading 오차](/assets/img/sensor-12-gnss-dual-antenna/error-vs-speed.svg){: width="720" }
_그림 2. 속도에 따른 방향 오차. OxTS 매뉴얼의 속도 정확도 0.1 km/h와 heading 정확도 0.2°(baseline 1 m)를 식에 넣은 계산값이며 실측이 아니다._

| 제품 | Heading 정확도 | 조건 |
| :---: | :---: | --- |
| OxTS RT 시리즈 v2 | 0.2°(1σ) | Baseline 1 m, 하늘이 트인 곳 |
| VectorNav VN-300 | 0.3°(RMS) | Baseline 1 m, GNSS compass |
| u-blox ZED-F9P moving base | 0.4°(통계 기준 표기 없음) | 같은 표의 baseline 정확도는 1 m, 접지판이 좋은 patch 안테나 조건 |

_표 4. Dual antenna의 heading 정확도. 출처: OxTS RT User Manual(190204), VectorNav VN-300 제품 페이지, ZED-F9P-04B 데이터시트._

#### 주변 환경의 영향

이 정확도는 정지 상태에서도 유지되지만 주변의 반사 신호가 있으면 나빠진다. OxTS는 1 m baseline으로 정지했을 때의 전형적인 오차를 환경별로 제시한다.

| 환경 | Heading 오차(3σ) |
| :---: | :---: |
| 하늘이 완전히 트인 곳 | 0.6° |
| 나무와 건물 근처 | 1° |
| 나무와 건물 바로 옆 | 2° |

_표 5. 정지 상태의 heading 오차, baseline 1 m. 출처: OxTS RT User Manual(190204) Table 28._

나무와 건물 바로 옆에서는 트인 곳보다 오차가 세 배 넘게 커진다. 같은 매뉴얼은 baseline을 2 m로 하면 이 값들을 절반으로 줄일 수 있다고 적는다. 건물 옆에 세워 둔 차에서 측정한 heading 오차는 사양보다 클 수 있다.

## 3. 횡방향 위치 오차

### 3.1 거리에 따른 크기

거리 $$d$$만큼 떨어진 점의 횡방향 위치는 heading 오차 $$\Delta\psi$$ 때문에 다음만큼 어긋난다.

$$
e_\perp = d\,\sin\Delta\psi
$$

| 거리 | 0.1° | 0.2° | 0.4° | 1° |
| :---: | :---: | :---: | :---: | :---: |
| 2 m(INS에서 범퍼까지) | 0.3 cm | 0.7 cm | 1.4 cm | 3.5 cm |
| 30 m | 5.2 cm | 10.5 cm | 20.9 cm | 52.4 cm |
| 50 m | 8.7 cm | 17.5 cm | 34.9 cm | 87.3 cm |
| 100 m | 17.5 cm | 34.9 cm | 69.8 cm | 174.5 cm |

_표 6. 거리와 heading 오차에 따른 횡방향 오차. 식으로 계산한 값이다._

자차의 측정점은 lever arm이 수 m이므로 1°가 틀려도 몇 cm다. 반면 50 m 앞 물체의 위치를 자차 좌표로 나타내면 0.2°만으로 17.5 cm가 어긋난다. 카메라나 레이더의 횡위치를 평가할 때는 이 오차가 기준 데이터에 들어간다.

상대 차량에도 GNSS/INS를 달았다면 두 차의 위치는 각각 RTK로 정확하다. 그래도 상대 위치를 자차의 종방향과 횡방향으로 나눌 때 자차 heading을 쓰므로 같은 오차가 들어간다. 두 차의 직선거리에는 거의 영향이 없다.

### 3.2 필요한 heading 정확도

필요한 heading 정확도는 3.1의 식으로 역산한다. 50 m에서 횡위치 10 cm가 필요하면 0.11°다. 2.2에 든 제품들의 1 m baseline으로는 부족하고, OxTS 사양을 적용하면 baseline이 약 1.75 m 이상이어야 한다. 같은 매뉴얼은 0.1°(RMS)에 2 m가 필요하다고 적는다.

### 3.3 계산 코드

속도와 baseline에 따른 heading 오차를 구하고, 거리별 횡방향 오차로 바꾼다. 입력은 OxTS 매뉴얼의 속도 정확도 0.1 km/h(RMS)와 baseline 1 m당 0.2°(1σ)다.

```python
import math

SPEED_SIGMA_KMH = 0.1  # 속도 정확도 [km/h]
HEADING_PER_METER = 0.2  # baseline 1 m일 때의 heading 오차 [deg]
DISTANCES = (30.0, 50.0, 100.0)  # 대상까지의 거리 [m]


def course_error(speed_kmh: float) -> float:
    return math.degrees(SPEED_SIGMA_KMH / speed_kmh)


def baseline_error(length_m: float) -> float:
    return HEADING_PER_METER / length_m


def print_row(label: str, error_deg: float) -> None:
    offsets = (100.0 * d * math.sin(math.radians(error_deg)) for d in DISTANCES)
    print(f"{label}: {error_deg:.2f} deg ->" + "".join(f" {e:6.1f}" for e in offsets) + " cm")


for speed in (5.0, 20.0, 50.0, 100.0):
    print_row(f"speed    {speed:5.1f} km/h", course_error(speed))
for length in (1.0, 2.0):
    print_row(f"baseline {length:5.1f} m   ", baseline_error(length))

required = math.degrees(math.asin(0.10 / 50.0))  # 50 m에서 10 cm
print(f"required: {required:.3f} deg, baseline {HEADING_PER_METER / required:.2f} m")
```

```cpp
#include <array>
#include <cmath>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <string_view>

namespace {

using float64_t = double;
static_assert(std::numeric_limits<float64_t>::is_iec559 && (sizeof(float64_t) == 8U),
              "float64_t must be 64-bit");

constexpr float64_t kDegPerRad{180.0 / 3.14159265358979323846};
constexpr float64_t kSpeedSigmaKmh{0.1};    // 속도 정확도 [km/h]
constexpr float64_t kHeadingPerMeter{0.2};  // baseline 1 m일 때의 heading 오차 [deg]
constexpr std::array<float64_t, 3U> kDistances{30.0, 50.0, 100.0};  // 대상까지의 거리 [m]

[[nodiscard]] constexpr float64_t course_error(float64_t speed_kmh) {
  return (kSpeedSigmaKmh / speed_kmh) * kDegPerRad;
}

[[nodiscard]] constexpr float64_t baseline_error(float64_t length_m) {
  return kHeadingPerMeter / length_m;
}

void print_row(std::string_view name, float64_t value, std::string_view unit,
               float64_t error_deg) {
  std::cout << name << std::setprecision(1) << std::setw(5) << value << unit << ": "
            << std::setprecision(2) << error_deg << " deg ->" << std::setprecision(1);
  for (const float64_t distance : kDistances) {
    const float64_t offset_cm{100.0 * distance * std::sin(error_deg / kDegPerRad)};
    std::cout << ' ' << std::setw(6) << offset_cm;
  }
  std::cout << " cm\n";
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    constexpr std::array<float64_t, 4U> speeds{5.0, 20.0, 50.0, 100.0};
    constexpr std::array<float64_t, 2U> lengths{1.0, 2.0};
    std::cout << std::fixed;
    for (const float64_t speed : speeds) {
      print_row("speed    ", speed, " km/h", course_error(speed));
    }
    for (const float64_t length : lengths) {
      print_row("baseline ", length, " m   ", baseline_error(length));
    }
    const float64_t required{std::asin(0.10 / 50.0) * kDegPerRad};  // 50 m에서 10 cm
    std::cout << "required: " << std::setprecision(3) << required << " deg, baseline "
              << std::setprecision(2) << (kHeadingPerMeter / required) << " m\n";
  } catch (...) {
    status = 1;
  }
  return status;
}
```

```text
speed      5.0 km/h: 1.15 deg ->   60.0  100.0  200.0 cm
speed     20.0 km/h: 0.29 deg ->   15.0   25.0   50.0 cm
speed     50.0 km/h: 0.11 deg ->    6.0   10.0   20.0 cm
speed    100.0 km/h: 0.06 deg ->    3.0    5.0   10.0 cm
baseline   1.0 m   : 0.20 deg ->   10.5   17.5   34.9 cm
baseline   2.0 m   : 0.10 deg ->    5.2    8.7   17.5 cm
required: 0.115 deg, baseline 1.75 m
```

각 줄은 heading 오차와 30 m, 50 m, 100 m에서의 횡방향 오차다. 사양값을 식에 넣은 계산 결과이고 측정값이 아니다. 속도의 줄은 course 자체의 오차이며, 가감속과 선회로 IMU가 보정된 INS의 heading 오차는 이보다 작을 수 있다. 쓰는 제품의 사양으로 `SPEED_SIGMA_KMH`와 `HEADING_PER_METER`를 바꾸면 같은 비교를 할 수 있다.

## 4. 설치와 초기화

### 4.1 Dual antenna 설치

다음은 OxTS 매뉴얼에서 다른 제품에도 참고할 만한 조건을 뽑은 것이다. 한계값은 쓰는 제품의 매뉴얼을 따른다.

- Baseline은 구조물이 단단히 받쳐 주는 범위에서 길게 둔다. OxTS의 권장 최대는 5 m다. 온도로 구조물이 늘거나 휘는 양도 오차가 된다.
- 같은 안테나를 금속 지붕 위에 둔다. 금속이 아닌 지붕이라면 그에 맞는 안테나가 필요하다. Roof bar와 다른 센서는 신호를 반사하므로 멀리 둔다.
- 안테나 사이의 거리는 5 mm, 가능하면 3 mm 안으로 측정한다.
- 두 안테나를 잇는 방향과 INS 축의 각도를 입력한다. 3° 안으로 알아야 한다. 이보다 크게 틀리면 정수를 잘못 풀 수 있다. 틀린 해로 필터가 각도를 갱신하면 그 뒤에도 계속 잘못 푼다.
- 입력한 각도는 초깃값일 뿐이다. 정지, 출발, 선회가 섞인 warm-up 주행으로 필터가 각도를 다시 추정하게 한다. 장비를 옮기지 않는다면 추정된 값을 설정에 저장한다.
- INS와 안테나를 함께 단단히 고정한다. 둘 사이의 각도가 바뀌면 그만큼 heading이 틀어진다.

### 4.2 초기화 확인

Single antenna를 쓴다면 시험 직전에 가감속과 선회를 섞어 주행하고, INS가 출력하는 heading 정확도 추정값이 목표 안에 들어온 뒤 기록을 시작한다. 정차 시간이 길었다면 다시 주행한다.

Dual antenna는 정지한 채로 초기화할 수 있다. OxTS는 정지 초기화의 신뢰도를 하늘이 트인 곳에서 99%로 적고, multipath가 심하면 낮아진다고 설명한다. 초기화 뒤에는 짧게 직진해 heading과 course를 비교한다. 직진 중에 둘이 일정한 각도로 벌어져 있으면 안테나 각도나 장착각이 틀렸거나 정수를 잘못 푼 것이다.

위치의 RTK 상태와 heading의 상태는 따로 확인한다. 위치가 RTK fixed여도 두 안테나 사이의 정수는 풀리지 않았을 수 있다. 위치의 측위 상태를 기록하는 방법은 [GNSS 측위 단계별 정확도와 RTK 구성]({% post_url 2026-12-26-sensor-08-gnss-rtk %})에서 다룬다. 장비별 설정과 상태 출력은 제조사 문서를 따른다.

## 정리

- 안테나를 하나 더 달아도 위치 정확도는 같다. 정지와 저속, 정속 직진, 미끄러운 노면에서 heading이 좋아진다.
- Course의 오차는 속도에 반비례한다. 속도 정확도 0.1 km/h이면 50 km/h에서 0.11°, 5 km/h에서 1.15°다.
- Dual antenna의 오차는 baseline에 반비례한다. OxTS와 VectorNav의 사양은 1 m에서 0.2~0.3°이고 건물 옆에서는 더 커진다.
- 필요한 heading 정확도는 대상까지의 거리와 허용 횡위치 오차로 계산한다. 50 m에서 10 cm이면 0.11°다.

## 참고 자료

- OxTS, RT User Manual, Revision 190204. <https://www.oxts.com/software/navsuite/documentation/manuals/RTv2_manual.pdf>
- VectorNav, "VN-300 Dual GNSS/INS." <https://www.vectornav.com/products/detail/vn-300>
- u-blox, ZED-F9P-04B Data sheet, UBX-21044850 R05. <https://content.u-blox.com/sites/default/files/ZED-F9P-04B_DataSheet_UBX-21044850.pdf>

---
title: "차량 내부 통신 CAN, CAN FD, SOME/IP, DDS, Zenoh의 비교"
description: "CAN, CAN FD, SOME/IP, DDS, Zenoh의 특징과 장단점, 상대를 찾는 방법, 재전송과 보안, 메시지 크기와 선로 사용률, 논문의 지연·손실 측정."
date: 2026-12-26 17:30:00 +0900
categories: [통신, 차량용 통신]
group: 내부 네트워크
tags: [can, can-fd, some-ip, dds, zenoh, sdv, automotive-ethernet, middleware]
series: comm
series_order: 13
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: CAN, CAN FD, SOME/IP, DDS, Zenoh의 차이와 장단점을 설명한다.
> - **대상**: 차량 내부 통신을 처음 접하거나, 여러 방식을 비교하려는 사람
> - **다루는 내용**
>   1. **특징과 장단점**: 방식별 특징, 장점과 단점, 주로 쓰는 곳
>   2. **동작 방식의 차이**: 프로토콜 구조, CAN과 CAN FD, 연결, 데이터, 신뢰성과 보안
>   3. **메시지 크기**: 8바이트를 보낼 때의 크기와 선로 사용률
>   4. **측정 결과**: Fast DDS, Zenoh, vSomeIP의 지연과 손실
>   5. **함께 쓰는 구성**: 한 차량에서 구간별로 나눈 예
> - **기준 자료**: ISO 11898-1, AUTOSAR SOME/IP R25-11, Fast DDS 2.6, Cyclone DDS 0.10, Zenoh 1.10.2와 2025년 비교 논문
{: .prompt-summary }

## 1. 특징과 장단점

### 1.1 특징

**CAN과 CAN FD는 여러 제어기가 한 버스를 나눠 쓰는 통신이고, SOME/IP, DDS, Zenoh는 주로 이더넷 위에서 동작하는 소프트웨어다.** Zonal 구조에서 버스와 이더넷이 쓰이는 위치는 [SDV와 AIDV의 정의와 E/E 구조]({% post_url 2026-12-26-sdv-01-sdv-aidv-ee-architecture %})에 정리했다.

| 항목 | CAN | CAN FD | SOME/IP | DDS | Zenoh |
| :---: | :---: | :---: | :---: | :---: | :---: |
| 종류 | 버스 | 버스 | Middleware | Middleware | Middleware |
| 선로 | CAN 버스 | CAN 버스 | 이더넷 | 이더넷 | 이더넷, serial 등 |
| 최대 속도 | 1 Mbit/s | 데이터 구간 5~8 Mbit/s | 이더넷 속도 | 이더넷 속도 | 선로 속도 |
| Frame 데이터 | 8바이트 | 64바이트 | – | – | – |
| 통신 방식 | Broadcast | Broadcast | 서비스 | 발행·구독 | 발행·구독, query |
| 데이터 구분 | ID | ID | Service ID | Topic | Key |
| 규격 | ISO 11898 | ISO 11898 | AUTOSAR | OMG | Eclipse |

_표 1. 방식별 특징. CAN FD의 최대 속도는 transceiver와 배선에 따라 다르다._

### 1.2 장점과 단점

| 방식 | 장점 | 단점 |
| :---: | --- | --- |
| CAN | 부품과 시험 도구가 많음 | 한 frame에 8바이트 |
| | ID로 우선순위가 정해짐 | 최대 1 Mbit/s |
| | Controller가 오류를 검출하고 자동으로 다시 전송 | 인증과 암호화가 없음 |
| CAN FD | 한 frame에 64바이트 | CAN 전용 제어기와 같은 버스에 쓸 수 없음 |
| | 데이터 구간의 속도를 높임 | 빠를수록 배선과 종단의 영향이 큼 |
| | CAN의 ID와 우선순위를 그대로 사용 | 카메라, 라이다 데이터에는 용량이 부족 |
| SOME/IP | AUTOSAR 제어기에서 표준으로 지원 | 서비스 인터페이스를 미리 설계해야 함 |
| | 요청·응답과 event를 함께 정의 | UDP에서는 재전송이 없음 |
| | 헤더가 16바이트로 작음 | 규격에 topic별 QoS가 없음 |
| DDS | Topic마다 QoS를 지정 | 설정 항목이 많음 |
| | Broker 없이 상대를 자동으로 찾음 | 노드가 많으면 discovery 통신이 늘어남 |
| | ROS 2의 기본 통신 | 작은 메시지에 비해 헤더가 큼 |
| Zenoh | MCU부터 클라우드까지 같은 프로토콜 | 데이터 타입을 정하지 않음 |
| | Router로 서로 다른 네트워크를 연결 | Router를 쓰면 router의 고장에 대비해야 함 |
| | 헤더가 작음 | AUTOSAR 규격에 없음 |

_표 2. 방식별 장점과 단점._

### 1.3 주로 쓰는 곳

| 용도 | 방식 | 이유 |
| :---: | :---: | :---: |
| 구동, 제동 신호 | CAN, CAN FD | ID에 따른 우선순위 |
| 차체 신호 | CAN | 단순한 구조와 낮은 비용 |
| ECU 소프트웨어 쓰기 | CAN FD | 64바이트 frame |
| AUTOSAR 서비스 | SOME/IP | 표준 인터페이스 |
| 센서, 인지 데이터 | DDS | Topic별 QoS |
| ROS 2 노드 | DDS | 기본 통신 |
| MCU와 컴퓨터 | Zenoh | MCU용 zenoh-pico |
| 차량과 클라우드 | Zenoh | Router의 중계 |

_표 3. 용도별로 주로 쓰는 방식._

진단에는 진단 절차가 정해진 UDS와 DoIP를 쓴다.

## 2. 동작 방식의 차이

### 2.1 프로토콜 구조

CAN과 CAN FD의 규격은 전기 신호와 frame을 정한다. 신호의 이름과 단위는 DBC로 따로 정의한다. SOME/IP, DDS, Zenoh는 이더넷과 IP를 공통으로 사용하고 그 위의 메시지 형식과 통신 절차가 서로 다르다.

![CAN, CAN FD, SOME/IP, DDS, Zenoh의 프로토콜 구조](/assets/img/comm-13-in-vehicle-protocols/protocol-stack.svg){: width="820" }
_그림 1. 방식별 프로토콜 구조. DDS는 shared memory, Zenoh는 serial로도 전송할 수 있다._

### 2.2 CAN과 CAN FD

CAN FD는 우선순위를 정하는 중재 구간은 CAN과 같은 속도로 보내고, 데이터 구간만 빠르게 보낸다.

| 항목 | CAN | CAN FD |
| :---: | :---: | :---: |
| 최대 데이터 | 8바이트 | 64바이트 |
| 중재 구간 속도 | 최대 1 Mbit/s | 최대 1 Mbit/s |
| 데이터 구간 속도 | 중재 구간과 같음 | 더 빠르게 설정 가능 |
| CRC | 15비트 | 17비트 또는 21비트 |
| Remote frame | 있음 | 없음 |
| ID | 11비트, 29비트 | 11비트, 29비트 |

_표 4. CAN과 CAN FD의 차이._

CAN FD controller는 CAN frame도 받지만, CAN 전용 controller는 CAN FD frame을 오류로 처리한다. CAN frame의 구조와 중재, 오류 처리는 [CAN의 frame 구조와 동작 원리]({% post_url 2026-12-26-comm-15-can-frame %}), CAN FD의 frame과 전송 시간은 [CAN FD의 frame 구조와 전송 속도]({% post_url 2026-12-26-comm-16-can-fd %})에 정리했다.

### 2.3 연결과 전송

| 항목 | CAN, CAN FD | SOME/IP | DDS | Zenoh |
| :---: | :---: | :---: | :---: | :---: |
| 전송 | CAN 버스 | UDP, TCP | UDP, TCP, shared memory | TCP, UDP, TLS, QUIC 등 |
| 상대를 찾는 방법 | 없음 | SOME/IP-SD | Discovery | Scouting, 주소 지정 |
| 다른 네트워크 연결 | Gateway | Gateway | Routing service | Router |

_표 5. 연결과 전송의 차이._

상대와 연결되는 조건도 방식마다 다르다.

- **CAN, CAN FD**: 수신 노드는 ID와 비트레이트만 알면 된다. 상대가 켜졌는지는 메시지의 주기로 판단한다.
- **SOME/IP**: Event는 구독한 뒤에 온다. SD의 Offer, Subscribe, Ack가 차례로 오가야 한다 ([SOME/IP의 메시지와 서비스 탐색]({% post_url 2026-12-26-comm-17-someip %})).
- **DDS**: Topic 이름과 타입, QoS가 모두 맞아야 연결된다 ([DDS와 RTPS의 구조]({% post_url 2026-12-26-comm-18-dds-rtps %})).
- **Zenoh**: 연결할 router나 peer가 있어야 한다. QoS가 맞지 않아 연결되지 않는 DDS의 규칙은 없고, 타입이 달라도 payload는 그대로 도착한다 ([Zenoh의 구조와 통신 절차]({% post_url 2026-12-26-comm-19-zenoh %})). MCU용 구현은 [zenoh-pico를 이용한 MCU의 Zenoh 통신]({% post_url 2026-12-26-comm-12-zenoh-pico %})에서 다룬다.

### 2.4 데이터

| 항목 | CAN, CAN FD | SOME/IP | DDS | Zenoh |
| :---: | :---: | :---: | :---: | :---: |
| 타입 정의 | DBC | ARXML | IDL | 없음 |
| 큰 데이터 | ISO-TP로 분할 | TCP, SOME/IP-TP | RTPS가 분할 | 구현이 분할 |
| 공개 구현 | SocketCAN | vSomeIP | Fast DDS, Cyclone DDS | Zenoh, zenoh-pico |

_표 6. 데이터 정의와 구현. ROS 2는 `.msg` 파일로 DDS의 타입을 만든다._

### 2.5 신뢰성과 보안

| 항목 | CAN, CAN FD | SOME/IP | DDS | Zenoh |
| :---: | :---: | :---: | :---: | :---: |
| 재전송 | Controller | TCP | RELIABLE QoS | TCP 등 |
| 우선순위 | ID | 네트워크 설정 | QoS, 네트워크 설정 | 메시지별 priority |
| 인증, 암호화 | SecOC | TLS, IPsec, SecOC | DDS Security | TLS, 접근 제어 |

_표 7. 신뢰성과 보안의 차이. SecOC는 AUTOSAR의 메시지 인증으로, 암호화는 하지 않는다._

CAN은 ID가 작은 frame을 먼저 보낸다. 이더넷을 쓰는 방식은 switch의 VLAN 우선순위(PCP)나 TSN 설정까지 맞춰야 선로에서 우선순위가 지켜진다.

## 3. 메시지 크기

### 3.1 측정과 계산

8바이트 신호 하나를 보낼 때의 크기를 비교했다. DDS와 Zenoh는 `strace`로 송신 함수에 전달된 크기를 측정했고, CAN, CAN FD, SOME/IP는 규격의 필드 길이로 계산했다. 측정 환경은 Ubuntu 22.04.5(WSL2, kernel 6.6.87.2, x86-64), ROS 2 Humble, Fast DDS 2.6.11, Cyclone DDS 0.10.5다.

| 방식 | IP 위의 데이터 | Ethernet frame | 구한 방법 |
| :---: | :---: | :---: | :---: |
| CAN(표준 ID) | – | 111비트(CAN frame) | 계산. Bit stuffing 제외 |
| CAN FD(표준 ID) | – | 126비트(CAN FD frame) | 계산. 중재 구간 30비트, 데이터 구간 96비트 |
| SOME/IP, UDP | 24 B | 70 B | 계산. 헤더 16 B |
| Zenoh, TCP | 16 B | 86 B | zenoh-pico 1.10.2 측정 |
| DDS, Cyclone DDS | 68 B | 114 B | `std_msgs/Int64`, BEST_EFFORT 측정 |
| DDS, Fast DDS | 84 B | 130 B | `std_msgs/Int64`, BEST_EFFORT 측정 |

_표 8. 8바이트를 한 번 보낼 때의 크기. CAN과 CAN FD는 frame 간격 3비트를 포함하고, 데이터에 따라 달라지는 stuff bit는 제외했다. Ethernet frame은 헤더 14 B와 FCS 4 B, IP 20 B, UDP 8 B 또는 TCP 32 B(timestamp option 포함)를 더한 값이다. DDS의 discovery, heartbeat와 TCP의 ACK는 들어 있지 않다._

RTPS 메시지에는 보낸 참여자의 ID, 원본 시각, writer ID, 순번이 들어간다. Zenoh는 연결할 때 이름을 번호로 등록해 두고 데이터에는 번호만 넣어 헤더가 작다.

### 3.2 선로 사용률

신호 하나를 $$f$$ Hz로 보낼 때 선로 사용률 $$U$$는 frame 하나가 선로를 차지하는 시간 $$T$$로 구한다.

$$
U = T f, \qquad T = \sum_i \frac{B_i}{R_i}
$$

$$B_i$$는 구간별 비트 수, $$R_i$$는 그 구간의 비트레이트다. CAN FD는 중재 구간과 데이터 구간을 나눠 더하고, 이더넷은 preamble 8바이트와 frame 간격 12바이트를 더한다. 8바이트 신호 50개를 100 Hz로 보내는 경우를 계산한다. CAN FD는 신호를 하나씩 보낼 때와 64바이트 frame 7개로 묶을 때를 비교한다.

```python
RATE = 100.0  # 주기 [Hz]
CAN = 111 / 500e3
FD_8 = 30 / 500e3 + 96 / 2e6     # 중재 500 kbit/s, 데이터 2 Mbit/s
FD_64 = 30 / 500e3 + 549 / 2e6
ETH = 8 / 100e6                  # 100 Mbit/s에서 1바이트의 시간 [s]
LINKS = [  # 이름, frame 하나의 시간 [s], frame 수
    ("CAN", CAN, 50),
    ("CAN FD, 8 B", FD_8, 50),
    ("CAN FD, 64 B", FD_64, 7),
    ("SOME/IP", (70 + 20) * ETH, 50),
    ("Zenoh", (86 + 20) * ETH, 50),
    ("Cyclone DDS", (114 + 20) * ETH, 50),
    ("Fast DDS", (130 + 20) * ETH, 50),
]
for name, seconds, frames in LINKS:
    print(f"{name}: {100 * seconds * RATE * frames:.2f} %")
```

{% raw %}
```cpp
#include <array>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <string_view>

namespace {

using float64_t = double;
static_assert(std::numeric_limits<float64_t>::is_iec559 && (sizeof(float64_t) == 8U), "float64_t must be 64-bit");

struct Link {
  std::string_view name;
  float64_t seconds;  // frame 하나가 선로를 차지하는 시간 [s]
  float64_t frames;   // 한 주기에 보내는 frame 수
};

constexpr float64_t kRate{100.0};                  // [Hz]
constexpr float64_t kNominal{500.0e3};             // CAN, CAN FD 중재 구간 [bit/s]
constexpr float64_t kData{2.0e6};                  // CAN FD 데이터 구간 [bit/s]
constexpr float64_t kEthernetByte{8.0 / 100.0e6};  // 100 Mbit/s에서 1바이트의 시간 [s]
constexpr float64_t kEthernetGap{20.0};            // preamble과 frame 간격 [byte]

constexpr std::array<Link, 7U> kLinks{{
    {"CAN", 111.0 / kNominal, 50.0},
    {"CAN FD, 8 B", (30.0 / kNominal) + (96.0 / kData), 50.0},
    {"CAN FD, 64 B", (30.0 / kNominal) + (549.0 / kData), 7.0},
    {"SOME/IP", (70.0 + kEthernetGap) * kEthernetByte, 50.0},
    {"Zenoh", (86.0 + kEthernetGap) * kEthernetByte, 50.0},
    {"Cyclone DDS", (114.0 + kEthernetGap) * kEthernetByte, 50.0},
    {"Fast DDS", (130.0 + kEthernetGap) * kEthernetByte, 50.0},
}};

[[nodiscard]] constexpr float64_t load_percent(const Link& link) {
  return 100.0 * link.seconds * kRate * link.frames;
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    std::cout << std::fixed << std::setprecision(2);
    for (const Link& link : kLinks) {
      std::cout << link.name << ": " << load_percent(link) << " %\n";
    }
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

```text
CAN: 111.00 %
CAN FD, 8 B: 54.00 %
CAN FD, 64 B: 23.42 %
SOME/IP: 3.60 %
Zenoh: 4.24 %
Cyclone DDS: 5.36 %
Fast DDS: 6.00 %
```

500 kbit/s CAN 하나로는 이 신호를 모두 보낼 수 없다. CAN FD는 데이터 구간이 빨라 절반으로 줄고, 신호를 묶으면 다시 절반 이하가 된다. 이더넷에서도 여러 신호를 한 메시지에 묶으면 헤더의 비중이 줄어든다.

## 4. 측정 결과

Klüner 등(2025)은 Fast DDS, Zenoh, vSomeIP를 같은 조건에서 비교했다. Intel NUC(i5-7260U) 네 대를 1 Gbit/s switch로 연결하고 PTP로 시각을 맞췄다. CAN과 CAN FD는 비교 대상에 없다.

### 4.1 지연과 시작 시간

아래는 publisher 하나와 subscriber 하나를 사용한 결과다.

| 항목 | 조건 | Fast DDS | Zenoh | vSomeIP |
| :---: | :---: | :---: | :---: | :---: |
| 1 kB, 200 Hz(IMU) | 컴퓨터 두 대, 평균 | 0.487 ms | 3.170 ms | 7.817 ms |
| 4 MB, 50 Hz(카메라) | 컴퓨터 두 대, 중앙값 | 35.3 ms | 38.5 ms | 56.2 ms |
| | 컴퓨터 한 대, 중앙값 | 1.7 ms | 3.8 ms | 23.0 ms |
| 첫 메시지까지 걸린 시간 | 컴퓨터 두 대 | 51.6 ms | 11.6 ms | 98.4 ms |

_표 9. 전송 지연과 시작 시간. 출처: Klüner et al., 2025, Finding 1~3, 6._

4 MB를 1 Gbit/s로 보내는 데만 32 ms가 걸리므로, 두 대 사이의 카메라 결과는 대부분 선로의 전송 시간이다. 또 4 MB를 50 Hz로 보내면 1.6 Gbit/s로 선로 용량을 넘는다. 따라서 이 조건의 값에는 선로에서 기다린 시간이 들어 있다.

### 4.2 메시지 손실

보내는 쪽이나 받는 쪽이 여럿인 구성에서는 결과가 달랐다.

| 구성(publisher-subscriber) | Fast DDS | Zenoh | vSomeIP |
| :---: | --- | :---: | :---: |
| 3-1 | 4 MB 메시지를 모두 잃음 | 모두 도착 | Reliable에서도 손실 |
| 2-2 | Best effort만 4 MB 전송 성공. Reliable은 전체의 약 절반 손실 | 모두 도착 | 약 4분의 1 손실 |
| 1-1, 1-3 | 손실 없음 | 손실 없음 | 손실 없음 |

_표 10. 메시지 손실. 출처: Klüner et al., 2025, Finding 7, 8. Fast DDS는 기본 설정._

저자들은 Zenoh가 TCP를 쓰는 점을 이유로 들었고, Fast DDS는 메시지의 크기나 주기를 줄이면 전송된다고 적었다. DDS는 fragment 크기와 버퍼 설정으로도 결과가 달라진다 ([ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})).

### 4.3 자원 사용

같은 시험에서 메모리는 Fast DDS(best effort)가 가장 적었다. Zenoh는 374.4 MB, vSomeIP는 245.6 MB를 더 썼다. 시험한 Zenoh는 PC용 구현이므로 MCU용 zenoh-pico의 메모리 사용량과는 관계가 없다.

## 5. 함께 쓰는 구성

한 차량에서 구간별로 다른 방식을 쓰고, 그 사이를 gateway로 연결한다.

```mermaid
flowchart LR
  E1["구동·제동 ECU"] <-->|CAN FD| G["Zone 제어기<br/>또는 gateway"]
  E2["AUTOSAR ECU"] <-->|SOME/IP| H["중앙 컴퓨터"]
  G <-->|"Zenoh 또는 SOME/IP"| H
  H <-->|"DDS (ROS 2)"| P["센서·인지 컴퓨터"]
  H <-->|"Zenoh, TLS"| CL["클라우드"]
```
_그림 2. 구간별로 다른 방식을 쓴 구성의 예._

Eclipse uProtocol처럼 주소와 메시지 형식을 하나로 정하고 아래의 전송을 SOME/IP, MQTT, Zenoh 중에서 고르게 하는 규격도 있다. AUTOSAR Adaptive의 통신 API도 SOME/IP와 DDS를 연결 방식으로 정의한다.

ROS 2에서는 Kilted부터 `rmw_zenoh_cpp`가 Tier 1이다. ROS 2 노드의 코드를 바꾸지 않고 `RMW_IMPLEMENTATION`으로 DDS 대신 Zenoh를 고를 수 있다. 기본 설정에서는 노드들이 서로를 찾을 때 Zenoh router가 필요하다.

## 정리

- CAN과 CAN FD는 선로와 frame을 정하는 버스이고, SOME/IP, DDS, Zenoh는 주로 이더넷 위의 middleware다.
- CAN FD는 한 frame에 64바이트를 싣고 데이터 구간을 빠르게 보내지만, CAN 전용 제어기와 같은 버스에 쓸 수 없다.
- SOME/IP는 AUTOSAR 서비스, DDS는 topic별 QoS, Zenoh는 서로 다른 네트워크의 연결에 강점이 있다.
- 8바이트를 보낼 때 IP 위의 데이터는 Zenoh 16 B, SOME/IP 24 B, DDS 68~84 B였다.
- 논문의 1대1 시험에서는 Fast DDS의 지연이, 여러 대가 큰 메시지를 주고받는 시험에서는 Zenoh의 전달 결과가 좋았다.

## 참고 자료

- D. P. Klüner et al., "Automotive Middleware Performance: Comparison of FastDDS, Zenoh and vSomeIP," 2025: <https://arxiv.org/abs/2505.02734>
- ISO 11898-1, Road vehicles — Controller area network (CAN) — Part 1
- AUTOSAR R25-11, SOME/IP Protocol Specification: <https://www.autosar.org/fileadmin/standards/R25-11/FO/AUTOSAR_FO_PRS_SOMEIPProtocol.pdf>
- AUTOSAR R25-11, Communication Management(Adaptive Platform): <https://www.autosar.org/fileadmin/standards/R25-11/AP/AUTOSAR_AP_SWS_CommunicationManagement.pdf>
- OMG, DDS Interoperability Wire Protocol(RTPS): <https://www.omg.org/spec/DDSI-RTPS/>
- OMG, DDS Security: <https://www.omg.org/spec/DDS-SECURITY/>
- Zenoh 문서, Deployment: <https://zenoh.io/docs/getting-started/deployment/>
- Eclipse uProtocol 규격: <https://github.com/eclipse-uprotocol/up-spec>
- rmw_zenoh: <https://github.com/ros2/rmw_zenoh/tree/jazzy>
- ROS 2 Kilted Kaiju 배포 문서: <https://docs.ros.org/en/rolling/Releases/Release-Kilted-Kaiju.html>

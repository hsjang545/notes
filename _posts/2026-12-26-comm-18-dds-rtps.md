---
title: "DDS와 RTPS의 구조"
description: "DDS의 domain, participant, topic, writer와 reader, RTPS의 discovery와 메시지 구조, 재전송, QoS 호환 규칙을 ROS 2 Humble에서 잡은 실제 바이트로 설명한다."
date: 2026-12-26 18:50:00 +0900
categories: [통신, 차량용 통신]
group: 미들웨어
tags: [dds, rtps, discovery, qos, cdr, ros2, fastdds, cyclonedds]
series: comm
series_order: 18
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: DDS의 구성 요소와 RTPS가 상대를 찾고 데이터를 전송하는 방법을 설명한다.
> - **대상**: DDS를 사용하거나, 캡처한 RTPS 메시지를 해석하려는 사람
> - **다루는 내용**
>   1. **DDS의 구성**: Domain, participant, writer와 reader, topic, instance, 장단점
>   2. **Discovery**: SPDP와 SEDP, 포트 번호
>   3. **RTPS 메시지**: Header, submessage, CDR, 해석 코드
>   4. **데이터 전송**: 재전송, 큰 메시지의 분할, shared memory
>   5. **QoS와 보안**: 호환 규칙, DDS Security
>   6. **ROS 2와의 대응**: 이름, context와 participant
> - **기준 환경**: ROS 2 Humble, Fast DDS 2.6.11, Cyclone DDS 0.10.5, Ubuntu 22.04.5(WSL2). 전체 사양은 2.3절
{: .prompt-summary }

DDS는 응용 프로그램이 사용하는 API와 QoS를 정한 OMG 규격이고, RTPS(DDSI-RTPS)는 서로 다른 구현끼리 통신하도록 네트워크의 메시지를 정한 규격이다. ROS 2의 Fast DDS와 Cyclone DDS는 둘 다 RTPS로 통신한다.

## 1. DDS의 구성

### 1.1 Entity

![DDS entity의 관계](/assets/img/comm-18-dds-rtps/entities.svg){: width="820" }
_그림 1. Int64 값을 주고받는 두 프로그램의 DDS entity._

| 구성 요소 | 역할 |
| :---: | --- |
| Domain | 통신 범위. Domain ID가 다르면 서로 찾지 않음 |
| DomainParticipant | 프로그램이 domain에 참여하는 단위. Discovery를 담당 |
| Publisher, Subscriber | Writer와 reader의 묶음 |
| DataWriter, DataReader | 한 topic의 데이터를 쓰고 읽음 |
| Topic | 이름과 타입의 짝 |
| QoS | Entity마다 정하는 전송 조건 |

_표 1. DDS의 구성 요소._

Writer와 reader는 topic 이름과 타입이 같고 QoS가 호환되면 연결된다. 하나의 writer에 여러 reader가, 하나의 reader에 여러 writer가 연결될 수 있다.

### 1.2 Key와 instance

타입의 필드 가운데 일부를 key로 지정하면 한 topic 안의 데이터를 key 값마다 나눠 관리한다. 나뉜 하나하나를 instance라고 한다.

```text
struct WheelSpeed {
  @key uint8 wheel_id;
  float speed;
};
```

이 타입으로 바퀴 네 개의 속도를 발행하면 instance가 네 개 생긴다. `KEEP_LAST` 1이면 reader는 마지막 값 하나가 아니라 바퀴마다 마지막 값을 하나씩 보관한다. Key가 없는 타입은 topic 전체가 instance 하나다. ROS 2 Humble의 `.msg`에는 key를 지정하는 문법이 없다.

### 1.3 장점과 단점

| 장점 | 단점 |
| --- | --- |
| Broker 없이 직접 통신 | 참여자가 늘면 discovery 메시지가 증가 |
| Writer와 reader마다 QoS를 지정 | QoS가 맞지 않으면 연결되지 않음 |
| RTPS로 다른 구현과 통신 | 구현마다 기본 설정과 확장 기능이 다름 |
| UDP에서도 재전송과 분할을 지원 | 작은 데이터에 비해 header가 큼 |
| 타입을 규격으로 정의 | 양쪽의 타입 정의를 맞춰야 함 |

_표 2. DDS의 장점과 단점._

## 2. Discovery

### 2.1 GUID

RTPS는 모든 entity를 16바이트 GUID로 구분한다. 앞 12바이트는 participant의 GUID prefix이고, 뒤 4바이트는 그 안의 entity ID다. 앞 2바이트에는 구현의 vendor ID가 들어가 `01.0f`는 Fast DDS, `01.10`은 Cyclone DDS다.

| Entity ID | 대상 |
| :---: | :---: |
| `000001c1` | Participant |
| `000100c2` | SPDP writer |
| `000003c2` | SEDP publication writer |
| `000004c2` | SEDP subscription writer |
| `000200c2` | Liveliness writer |
| `xxxxxx03` | 사용자 writer(key 없음) |
| `xxxxxx04` | 사용자 reader(key 없음) |

_표 3. 주요 entity ID._

마지막 바이트가 종류를 나타낸다. 규격이 정한 내장 entity는 `c`로 시작한다.

### 2.2 SPDP와 SEDP

Discovery는 두 단계다. SPDP는 participant를 찾고, SEDP는 상대 participant의 writer와 reader 목록을 받는다.

| 항목 | SPDP | SEDP |
| :---: | :---: | :---: |
| 찾는 대상 | Participant | Writer, reader |
| 받는 주소 | `239.255.0.1`(기본) | 상대의 unicast 주소 |
| 전송 | Best effort, 주기적으로 반복 | Reliable |
| 담는 내용 | GUID, 주소와 포트, lease duration | Topic, 타입, QoS |

_표 4. SPDP와 SEDP._

Lease duration 안에 SPDP 메시지가 다시 오지 않으면 상대가 사라진 것으로 처리한다. Cyclone DDS 0.10의 기본 lease duration은 10 s다.

다음은 listener가 실행 중일 때 talker를 켠 뒤 Cyclone DDS가 보낸 메시지다. 시각은 talker의 첫 SPDP를 0으로 했다.

```mermaid
sequenceDiagram
  participant T as Talker
  participant L as Listener
  T->>L: 0.0 ms SPDP (multicast)
  L->>T: 2.0 ms SPDP (unicast)
  L->>T: 2.3 ms HEARTBEAT, SEDP 1~9번 있음
  T->>L: 3.0 ms ACKNACK, 1~9번 요청
  L->>T: 3.7 ms DATA, SEDP 1~5번
  L->>T: 3.8 ms DATA, SEDP 6~9번
  T->>L: 4.4 ms ACKNACK, 9번까지 받음
```
_그림 2. Participant를 찾고 endpoint 정보를 받는 과정. SEDP publication만 나타냈다._

SEDP도 뒤에서 설명할 HEARTBEAT와 ACKNACK로 재전송한다. `rt/speed` topic의 writer를 알리는 SEDP 메시지에는 다음 값이 들어 있었다.

| PID | 항목 | 값 |
| :---: | :---: | :---: |
| `0005` | Topic 이름 | `rt/speed` |
| `0007` | 타입 이름 | `std_msgs::msg::dds_::Int64_` |
| `001a` | Reliability | RELIABLE |
| `0040` | History | KEEP_LAST 10 |
| `005a` | Endpoint GUID | Prefix + `00001403` |

_표 5. SEDP 메시지에 담긴 writer 정보. Cyclone DDS._

### 2.3 포트 번호

RTPS는 domain ID $$d$$와 participant 번호 $$p$$로 UDP 포트를 정한다. 같은 컴퓨터에서 먼저 켠 participant부터 0, 1, 2를 쓴다.

$$
P = 7400 + 250\,d + o + 2\,p
$$

Multicast 포트에는 $$2p$$를 더하지 않는다. $$o$$는 용도별 값이다.

| 용도 | $$o$$ | Domain 0, $$p=0$$ | Domain 77, $$p=0$$ | Domain 77, $$p=1$$ |
| :---: | :---: | :---: | :---: | :---: |
| Discovery multicast | 0 | 7400 | 26650 | 26650 |
| 데이터 multicast | 1 | 7401 | 26651 | 26651 |
| Discovery unicast | 10 | 7410 | 26660 | 26662 |
| 데이터 unicast | 11 | 7411 | 26661 | 26663 |

_표 6. 용도별 포트._

Fast DDS로 listener와 talker를 차례로 켰을 때 실제로 연 unicast 포트는 26660, 26661과 26662, 26663으로 계산과 같았다. ROS 2 Humble의 Cyclone DDS는 unicast에 임의의 포트를 썼다. 이 포트는 SPDP로 상대에게 알려 주므로 통신에는 문제가 없지만, 방화벽에서 표 6의 포트만 열면 막힌다.

이 글의 캡처 환경은 다음과 같다.

| 항목 | 값 |
| :---: | :---: |
| CPU | Intel Core Ultra 5 125H |
| 메모리 | 32 GB(WSL2에 15 GiB) |
| 운영체제 | Windows 11 Pro, WSL 2.6.3, Ubuntu 22.04.5 |
| Kernel | 6.6.87.2 |
| ROS 2 | Humble, `ROS_DOMAIN_ID=77` |
| Fast DDS | 2.6.11, UDP만 사용 |
| Cyclone DDS | 0.10.5 |
| 캡처 방법 | `strace`로 송신 함수의 바이트를 기록 |

_표 7. 캡처 환경. 두 프로그램을 한 컴퓨터에서 실행했다._

## 3. RTPS 메시지

### 3.1 Header와 submessage

UDP packet 하나가 RTPS 메시지 하나다. 20바이트 header 뒤에 submessage가 이어진다. 아래는 talker가 `std_msgs/Int64` 값 100을 처음 발행할 때 Cyclone DDS가 보낸 100바이트다.

![RTPS 메시지의 바이트 배치](/assets/img/comm-18-dds-rtps/message-layout.svg){: width="820" }
_그림 3. 100바이트 메시지의 구성. 칸 아래의 숫자는 메시지 시작부터의 위치이고, "구현"은 vendor ID다._

Submessage header는 종류 1바이트, flags 1바이트, 뒤따르는 길이 2바이트다. Flags의 가장 낮은 비트가 1이면 little endian이다.

| 종류 | ID | 보내는 쪽 | 내용 |
| :---: | :---: | :---: | :---: |
| ACKNACK | `0x06` | Reader | 받은 번호와 다시 필요한 번호 |
| HEARTBEAT | `0x07` | Writer | 보관 중인 첫 번호와 마지막 번호 |
| GAP | `0x08` | Writer | 보내지 않을 번호 |
| INFO_TS | `0x09` | Writer | 뒤따르는 데이터의 시각 |
| INFO_DST | `0x0e` | 양쪽 | 받을 participant의 GUID prefix |
| NACK_FRAG | `0x12` | Reader | 다시 필요한 조각 번호 |
| HEARTBEAT_FRAG | `0x13` | Writer | 보낸 마지막 조각 번호 |
| DATA | `0x15` | Writer | 데이터 하나 |
| DATA_FRAG | `0x16` | Writer | 데이터의 조각 |

_표 8. 주요 submessage._

8바이트 값 하나에 header와 INFO_TS, DATA로 68바이트가 필요하고, reliable이면 HEARTBEAT 32바이트가 붙는다.

### 3.2 CDR 직렬화

DATA 안의 값은 CDR 형식이다. 앞 4바이트의 encapsulation header가 형식과 byte 순서를 알린다. `00 01 00 00`은 little endian CDR이다. 그 뒤에 필드를 정의한 순서대로 쓰고, 각 값은 자기 크기의 배수 위치에 맞춘다.

| 타입 | 크기 | 정렬 |
| :---: | :---: | :---: |
| `uint8`, `bool` | 1바이트 | 1바이트 |
| `int32`, `float32` | 4바이트 | 4바이트 |
| `int64`, `float64` | 8바이트 | 8바이트 |
| `string` | 길이 4바이트 + 문자 + `\0` | 4바이트 |
| 가변 배열 | 개수 4바이트 + 원소 | 4바이트, 이후 원소의 정렬 |

_표 9. CDR의 크기와 정렬._

정렬은 encapsulation header 다음을 0으로 계산한다. 필드 이름과 타입은 메시지에 들어가지 않으므로, 해석하려면 타입 정의가 필요하다.

### 3.3 해석 코드

그림 3의 100바이트를 해석한다. 두 코드는 little endian 메시지만 처리하고, inline QoS가 있거나 길이가 맞지 않으면 멈춘다.

```python
import struct

MESSAGE = bytes.fromhex(
    "52545053020101100110493aefb3fc08d877c05d"          # header
    "090108001b872f6bc2626555"                          # INFO_TS
    "15052000000010000000000000001403000000000100000000010000"
    "6400000000000000"                                  # DATA
    "07011c0000000000000014030000000001000000000000000100000003000000"  # HEARTBEAT
)


def sequence_number(data: bytes, pos: int) -> int:
    high, low = struct.unpack_from("<iI", data, pos)
    return (high << 32) + low


def parse(data: bytes) -> None:
    if len(data) < 20 or data[:4] != b"RTPS":
        raise ValueError("RTPS 메시지가 아님")
    print(f"RTPS {data[4]}.{data[5]}, vendor {data[6]:02x}.{data[7]:02x}")
    pos = 20
    while pos + 4 <= len(data):
        kind, flags, length = struct.unpack_from("<BBH", data, pos)
        body = pos + 4
        if flags & 1 == 0:
            raise ValueError("big endian은 처리하지 않음")
        if length == 0:  # 0이면 메시지 끝까지
            length = len(data) - body
        if body + length > len(data):
            raise ValueError("길이가 맞지 않음")
        if kind == 0x09 and length >= 8:
            seconds, fraction = struct.unpack_from("<II", data, body)
            print(f"INFO_TS {seconds}.{(fraction * 1000) >> 32:03d}")
        elif kind == 0x15 and length >= 32:
            if flags & 2:
                raise ValueError("inline QoS는 처리하지 않음")
            value = struct.unpack_from("<q", data, body + 24)[0]
            writer = data[body + 8:body + 12].hex()
            print(f"DATA writer {writer}, SN {sequence_number(data, body + 12)}, value {value}")
        elif kind == 0x07 and length >= 28:
            first, last = sequence_number(data, body + 8), sequence_number(data, body + 16)
            print(f"HEARTBEAT SN {first}~{last}")
        else:
            print(f"0x{kind:02x}, {length} B")
        pos = body + length


parse(MESSAGE)
```

{% raw %}
```cpp
#include <array>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <stdexcept>

namespace {

constexpr std::array<std::uint8_t, 100U> kMessage{{
    // header
    0x52U, 0x54U, 0x50U, 0x53U, 0x02U, 0x01U, 0x01U, 0x10U, 0x01U, 0x10U,
    0x49U, 0x3aU, 0xefU, 0xb3U, 0xfcU, 0x08U, 0xd8U, 0x77U, 0xc0U, 0x5dU,
    // INFO_TS
    0x09U, 0x01U, 0x08U, 0x00U, 0x1bU, 0x87U, 0x2fU, 0x6bU, 0xc2U, 0x62U, 0x65U, 0x55U,
    // DATA
    0x15U, 0x05U, 0x20U, 0x00U, 0x00U, 0x00U, 0x10U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U,
    0x00U, 0x00U, 0x14U, 0x03U, 0x00U, 0x00U, 0x00U, 0x00U, 0x01U, 0x00U, 0x00U, 0x00U,
    0x00U, 0x01U, 0x00U, 0x00U, 0x64U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U,
    // HEARTBEAT
    0x07U, 0x01U, 0x1cU, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x14U, 0x03U,
    0x00U, 0x00U, 0x00U, 0x00U, 0x01U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U, 0x00U,
    0x01U, 0x00U, 0x00U, 0x00U, 0x03U, 0x00U, 0x00U, 0x00U,
}};

[[nodiscard]] std::uint32_t byte_at(std::size_t pos) {
  return static_cast<std::uint32_t>(kMessage.at(pos));
}

[[nodiscard]] std::uint32_t read_u32(std::size_t pos) {
  return byte_at(pos) | (byte_at(pos + 1U) << 8U) | (byte_at(pos + 2U) << 16U) | (byte_at(pos + 3U) << 24U);
}

[[nodiscard]] std::uint64_t read_u64(std::size_t low_pos, std::size_t high_pos) {
  return (static_cast<std::uint64_t>(read_u32(high_pos)) << 32U) | static_cast<std::uint64_t>(read_u32(low_pos));
}

// Sequence number는 상위 4바이트가 먼저 온다.
[[nodiscard]] std::uint64_t sequence_number(std::size_t pos) {
  return read_u64(pos + 4U, pos);
}

void print_hex(std::uint32_t value) {
  std::cout << std::hex << std::setw(2) << std::setfill('0') << value << std::dec;
}

void print_info_ts(std::size_t body) {
  const std::uint64_t fraction{static_cast<std::uint64_t>(read_u32(body + 4U))};
  const std::uint64_t milliseconds{(fraction * 1000U) >> 32U};
  std::cout << "INFO_TS " << read_u32(body) << "." << std::setw(3) << std::setfill('0') << milliseconds << "\n";
}

void print_data(std::size_t body, std::uint32_t flags) {
  if ((flags & 2U) != 0U) {
    throw std::runtime_error{"inline QoS는 처리하지 않음"};
  }
  std::cout << "DATA writer ";
  for (std::size_t i{0U}; i < 4U; ++i) {
    print_hex(byte_at(body + 8U + i));
  }
  std::cout << ", SN " << sequence_number(body + 12U) << ", value "
            << static_cast<std::int64_t>(read_u64(body + 24U, body + 28U)) << "\n";
}

void parse() {
  constexpr std::uint32_t kMagic{0x53505452U};  // "RTPS"를 little endian으로 읽은 값
  if (read_u32(0U) != kMagic) {
    throw std::runtime_error{"RTPS 메시지가 아님"};
  }
  std::cout << "RTPS " << byte_at(4U) << "." << byte_at(5U) << ", vendor ";
  print_hex(byte_at(6U));
  std::cout << ".";
  print_hex(byte_at(7U));
  std::cout << "\n";

  std::size_t pos{20U};
  while ((pos + 4U) <= kMessage.size()) {
    const std::uint32_t kind{byte_at(pos)};
    const std::uint32_t flags{byte_at(pos + 1U)};
    const std::size_t body{pos + 4U};
    std::size_t length{static_cast<std::size_t>(byte_at(pos + 2U) | (byte_at(pos + 3U) << 8U))};
    if ((flags & 1U) == 0U) {
      throw std::runtime_error{"big endian은 처리하지 않음"};
    }
    if (length == 0U) {  // 0이면 메시지 끝까지
      length = kMessage.size() - body;
    }
    if ((body + length) > kMessage.size()) {
      throw std::runtime_error{"길이가 맞지 않음"};
    }
    if ((kind == 0x09U) && (length >= 8U)) {
      print_info_ts(body);
    } else if ((kind == 0x15U) && (length >= 32U)) {
      print_data(body, flags);
    } else if ((kind == 0x07U) && (length >= 28U)) {
      std::cout << "HEARTBEAT SN " << sequence_number(body + 8U) << "~" << sequence_number(body + 16U) << "\n";
    } else {
      std::cout << "0x";
      print_hex(kind);
      std::cout << ", " << length << " B\n";
    }
    pos = body + length;
  }
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    parse();
  } catch (...) {
    status = 1;
  }
  return status;
}
```
{% endraw %}

```text
RTPS 2.1, vendor 01.10
INFO_TS 1798276891.333
DATA writer 00001403, SN 1, value 100
HEARTBEAT SN 1~1
```

INFO_TS의 시각은 talker가 발행한 시각으로, 1970년부터의 초다. ROS 2 callback의 `message_info`에 있는 `source_timestamp`가 이 값에서 나온다.

## 4. 데이터 전송

### 4.1 재전송

Writer와 reader는 각각 HistoryCache에 데이터를 순번(sequence number)과 함께 보관한다. Reliable 통신에서는 다음 순서로 빠진 데이터를 다시 보낸다.

```mermaid
sequenceDiagram
  participant W as Writer
  participant R as Reader
  W->>R: DATA 1
  W--xR: DATA 2 (손실)
  W->>R: DATA 3, HEARTBEAT 1~3
  R->>W: ACKNACK base 2, 2번 요청
  W->>R: DATA 2
  W->>R: HEARTBEAT 1~3
  R->>W: ACKNACK base 4, 요청 없음
```
_그림 4. Reliable 전송에서 손실된 데이터를 다시 받는 순서._

ACKNACK의 base는 그 앞의 번호를 모두 받았다는 뜻이다. 뒤에 붙는 bitmap은 base부터 차례로 다시 필요한 번호를 표시한다. 위 캡처에서 값 100을 보내고 0.9 ms 뒤 listener가 보낸 ACKNACK는 base 2, bitmap 없음이었다. 1번까지 받았고 다시 필요한 것이 없다는 뜻이다.

Best effort writer는 HEARTBEAT를 보내지 않는다. Reliable이라도 HistoryCache에서 이미 지워진 데이터는 다시 보낼 수 없고, writer는 GAP이나 HEARTBEAT의 첫 번호로 이를 알린다.

### 4.2 큰 메시지의 분할

UDP packet 하나에 들어가지 않는 데이터는 DATA_FRAG로 나눈다. 각 조각에는 시작 조각 번호, 조각 수, 조각 크기, 전체 크기가 들어 있어 reader가 원래 데이터로 합친다. 100,000바이트 배열을 한 번 보내 비교했다.

| 구현 | UDP packet 수 | Packet당 데이터 |
| :---: | :---: | :---: |
| Cyclone DDS 0.10.5 | 8 | 최대 13,440 B |
| Fast DDS 2.6.11 | 2 | 최대 65,384 B |

_표 10. 100,000바이트를 보낼 때의 분할. Fast DDS는 UDP만 사용하고, 나머지는 기본 설정._

Cyclone DDS는 1,344바이트 조각 10개를 한 packet에 담았다. 두 구현 모두 packet이 이더넷 MTU 1,500바이트보다 커서 다른 컴퓨터로 보낼 때는 IP fragmentation이 일어난다. 이때의 손실과 설정은 [ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})에서 다룬다.

### 4.3 Shared memory

같은 컴퓨터의 participant끼리는 네트워크 대신 shared memory를 쓸 수 있다.

| 항목 | Fast DDS | Cyclone DDS |
| :---: | :---: | :---: |
| 방식 | 내장 SHM transport | iceoryx |
| 기본 상태 | 켜짐 | 꺼짐 |

_표 11. 구현별 shared memory._

Fast DDS의 SHM transport는 메시지를 공유 segment에 쓰고 상대에게는 위치만 알려 준다. Segment의 기본 크기는 512 KB다. 크기별 왕복 시간은 [ROS 2의 Fast DDS와 Cyclone DDS 선택 기준]({% post_url 2026-12-26-comm-11-fastdds-cyclonedds %})에 있다.

## 5. QoS와 보안

### 5.1 QoS 호환 규칙

Writer가 제공하는 수준이 reader가 요청하는 수준 이상이어야 연결된다.

| 정책 | 낮은 수준 → 높은 수준 | 연결 조건 |
| :---: | :---: | :---: |
| Reliability | BEST_EFFORT → RELIABLE | Writer ≥ reader |
| Durability | VOLATILE → TRANSIENT_LOCAL → TRANSIENT → PERSISTENT | Writer ≥ reader |
| Liveliness 종류 | AUTOMATIC → MANUAL_BY_PARTICIPANT → MANUAL_BY_TOPIC | Writer ≥ reader |
| Liveliness 기간 | – | Writer 기간 ≤ reader 기간 |
| Destination order | 수신 시각 → 발행 시각 | Writer ≥ reader |
| Presentation | INSTANCE → TOPIC → GROUP | Writer ≥ reader |
| Deadline | – | Writer 기간 ≤ reader 기간 |
| Latency budget | – | Writer 기간 ≤ reader 기간 |
| Ownership | SHARED, EXCLUSIVE | 서로 같음 |
| Partition | – | 겹치는 이름이 하나 이상 |

_표 12. 연결할 때 비교하는 QoS. DDS 규격 기준._

Cyclone DDS 0.10.5는 표 12의 정책을 모두 비교한다. Fast DDS 2.6.11은 destination order, presentation, latency budget을 비교하지 않으므로, 이 값이 맞지 않아도 연결된다.

다음 정책은 연결을 막지 않고 각 entity의 동작만 정한다.

| 정책 | 역할 |
| :---: | :---: |
| History | Instance마다 보관할 개수 |
| Resource limits | 보관할 데이터와 instance의 최대 개수 |
| Lifespan | 오래된 데이터를 버리는 시간 |
| Time-based filter | Reader가 받는 최소 간격 |
| Ownership strength | EXCLUSIVE에서 writer의 우선순위 |

_표 13. 연결 조건에 포함되지 않는 QoS._

`EXCLUSIVE`에서는 strength가 가장 큰 writer의 데이터만 reader에 전달된다. 주 장치가 멈추면 예비 장치의 데이터로 넘어가는 구성에 쓴다. ROS 2의 QoS 설정에는 ownership이 없다.

### 5.2 DDS Security

RTPS는 기본 상태에서 암호화하지 않는다. DDS Security 규격은 기능을 plugin으로 나눠 정한다.

| Plugin | 내용 |
| :---: | --- |
| Authentication | 인증서로 participant를 확인(PKI-DH) |
| Access control | 서명한 파일로 domain과 topic의 권한을 제한 |
| Cryptographic | AES-GCM으로 암호화, AES-GMAC으로 메시지 인증 |
| Logging | 보안 이벤트 기록 |

_표 14. DDS Security의 주요 plugin._

ROS 2에서는 SROS 2가 인증서와 권한 파일을 만들고 이 기능을 켠다.

## 6. ROS 2와의 대응

| ROS 2 | DDS |
| :---: | :---: |
| `ROS_DOMAIN_ID` | Domain ID |
| Context | DomainParticipant |
| Node | 대응하는 entity 없음 |
| Publisher | DataWriter |
| Subscription | DataReader |
| Topic `/speed` | Topic `rt/speed` |
| 서비스 요청 | Topic `rq/<이름>Request` |
| 서비스 응답 | Topic `rr/<이름>Reply` |
| `std_msgs/msg/Int64` | `std_msgs::msg::dds_::Int64_` |

_표 15. ROS 2와 DDS의 대응. Humble 기준._

ROS 2는 node마다 participant를 만들지 않고 context마다 하나를 만든다. 보통 프로세스 하나에 context가 하나이므로 한 프로세스의 node들은 participant를 공유한다. 어느 writer와 reader가 어느 node에 속하는지는 `ros_discovery_info` topic으로 따로 알린다.

ROS 2가 아닌 DDS 프로그램과 통신하려면 topic 이름에 `rt/`를 붙이고 타입 이름과 QoS를 맞춘다. ROS 2의 구현 선택은 [ROS 2의 Fast DDS와 Cyclone DDS 선택 기준]({% post_url 2026-12-26-comm-11-fastdds-cyclonedds %}), 두 구현을 함께 쓸 때의 제한은 [ROS 2에서 Fast DDS와 Cyclone DDS 혼용]({% post_url 2026-12-26-comm-14-mixed-rmw %})에서 다룬다.

## 정리

- DDS는 API와 QoS를, RTPS는 네트워크 메시지를 정한다.
- SPDP로 participant를 찾고 SEDP로 topic, 타입, QoS를 교환한 뒤 조건이 맞는 writer와 reader를 연결한다.
- 포트는 domain ID와 participant 번호로 계산한다. ROS 2 Humble의 Cyclone DDS는 unicast에 임의의 포트를 쓴다.
- Reliable 전송은 HEARTBEAT로 보관 중인 번호를 알리고 ACKNACK로 빠진 번호를 요청한다.
- ROS 2의 `/speed`는 DDS에서 `rt/speed`이고, participant는 context마다 하나다.

## 참고 자료

- OMG, Data Distribution Service(DDS) 1.4: <https://www.omg.org/spec/DDS/1.4/>
- OMG, DDS Interoperability Wire Protocol(DDSI-RTPS) 2.5: <https://www.omg.org/spec/DDSI-RTPS/2.5/>
- OMG, DDS Security: <https://www.omg.org/spec/DDS-SECURITY/>
- Fast DDS 2.6 문서, Simple Discovery: <https://fast-dds.docs.eprosima.com/en/2.6.x/fastdds/discovery/simple.html>
- Fast DDS 2.6 문서, Listening Locators(포트 계산): <https://fast-dds.docs.eprosima.com/en/2.6.x/fastdds/transport/listening_locators.html>
- Fast DDS 2.6 문서, Standard QoS Policies: <https://fast-dds.docs.eprosima.com/en/2.6.x/fastdds/dds_layer/core/policy/standardQosPolicies.html>
- Fast DDS 2.6 문서, Shared Memory Transport: <https://fast-dds.docs.eprosima.com/en/2.6.x/fastdds/transport/shared_memory/shared_memory.html>
- Fast DDS 2.6 문서, Security: <https://fast-dds.docs.eprosima.com/en/2.6.x/fastdds/security/security.html>
- Fast DDS 2.6.11, QoS 비교 코드(EDP.cpp): <https://github.com/eProsima/Fast-DDS/blob/v2.6.11/src/cpp/rtps/builtin/discovery/endpoint/EDP.cpp>
- Cyclone DDS 0.10.5, QoS 비교 코드(q_qosmatch.c): <https://github.com/eclipse-cyclonedds/cyclonedds/blob/0.10.5/src/core/ddsi/src/q_qosmatch.c>
- Cyclone DDS 0.10.5, 설정 항목: <https://github.com/eclipse-cyclonedds/cyclonedds/blob/0.10.5/docs/manual/options.md>
- ROS 2 Design, Topic and Service name mapping to DDS: <https://design.ros2.org/articles/topic_and_service_names.html>
- ROS 2 Design, Node to Participant mapping: <https://design.ros2.org/articles/Node_to_Participant_mapping.html>

---
title: "CAN의 frame 구조와 동작 원리"
description: "CAN의 버스 신호, 표준·확장 frame의 필드, 중재, bit stuffing, CRC-15, ACK, 오류 처리와 재전송, 우선순위와 응답 시간, DBC 신호 해석, ISO-TP 분할."
date: 2026-12-26 18:20:00 +0900
categories: [통신, 차량용 통신]
group: 내부 네트워크
tags: [can, iso-11898, arbitration, bit-stuffing, crc, dbc, iso-tp]
series: comm
series_order: 15
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: CAN frame이 버스에서 전송되는 과정과 신호로 해석되는 과정을 설명한다.
> - **대상**: CAN 로그를 분석하거나 CAN 통신을 사용하는 프로그램을 만드는 사람
> - **다루는 내용**
>   1. **개요**: 특징, 장점과 단점
>   2. **버스 신호와 frame**: Dominant와 recessive, 필드별 비트 수
>   3. **전송 과정**: 중재, bit stuffing, CRC, ACK
>   4. **오류 처리**: 오류의 종류, error frame, 노드 상태
>   5. **우선순위와 지연**: 응답 시간의 계산
>   6. **데이터 해석**: DBC 신호와 ISO-TP
>   7. **표준**: 정의하는 ISO 11898, 시험하는 ISO 16845
> - **기준 문서**: Bosch CAN Specification 2.0, ISO 11898-1. CAN FD는 제외
{: .prompt-summary }

## 1. 개요

**CAN은 여러 노드가 두 선을 함께 쓰는 버스다. 각 frame에는 받는 노드의 주소가 아니라 데이터의 종류를 나타내는 ID가 들어가고, 모든 노드가 같은 frame을 받아 필요한 것만 쓴다.** ID는 동시에 보내려는 frame 중에서 먼저 보낼 것을 정하는 우선순위이기도 하다.

| 항목 | 값 |
| :---: | :---: |
| 버스 접근 | CSMA, 비트 단위 중재 |
| 최대 비트레이트 | 1 Mbit/s |
| 데이터 | Frame당 0~8바이트 |
| ID | 11비트(표준), 29비트(확장) |
| 오류 검출 | Bit, stuff, CRC, form, ACK |
| 재전송 | Controller가 자동으로 수행 |

_표 1. CAN의 특징._

| 장점 | 단점 |
| --- | --- |
| 중재에서 이긴 frame은 손상되지 않고 계속 전송됨 | 한 frame의 데이터가 최대 8바이트 |
| 한 노드라도 오류를 검출하면 모든 노드가 그 frame을 버림 | 버스를 함께 쓰므로 노드가 늘면 각자 쓸 수 있는 용량이 줄어듦 |
| Controller가 오류 검출과 재전송을 처리 | ID가 큰 frame은 버스가 붐빌 때 오래 기다림 |
| 받는 노드를 추가해도 보내는 노드를 바꾸지 않음 | 보낸 노드를 확인하는 인증과 암호화가 없음 |

_표 2. CAN의 장점과 단점._

최대 64바이트를 보내는 CAN FD는 [CAN FD의 frame 구조와 전송 속도]({% post_url 2026-12-26-comm-16-can-fd %})에서, 이더넷 기반 통신과의 차이는 [차량 내부 통신 CAN, CAN FD, SOME/IP, DDS, Zenoh의 비교]({% post_url 2026-12-26-comm-13-in-vehicle-protocols %})에서 다룬다.

## 2. 버스 신호와 frame

### 2.1 Dominant와 recessive

CAN은 CANH와 CANL 두 선의 전압 차로 비트를 나타낸다. Dominant는 0, recessive는 1이다.

| 상태 | 논리값 | CANH | CANL | 전압 차 |
| :---: | :---: | :---: | :---: | :---: |
| Dominant | 0 | 약 3.5 V | 약 1.5 V | 약 2 V |
| Recessive | 1 | 약 2.5 V | 약 2.5 V | 약 0 V |

_표 3. High-speed CAN의 대표 전압. 출처: Texas Instruments SLOA101B._

![CAN 버스의 CANH와 CANL 전압](/assets/img/comm-15-can-frame/bus-levels.svg){: width="700" }
_그림 1. 비트 값에 따른 CANH와 CANL의 전압._

Dominant는 transceiver가 전류를 흘려 만들고, recessive는 아무 노드도 구동하지 않을 때의 상태다. 두 노드가 0과 1을 동시에 내면 버스는 0이 된다. 중재와 ACK, error flag가 모두 이 성질을 이용한다.

### 2.2 Data frame의 필드

![표준 frame과 확장 frame의 필드](/assets/img/comm-15-can-frame/frame-fields.svg){: width="860" }
_그림 2. 표준 frame과 확장 frame의 필드. 아래 숫자는 비트 수다._

| 필드 | 비트 | 역할 |
| :---: | :---: | --- |
| SOF | 1 | Dominant 한 비트로 frame의 시작을 알림 |
| ID | 11 | 데이터의 종류와 우선순위 |
| RTR | 1 | Data frame은 0, 데이터를 요청하는 remote frame은 1 |
| IDE | 1 | 표준 frame은 0, 확장 frame은 1 |
| r0 | 1 | 예약 비트, 0으로 전송 |
| DLC | 4 | 데이터의 바이트 수 |
| Data | 0~64 | 바이트마다 MSB부터 전송 |
| CRC | 15 | SOF부터 Data까지의 검사 값 |
| CRC delimiter | 1 | Recessive로 고정 |
| ACK slot | 1 | 정상으로 받은 노드가 0으로 응답 |
| ACK delimiter | 1 | Recessive로 고정 |
| EOF | 7 | Recessive 7비트로 frame의 끝을 표시 |

_표 4. 표준 data frame의 필드._

확장 frame은 ID를 11비트와 18비트로 나눠 보내고, 그 사이에 SRR과 IDE를 1로 보낸다. 앞의 11비트가 같으면 표준 frame이 중재에서 이긴다. Frame 사이에는 intermission 3비트를 둔다.

Bit stuffing을 제외하면 데이터가 $$n$$바이트인 frame의 길이는 표준이 $$44 + 8n$$비트, 확장이 $$64 + 8n$$비트다. 8바이트일 때 각각 108비트와 128비트이고, 데이터가 차지하는 비율은 59 %와 50 %다.

## 3. 전송 과정

### 3.1 중재

버스가 비면 기다리던 노드가 동시에 SOF를 보낼 수 있다. 각 노드는 ID를 MSB부터 보내면서 버스의 값을 읽는다. 1을 냈는데 0이 읽히면 더 작은 ID가 있다는 뜻이므로 송신을 멈추고 수신한다.

![노드 세 개의 중재 과정](/assets/img/comm-15-can-frame/arbitration.svg){: width="820" }
_그림 3. ID가 0x1F0, 0x1E4, 0x2A0인 frame의 중재. ID 구간에 stuff bit가 생기지 않는 값이다._

노드 C는 두 번째로 보낸 ID 비트(ID9)에서, 노드 A는 ID4에서 멈춘다. ID가 가장 작은 노드 B는 중단 없이 frame을 끝까지 보낸다. 멈춘 노드는 버스가 빈 뒤 다시 중재에 참여한다.

두 노드가 같은 ID를 동시에 보내면 중재로 구분할 수 없다. 데이터가 다른 비트에서 한쪽이 bit error를 검출하므로, data frame의 ID는 한 노드만 보내도록 정한다.

### 3.2 Bit stuffing

수신 노드는 신호가 바뀌는 순간을 이용해 비트 시간을 맞춘다. 같은 값이 길게 이어지면 맞출 기회가 없으므로, 같은 값 5비트를 보낸 뒤에는 반대 값 한 비트를 넣는다. 수신 노드는 이 비트를 지우고 읽는다.

![Bit stuffing의 예](/assets/img/comm-15-can-frame/bit-stuffing.svg){: width="760" }
_그림 4. 같은 값이 5비트 이어질 때마다 넣는 stuff bit(붉은색). 넣은 비트도 다음 5비트를 세는 데 포함한다._

적용 구간은 SOF부터 CRC까지다. CRC delimiter부터 EOF까지는 값이 고정되어 있어 넣지 않는다. Stuff bit의 수는 데이터에 따라 달라지므로 DLC가 같아도 frame의 길이는 다르다. 표준 frame에 8바이트를 실으면 intermission을 포함해 111~135비트다.

### 3.3 CRC와 ACK

송신 노드는 stuff bit를 넣기 전의 SOF부터 Data까지를 생성 다항식으로 나눈 나머지를 CRC로 보낸다.

$$
x^{15} + x^{14} + x^{10} + x^{8} + x^{7} + x^{4} + x^{3} + 1
$$

최고차항을 제외한 계수를 16진수로 쓰면 0x4599다. Bosch의 규격은 한 frame 안에 무작위로 생긴 오류 5개까지, 그리고 길이 15비트 미만의 burst 오류를 모두 검출한다고 적고 있다.

ACK slot에서 송신 노드는 1을 내고, CRC가 맞은 노드는 0을 낸다. ACK는 **적어도 한 노드가 frame을 정상으로 받았다**는 뜻이다. 어느 노드가 받았는지, 응용 프로그램이 그 값을 사용했는지는 알 수 없다.

### 3.4 Frame의 비트열 계산

ID와 데이터로 실제 버스에 나가는 비트열을 만든다. 예제 데이터는 cantools 문서에 실린 `ExampleMessage`(ID 0x1F0)다.

```python
def to_bits(value: int, width: int) -> list[int]:
    return [(value >> (width - 1 - i)) & 1 for i in range(width)]


def crc15(bits: list[int]) -> int:
    crc = 0
    for bit in bits:
        invert = bit ^ (crc >> 14)
        crc = (crc << 1) & 0x7FFF
        if invert:
            crc ^= 0x4599
    return crc


def stuff(bits: list[int]) -> list[int]:
    out: list[int] = []
    last, run = -1, 0
    for bit in bits:
        out.append(bit)
        run = run + 1 if bit == last else 1
        last = bit
        if run == 5:
            last, run = 1 - bit, 1
            out.append(last)
    return out


def standard_frame(can_id: int, data: bytes) -> tuple[int, list[int], list[int]]:
    head = [0] + to_bits(can_id, 11) + [0, 0, 0] + to_bits(len(data), 4)  # SOF, ID, RTR, IDE, r0, DLC
    for byte in data:
        head += to_bits(byte, 8)
    crc = crc15(head)
    body = head + to_bits(crc, 15)
    return crc, body, stuff(body)


for data in (bytes.fromhex("804A0F0000000000"), bytes(8), bytes([0x55] * 8)):
    crc, body, sent = standard_frame(0x1F0, data)
    # CRC delimiter 1, ACK slot 1, ACK delimiter 1, EOF 7, intermission 3
    print(f"{data.hex()} CRC 0x{crc:04X} stuff {len(sent) - len(body)} length {len(sent) + 13}")
    print("".join(map(str, sent[:40])))
```

```cpp
#include <array>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>

namespace {

using Data = std::array<std::uint8_t, 8U>;

class BitBuffer {
 public:
  void push(bool bit) {
    bits_.at(size_) = bit;
    ++size_;
  }
  void push(std::uint32_t value, std::uint32_t width) {
    for (std::uint32_t i{0U}; i < width; ++i) {
      push(((value >> ((width - 1U) - i)) & 1U) != 0U);
    }
  }
  [[nodiscard]] bool at(std::size_t index) const { return bits_.at(index); }
  [[nodiscard]] std::size_t size() const { return size_; }

 private:
  std::array<bool, 160U> bits_{};
  std::size_t size_{0U};
};

[[nodiscard]] std::uint32_t crc15(const BitBuffer& bits) {
  std::uint32_t crc{0U};
  const std::size_t count{bits.size()};
  for (std::size_t i{0U}; i < count; ++i) {
    const bool top{(crc & 0x4000U) != 0U};
    crc = (crc << 1U) & 0x7FFFU;
    if (bits.at(i) != top) {
      crc ^= 0x4599U;
    }
  }
  return crc;
}

[[nodiscard]] BitBuffer stuff(const BitBuffer& bits) {
  BitBuffer out{};
  bool last{false};
  std::uint32_t run{0U};
  const std::size_t count{bits.size()};
  for (std::size_t i{0U}; i < count; ++i) {
    const bool bit{bits.at(i)};
    out.push(bit);
    run = ((run > 0U) && (bit == last)) ? (run + 1U) : 1U;
    last = bit;
    if (run == 5U) {
      last = !bit;
      run = 1U;
      out.push(last);
    }
  }
  return out;
}

void print_frame(std::uint32_t can_id, const Data& data) {
  BitBuffer body{};
  body.push(false);       // SOF
  body.push(can_id, 11U);
  body.push(0U, 3U);      // RTR, IDE, r0
  body.push(8U, 4U);      // DLC
  std::cout << std::hex << std::setfill('0');
  for (const std::uint8_t byte : data) {
    const std::uint32_t value{byte};
    body.push(value, 8U);
    std::cout << std::setw(2) << value;
  }
  const std::uint32_t crc{crc15(body)};
  body.push(crc, 15U);
  const BitBuffer sent{stuff(body)};
  // CRC delimiter 1, ACK slot 1, ACK delimiter 1, EOF 7, intermission 3
  std::cout << std::uppercase << " CRC 0x" << std::setw(4) << crc;
  std::cout << std::nouppercase << std::dec << " stuff " << (sent.size() - body.size());
  std::cout << " length " << (sent.size() + 13U) << '\n';
  for (std::size_t i{0U}; i < 40U; ++i) {
    std::cout << (sent.at(i) ? '1' : '0');
  }
  std::cout << '\n';
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    print_frame(0x1F0U, Data{0x80U, 0x4AU, 0x0FU, 0U, 0U, 0U, 0U, 0U});
    print_frame(0x1F0U, Data{});
    print_frame(0x1F0U, Data{0x55U, 0x55U, 0x55U, 0x55U, 0x55U, 0x55U, 0x55U, 0x55U});
  } catch (...) {
    status = 1;
  }
  return status;
}
```

```text
804a0f0000000000 CRC 0x6339 stuff 13 length 124
0001111100000100010001000001000100101000
0000000000000000 CRC 0x4469 stuff 15 length 126
0001111100000100010000010000010000010000
5555555555555555 CRC 0x2558 stuff 2 length 113
0001111100000100010000101010101010101010
```

세 frame은 모두 8바이트지만 길이는 113~126비트로 다르다. 0과 1이 번갈아 나오는 0x55는 stuff bit가 거의 생기지 않는다. 둘째 줄은 버스에 나가는 앞의 40비트다.

CRC 함수에 "123456789"를 넣으면 CRC catalogue의 확인 값 0x059E가 나온다. 임의로 만든 표준 frame 20,000개의 길이도 can-utils의 `canframelen.c`가 계산한 값과 모두 같았다.

## 4. 오류 처리

### 4.1 오류의 종류

| 오류 | 검출하는 노드 | 조건 |
| :---: | :---: | --- |
| Bit error | 송신 | 보낸 값과 버스의 값이 다름. 중재 구간과 ACK slot에서 1을 보내고 0을 읽은 경우는 제외 |
| Stuff error | 수신, 송신 | Stuffing 구간에서 같은 값이 6비트 이어짐 |
| CRC error | 수신 | 계산한 CRC와 받은 CRC가 다름 |
| Form error | 수신, 송신 | Delimiter처럼 값이 고정된 자리에 다른 값이 있음 |
| ACK error | 송신 | ACK slot에서 0을 읽지 못함 |

_표 5. CAN의 다섯 가지 오류._

### 4.2 Error frame과 재전송

오류를 검출한 노드는 0을 6비트 연속으로 보낸다. 이것을 active error flag라고 한다. Bit stuffing 규칙을 어기는 신호이므로 다른 노드도 오류를 검출하고 자기 error flag를 보낸다. 결국 모든 노드가 같은 frame을 버린다.

![Error frame의 구조](/assets/img/comm-15-can-frame/error-frame.svg){: width="820" }
_그림 5. Active error flag로 시작하는 error frame과 재전송._

송신 노드는 같은 frame을 자동으로 다시 보낸다. 이때도 중재를 거치므로 더 작은 ID가 기다리고 있으면 그 frame이 먼저 나간다. Bosch의 규격은 추가 오류가 없을 때 오류 검출부터 다음 frame의 시작까지를 최대 29비트로 적고 있다. 500 kbit/s에서 58 µs다.

### 4.3 노드의 상태

노드는 송신 오류 카운터(TEC)와 수신 오류 카운터(REC)를 둔다. 송신 중 오류가 나면 TEC가 8 늘고, 성공하면 1 줄어든다. 수신 오류는 기본으로 REC를 1 늘린다.

| 상태 | 조건 | 동작 |
| :---: | :---: | --- |
| Error active | TEC와 REC가 127 이하 | 0 여섯 비트로 오류를 알림 |
| Error passive | TEC나 REC가 128 이상 | 1 여섯 비트로 알리므로 다른 노드의 frame을 깨지 못함 |
| Bus off | TEC가 256 이상 | 버스에 신호를 내지 못함 |

_표 6. 오류 카운터에 따른 노드 상태._

TEC가 0인 노드가 연속으로 송신에 실패하면 16번째에 error passive, 32번째에 bus off가 된다. 고장 난 노드 하나가 버스를 계속 막지 못하게 하는 기능이다. Bus off에서 돌아오려면 1이 11비트 연속으로 나오는 구간을 128번 확인해야 한다. ACK를 줄 노드가 없어서 생긴 오류는 error passive가 된 뒤에는 TEC를 늘리지 않으므로 bus off가 되지 않는다.

## 5. 우선순위와 지연

Frame은 전송 중에 끊기지 않는다. ID가 가장 작은 frame도 이미 전송 중인 frame이 끝날 때까지 기다린다. ID가 큰 frame은 그동안 새로 생긴 작은 ID의 frame도 모두 기다린다. 메시지 $$m$$의 최대 응답 시간 $$R_m$$은 송신을 요청한 뒤 전송이 끝날 때까지 걸리는 가장 긴 시간이다.

$$
w_m(q) = B_m + q\,C_m + I_m(q)
$$

$$
I_m(q) = \sum_{k \in hp(m)} \left\lceil \frac{w_m(q) + J_k + \tau_{bit}}{T_k} \right\rceil C_k
$$

$$
R_m = \max_{q} \left( J_m + w_m(q) - q\,T_m + C_m \right)
$$

| 기호 | 뜻 |
| :---: | --- |
| $$C$$ | Frame의 전송 시간. Stuff bit가 가장 많을 때의 값 |
| $$T$$ | 메시지의 주기 |
| $$J$$ | 송신 요청 시각의 흔들림 |
| $$\tau_{bit}$$ | 한 비트의 시간 |
| $$I_m(q)$$ | ID가 작은 메시지에 밀리는 시간 |
| $$hp(m)$$ | $$m$$보다 ID가 작은 메시지 |
| $$B_m$$ | $$m$$보다 ID가 큰 frame 중 가장 긴 전송 시간 |
| $$q$$ | 버스가 쉬지 않고 이어지는 구간에서 $$m$$이 몇 번째로 나가는지. 0부터 센다 |

_표 7. 응답 시간 식의 기호._

$$w_m(q)$$는 양쪽에 있으므로 작은 값에서 시작해 변하지 않을 때까지 되풀이해 구한다.

Davis 등은 기존 식이 첫 번째 전송($$q=0$$)만 계산해 값을 작게 구할 수 있음을 보였다. 125 kbit/s 버스의 예에서 메시지 C의 값이 달라진다.

| 메시지 | 우선순위 | 주기 | 전송 시간 | 기존 식 | 수정한 식 |
| :---: | :---: | :---: | :---: | :---: | :---: |
| A | 1 | 2.5 ms | 1 ms | 2 ms | 2 ms |
| B | 2 | 3.5 ms | 1 ms | 3 ms | 3 ms |
| C | 3 | 3.5 ms | 1 ms | 3 ms | 3.5 ms |

_표 8. 최대 응답 시간의 계산 예. 출처: Davis et al., 발표 자료._

C의 허용 시간이 3.25 ms라면 기존 식으로는 통과하지만 실제로는 넘을 수 있다. 이 계산에는 오류로 인한 재전송이 들어 있지 않다.

## 6. 데이터 해석

### 6.1 DBC의 신호 정의

CAN frame의 데이터는 바이트 열이고, 비트의 뜻은 DBC 파일에 적는다. cantools에 들어 있는 예제의 한 줄은 다음과 같다.

```text
BO_ 496 ExampleMessage: 8 PCM1
 SG_ Temperature : 0|12@0- (0.01,250) [229.52|270.47] "degK"  PCM1,FOO
```

| 항목 | 값 | 뜻 |
| :---: | :---: | :---: |
| `BO_ 496` | 0x1F0 | Frame의 ID(10진수) |
| `0` | 시작 비트 | 신호가 시작하는 위치 |
| `12` | 길이 | 비트 수 |
| `@0` | Motorola | Byte order. `@1`은 Intel |
| `-` | Signed | 부호가 있음. `+`는 부호 없음 |
| `(0.01,250)` | Scale, offset | 물리값으로 바꾸는 계수 |

_표 9. DBC 신호 정의의 항목._

확장 ID는 `BO_` 뒤의 숫자에 0x80000000을 더해 적는다. 물리값은 다음과 같이 구한다.

$$
\text{물리값} = \text{raw} \times \text{scale} + \text{offset}
$$

### 6.2 Byte order

DBC의 비트 번호는 Byte 0의 LSB가 0, MSB가 7이고 Byte 1은 8~15다. 시작 비트의 뜻은 byte order에 따라 다르다.

- **Intel(`@1`)**: 시작 비트가 신호의 LSB다. 비트 번호가 커지는 방향으로 읽는다.
- **Motorola(`@0`)**: 시작 비트가 신호의 MSB다. 바이트 안에서 번호가 작아지는 방향으로 읽고, 0번에 이르면 다음 바이트의 7번으로 간다.

![Motorola와 Intel의 비트 배치](/assets/img/comm-15-can-frame/byte-order.svg){: width="820" }
_그림 6. 시작 비트 0, 길이 12인 신호의 위치. 칸 위의 숫자는 비트 번호, s11은 신호의 MSB, s0은 LSB다._

같은 데이터에 두 byte order를 적용해 값을 비교한다.

```python
def extract(data: bytes, start: int, length: int, motorola: bool, signed: bool) -> int:
    raw = 0
    position = start
    for i in range(length):
        bit = (data[position // 8] >> (position % 8)) & 1
        if motorola:  # MSB부터
            raw = (raw << 1) | bit
            position = position + 15 if position % 8 == 0 else position - 1
        else:  # LSB부터
            raw |= bit << i
            position += 1
    if signed and (raw >> (length - 1)) & 1:
        raw -= 1 << length
    return raw


frame = bytes.fromhex("804A0F0000000000")
for name, motorola in (("Motorola", True), ("Intel", False)):
    raw = extract(frame, 0, 12, motorola, True)
    print(f"{name}: raw {raw}, {raw * 0.01 + 250:.2f} degK")
```

```cpp
#include <array>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>

namespace {

using float64_t = double;
static_assert(std::numeric_limits<float64_t>::is_iec559 && (sizeof(float64_t) == 8U), "float64_t must be 64-bit");

using Data = std::array<std::uint8_t, 8U>;

enum class ByteOrder : std::uint8_t { kMotorola, kIntel };

// 길이가 32비트보다 짧은 signed 신호를 읽는다.
[[nodiscard]] std::int32_t extract_signed(const Data& data, std::uint32_t start, std::uint32_t length, ByteOrder order) {
  std::uint32_t raw{0U};
  std::uint32_t position{start};
  for (std::uint32_t i{0U}; i < length; ++i) {
    const std::uint32_t byte{data.at(static_cast<std::size_t>(position / 8U))};
    const std::uint32_t bit{(byte >> (position % 8U)) & 1U};
    if (order == ByteOrder::kMotorola) {  // MSB부터
      raw = (raw << 1U) | bit;
      position = ((position % 8U) == 0U) ? (position + 15U) : (position - 1U);
    } else {  // LSB부터
      raw |= bit << i;
      ++position;
    }
  }
  std::int32_t value{static_cast<std::int32_t>(raw)};
  if (((raw >> (length - 1U)) & 1U) != 0U) {
    value -= static_cast<std::int32_t>(1U << length);
  }
  return value;
}

void print_temperature(const char* name, std::int32_t raw) {
  const float64_t temperature{(static_cast<float64_t>(raw) * 0.01) + 250.0};
  std::cout << name << ": raw " << raw << ", " << temperature << " degK\n";
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    constexpr Data kFrame{0x80U, 0x4AU, 0x0FU, 0U, 0U, 0U, 0U, 0U};
    std::cout << std::fixed << std::setprecision(2);
    print_temperature("Motorola", extract_signed(kFrame, 0U, 12U, ByteOrder::kMotorola));
    print_temperature("Intel", extract_signed(kFrame, 0U, 12U, ByteOrder::kIntel));
  } catch (...) {
    status = 1;
  }
  return status;
}
```

```text
Motorola: raw 592, 255.92 degK
Intel: raw -1408, 235.92 degK
```

Motorola로 읽은 255.92는 cantools 문서의 해석 결과와 같다. Byte order를 바꿔 읽어도 오류가 나지 않고 다른 값이 나온다. 물리적으로 가능한 범위의 값이 나올 수도 있으므로 값의 범위만으로는 잘못을 알 수 없다.

### 6.3 ISO-TP

Frame 하나에 담기지 않는 데이터는 ISO-TP(ISO 15765-2)로 나눠 보낸다. 진단 통신인 UDS가 주로 사용한다. 각 frame의 앞 1~3바이트에 종류와 길이를 적는다.

| Frame | 첫 바이트 | 이어지는 값 | 데이터 |
| :---: | :---: | :---: | :---: |
| Single(SF) | `0x0L` | – | 최대 7바이트 |
| First(FF) | `0x1L` | 길이의 하위 8비트 | 6바이트 |
| Consecutive(CF) | `0x2N` | – | 최대 7바이트 |
| Flow control(FC) | `0x3S` | Block size, STmin | – |

_표 10. 일반 주소 방식의 ISO-TP frame. L은 길이, N은 순번, S는 수신 상태(0 계속, 1 대기, 2 넘침)다._

```mermaid
sequenceDiagram
  participant T as 보내는 쪽
  participant R as 받는 쪽
  T->>R: FF 10 0F + 데이터 6바이트
  R->>T: FC 30 00 0A
  T->>R: CF 21 + 데이터 7바이트
  Note over T,R: 10 ms 이상 간격
  T->>R: CF 22 + 데이터 2바이트
```
_그림 7. 15바이트(0x00F)를 보내는 순서._

- **Block size**: FC 하나를 받고 이어서 보낼 CF의 수다. 0이면 끝까지 보낸다.
- **STmin**: CF 사이의 최소 간격이다. 0x00~0x7F는 0~127 ms, 0xF1~0xF9는 100~900 µs다.
- **순번**: 1부터 시작해 15 다음에 0으로 돌아간다. 순번이 건너뛰면 수신 쪽이 데이터를 버린다.

12비트 길이로 최대 4,095바이트를 나타낸다. 이 크기를 보내려면 FF 하나와 CF 585개가 필요하다. FF의 길이를 0으로 두고 뒤의 4바이트에 길이를 적으면 더 긴 데이터도 보낼 수 있다.

## 7. 표준과 적합성 시험

CAN을 정의하는 표준은 ISO 11898이고, 제품이 이 표준대로 동작하는지 시험하는 방법은 ISO 16845가 정한다.

| 대상 | 정의하는 표준 | 시험하는 표준 |
| :---: | :---: | :---: |
| Controller | ISO 11898-1 | ISO 16845-1 |
| High-speed transceiver | ISO 11898-2 | ISO 16845-2 |

_표 11. CAN의 정의 표준과 시험 표준._

ISO 11898-1은 frame과 중재, 오류 처리, 비트 타이밍을, ISO 11898-2는 버스의 전압과 transceiver의 특성을 정한다. ISO 11898-1:2024는 CAN, CAN FD, CAN XL을 함께 정의한다. 저속 fault-tolerant 방식의 물리 계층은 ISO 11898-3에 따로 있다.

### 7.1 Controller의 시험

ISO 16845-1:2016은 CAN과 CAN FD의 controller를 시험한다. 시험 장비(lower tester)가 시험 대상과 frame을 주고받으면서 오류를 넣거나 비트 길이를 바꾸고, 반응이 ISO 11898-1과 같은지 판정한다. 시험은 수신, 송신, 송수신의 세 유형으로 나뉘고, 유형마다 다음 여덟 분류가 있다.

| 분류 | 확인하는 내용 | 관련 절 |
| :---: | :---: | :---: |
| 1. 정상 frame | ID, DLC, stuff bit의 처리 | 2.2, 3.2 |
| 2. 오류 검출 | Bit, stuff, CRC, form error의 검출 | 4.1 |
| 3. Active error frame | Error flag와 delimiter의 처리 | 4.2 |
| 4. Overload frame | Overload frame의 처리 | – |
| 5. Error passive와 bus off | 상태별 동작 | 4.3 |
| 6. 오류 카운터 | TEC와 REC의 증가와 감소 | 4.3 |
| 7. CAN 비트 타이밍 | Sample point와 동기화 | – |
| 8. CAN FD 비트 타이밍 | 데이터 구간의 sample point와 동기화 | – |

_표 12. ISO 16845-1:2016의 시험 분류._

### 7.2 Transceiver의 시험

ISO 16845-2:2018은 ISO 11898-2:2016의 transceiver를 시험한다. Datasheet에 적어야 하는 값을 확인하는 정적 시험과 실제 신호로 동작을 확인하는 동적 시험이 있다. 동적 시험에는 버스 신호로 깨어나는 wake-up과, 정한 ID의 frame에만 깨어나는 selective wake-up이 들어 있다.

두 표준은 controller와 transceiver를 각각 시험한다. 실제 버스의 종단저항, stub 길이, 노드 사이의 비트 타이밍 설정은 시험 대상이 아니므로 네트워크에서 따로 확인한다.

## 정리

- CAN frame은 받는 주소 대신 ID를 싣고, ID가 작은 frame이 중재에서 이긴다.
- 같은 값 5비트 뒤에 반대 비트를 넣으므로 frame의 길이는 데이터에 따라 달라진다.
- 오류가 나면 error flag로 모든 노드가 frame을 버리고 송신 노드가 자동으로 다시 보낸다.
- ID가 큰 frame의 지연은 작은 ID의 주기와 전송 시간으로 계산한다.
- 신호를 읽을 때는 DBC의 시작 비트, 길이, byte order, 부호, scale, offset을 모두 적용한다.
- CAN은 ISO 11898이 정의하고, controller와 transceiver가 이를 지키는지는 ISO 16845로 시험한다.

## 참고 자료

- Robert Bosch GmbH, CAN Specification 2.0, 1991: <https://web.archive.org/web/2020/http://esd.cs.ucr.edu/webres/can20.pdf>
- ISO 11898-1:2024, CAN — Part 1: Data link layer and physical coding sublayer: <https://www.iso.org/standard/86384.html>
- ISO 11898-2:2026, CAN — Part 2: High-speed physical medium attachment (PMA) sublayer: <https://www.iso.org/standard/90697.html>
- ISO 16845-1:2016, CAN conformance test plan — Part 1: Data link layer and physical signalling: <https://www.iso.org/standard/59166.html>
- ISO 16845-2:2018, CAN conformance test plan — Part 2: High-speed medium access unit: <https://www.iso.org/standard/69841.html>
- CAN in Automation, History of CAN technology: <https://www.can-cia.org/can-knowledge/history-of-can-technology>
- CAN in Automation, CAN CC: <https://www.can-cia.org/can-knowledge/can-cc>
- Texas Instruments, Introduction to the Controller Area Network(SLOA101B): <https://www.ti.com/lit/an/sloa101b/sloa101b.pdf>
- CRC catalogue, CRC-15/CAN: <https://reveng.sourceforge.io/crc-catalogue/1-15.htm>
- can-utils, canframelen.c: <https://github.com/linux-can/can-utils/blob/master/canframelen.c>
- R. I. Davis, A. Burns, R. J. Bril, J. J. Lukkien, "Controller Area Network (CAN) schedulability analysis: Refuted, revisited and revised," Real-Time Systems 35, 2007: <https://doi.org/10.1007/s11241-007-9012-7>
- R. I. Davis et al., 위 논문의 발표 자료: <https://www-users.cs.york.ac.uk/rd17/papers/UpdatedCANPresentation.pdf>
- cantools 문서와 예제 DBC: <https://github.com/cantools/cantools>
- Linux kernel, ISO 15765-2(ISO-TP): <https://docs.kernel.org/networking/iso15765-2.html>

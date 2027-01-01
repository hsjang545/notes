---
title: "zenoh-pico를 이용한 MCU의 Zenoh 통신"
description: "MCU에서 Zenoh로 데이터를 주고받는 C 라이브러리 zenoh-pico의 구조와 연결 방식, 발행·구독 코드, 메시지 크기와 연결 끊김에 대한 실행 결과."
date: 2026-12-26 17:10:00 +0900
categories: [통신, 차량용 통신]
group: 미들웨어
tags: [zenoh, zenoh-pico, mcu, sdv, pub-sub, zephyr, freertos]
series: comm
series_order: 12
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: zenoh-pico의 구조와 연결 방식, 사용할 때의 제한을 설명한다.
> - **대상**: MCU나 소형 제어기의 데이터를 Linux 컴퓨터, ROS 2와 주고받으려는 사람
> - **다루는 내용**
>   1. **개요**: Zenoh와 zenoh-pico의 관계
>   2. **연결 방식**: Client와 peer, 지원하는 전송
>   3. **발행과 구독**: C++ 발행 코드와 Python 수신 코드
>   4. **동작 확인**: 연결 끊김, 메시지 크기, 선로로 나가는 크기
>   5. **MCU 적용**: 지원 플랫폼과 줄일 수 있는 기능
> - **기준 환경**: zenoh-pico 1.10.2, eclipse-zenoh(Python) 1.10.2. Core Ultra 5 125H, Ubuntu 22.04.5(WSL2)에서 실행했으며 MCU 보드에서는 시험하지 않음
{: .prompt-summary }

## 1. 개요

Zenoh는 Eclipse 재단의 오픈소스 통신 프로토콜이다. `vehicle/wheel/speed`처럼 `/`로 나눈 이름(key expression)에 데이터를 발행하고, 구독하는 쪽은 `vehicle/wheel/**`처럼 범위를 지정한다. 발행·구독 외에 값을 물어보고 답을 받는 query도 같은 이름으로 처리한다.

기본 구현은 Rust로 작성되어 있고 C, C++, Python에서 쓸 수 있다. zenoh-pico는 같은 프로토콜을 C로 다시 구현한 라이브러리로, 운영체제가 작거나 메모리가 적은 장치를 대상으로 한다. 두 구현은 서로 통신한다. 이름 규칙과 메시지 구조는 [Zenoh의 구조와 통신 절차]({% post_url 2026-12-26-comm-19-zenoh %})에서 다룬다.

| 항목 | Zenoh(Rust 구현) | zenoh-pico |
| :---: | :---: | :---: |
| 대상 | PC, 차량용 컴퓨터, 서버 | MCU, 소형 제어기 |
| 언어 | Rust. C, C++, Python 등에서 사용 | C |
| Router 역할 | 가능 | 불가. Client나 peer로 동작 |
| 기능 선택 | 설정 파일 | 주로 컴파일할 때 `Z_FEATURE_*`로 선택 |
| 라이선스 | EPL-2.0 또는 Apache-2.0 | EPL-2.0 또는 Apache-2.0 |

_표 1. 두 구현의 차이._

## 2. 연결 방식

### 2.1 Client와 peer

```mermaid
flowchart LR
  subgraph Z["Zone 제어기"]
    A["MCU<br/>zenoh-pico (client)"]
    B["MCU<br/>zenoh-pico (client)"]
  end
  A -->|TCP| R["Zenoh router"]
  B -->|TCP| R
  R --- C["중앙 컴퓨터<br/>Zenoh 응용"]
  R --- D["다른 네트워크의 router"]
```
_그림 1. MCU를 client로 연결한 구성._

| 방식 | 연결 상대 | 사용하는 경우 |
| :---: | :---: | --- |
| Client | Router 하나 | 상대가 많거나 다른 네트워크에 있을 때. MCU는 router와의 연결 하나만 유지한다 |
| Peer, UDP multicast | 같은 multicast 주소를 쓰는 장치 | Router 없이 같은 네트워크 안에서 주고받을 때 |
| Peer, unicast | 주소를 지정한 장치 | 정해진 두 장치를 직접 이을 때 |

_표 2. zenoh-pico의 연결 방식._

기본값은 client다. 주소를 지정하지 않으면 multicast(224.0.0.224, UDP 7446)로 router를 찾는다. 네트워크 구성이 고정된 장치에서는 주소를 지정하면 이 탐색 과정이 필요 없다.

### 2.2 전송

| 전송 | 1.10.2 기본 빌드 | 비고 |
| :---: | :---: | --- |
| TCP | 켜짐 | Client 연결에 주로 사용 |
| UDP unicast, multicast | 켜짐 | Multicast는 peer끼리 통신할 때 사용 |
| TLS | 꺼짐 | Mbed TLS 필요 |
| Serial(UART) | 꺼짐 | 네트워크가 없는 MCU를 router에 직접 연결 |
| Raw Ethernet | 꺼짐 | IP 없이 Ethernet frame으로 전송 |

_표 3. 주요 전송과 기본값._

CAN은 목록에 없다. CAN으로 들어온 신호는 MCU나 컴퓨터의 프로그램이 읽어 Zenoh로 다시 발행해야 한다.

## 3. 발행과 구독

### 3.1 설치

```bash
git clone --branch 1.10.2 --depth 1 https://github.com/eclipse-zenoh/zenoh-pico
cmake -S zenoh-pico -B zenoh-pico/build -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF
cmake --build zenoh-pico/build -j4
python3 -m pip install eclipse-zenoh==1.10.2
```

### 3.2 C++ 발행 코드

순번과 속도를 8바이트로 묶어 100 ms마다 발행한다. zenoh-pico는 C 라이브러리지만 C++에서도 같은 함수를 쓴다. `z_open`은 router에 연결하지 못하면 오류를 돌려주므로 1초 간격으로 다시 시도한다.

```cpp
// 사용법: ./pub tcp/<router 주소>:7447
#include <array>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
#include <thread>

#include <zenoh-pico.h>

namespace {

constexpr std::size_t kPayloadSize{8U};
constexpr std::uint32_t kMessages{20U};
constexpr std::uint32_t kOpenAttempts{5U};

void check(const z_result_t result, const std::string& what) {
  if (result != Z_OK) {
    throw std::runtime_error{what + " failed: " + std::to_string(static_cast<std::int32_t>(result))};
  }
}

// 순번과 속도 [0.01 km/h]를 little-endian uint32 두 개로 넣는다
[[nodiscard]] std::array<std::uint8_t, kPayloadSize> encode(const std::uint32_t count, const std::uint32_t speed) {
  std::array<std::uint8_t, kPayloadSize> bytes{};
  for (std::size_t i{0U}; i < 4U; ++i) {
    bytes[i] = static_cast<std::uint8_t>((count >> (8U * i)) & 0xFFU);
    bytes[i + 4U] = static_cast<std::uint8_t>((speed >> (8U * i)) & 0xFFU);
  }
  return bytes;
}

[[nodiscard]] z_owned_session_t open_session(const std::string& router) {
  z_owned_session_t session{};
  z_result_t result{Z_OK};
  for (std::uint32_t attempt{0U}; attempt < kOpenAttempts; ++attempt) {
    z_owned_config_t config{};
    check(z_config_default(&config), "config");
    check(zp_config_insert(z_loan_mut(config), Z_CONFIG_MODE_KEY, Z_CONFIG_MODE_CLIENT), "mode");
    check(zp_config_insert(z_loan_mut(config), Z_CONFIG_CONNECT_KEY, router.c_str()), "endpoint");
    result = z_open(&session, z_move(config), nullptr);
    if (result == Z_OK) {
      break;
    }
    std::this_thread::sleep_for(std::chrono::seconds{1});
  }
  check(result, "open");
  return session;
}

void run(const std::string& router) {
  z_owned_session_t session{open_session(router)};
  z_view_keyexpr_t key{};
  check(z_view_keyexpr_from_str(&key, "vehicle/wheel/speed"), "key");
  z_owned_publisher_t publisher{};
  check(z_declare_publisher(z_loan(session), &publisher, z_loan(key), nullptr), "publisher");

  for (std::uint32_t count{0U}; count < kMessages; ++count) {
    const std::array<std::uint8_t, kPayloadSize> bytes{encode(count, 5000U + count)};
    z_owned_bytes_t payload{};
    check(z_bytes_copy_from_buf(&payload, bytes.data(), bytes.size()), "payload");
    check(z_publisher_put(z_loan(publisher), z_move(payload), nullptr), "put");
    std::this_thread::sleep_for(std::chrono::milliseconds{100});
  }
  z_drop(z_move(publisher));
  z_drop(z_move(session));
}

[[nodiscard]] std::int32_t run_and_report(const std::string& router) {
  std::int32_t status{1};
  try {
    run(router);
    status = 0;
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
  }
  return status;
}

}  // namespace

int main(int argc, char* argv[]) {
  std::int32_t status{1};
  try {
    status = run_and_report((argc > 1) ? argv[1] : "tcp/127.0.0.1:7447");
  } catch (...) {
    status = 1;
  }
  return status;
}
```

```bash
g++ -std=c++17 -O2 pub.cpp -o pub -DZENOH_LINUX \
  -Izenoh-pico/include -Izenoh-pico/build/include \
  -Lzenoh-pico/build/lib -lzenohpico -lpthread -lrt
```

`z_owned_`로 시작하는 객체는 만든 쪽이 `z_drop`으로 해제한다. `z_move`로 넘긴 객체는 받은 함수가 해제하므로 다시 쓰지 않는다. 이 예제는 PC에서 오류 문구를 만들기 위해 `std::string`을 쓰므로 MISRA C++:2023의 동적 메모리 권고(21.6.1)를 지키지 않는다. MCU에 옮길 때는 고정 크기 문자열과 반환값으로 바꾼다.

### 3.3 Python 수신 코드

Python 쪽이 router 역할까지 하도록 설정하면 `zenohd`를 따로 설치하지 않고 시험할 수 있다.

```python
import struct
import sys
import time

import zenoh


def on_sample(sample: zenoh.Sample) -> None:
    count, speed = struct.unpack("<II", sample.payload.to_bytes())
    print(f"{sample.key_expr} #{count} {speed / 100:.2f} km/h", flush=True)


endpoint = sys.argv[1] if len(sys.argv) > 1 else "tcp/127.0.0.1:7447"
config = zenoh.Config()
config.insert_json5("mode", '"router"')
config.insert_json5("listen/endpoints", f'["{endpoint}"]')
with zenoh.open(config) as session:
    session.declare_subscriber("vehicle/wheel/**", on_sample)
    time.sleep(6)
```

수신 프로그램을 먼저 실행하고 발행 프로그램을 실행하면 20개가 모두 도착한다.

```text
vehicle/wheel/speed #0 50.00 km/h
vehicle/wheel/speed #1 50.01 km/h
vehicle/wheel/speed #2 50.02 km/h
...
vehicle/wheel/speed #19 50.19 km/h
```

Zenoh는 payload의 형식을 정하지 않는다. DDS의 IDL이나 SOME/IP의 서비스 정의처럼 타입을 맞춰 주는 절차가 없으므로 byte 순서, 단위, 버전을 별도 문서나 Protocol Buffers 같은 형식으로 정한다.

## 4. 동작 확인

3장의 코드와 아래 시험은 다음 환경에서 실행했다. Router, 발행, 구독 프로그램을 모두 한 컴퓨터에서 실행했다.

| 구분 | 항목 | 값 |
| :---: | :---: | --- |
| 컴퓨터 | CPU | Intel Core Ultra 5 125H, 14코어 18스레드 |
| | 메모리 | 32 GB LPDDR5X-7467. WSL2에 15 GiB 할당 |
| 운영체제 | Windows | Windows 11 Pro 26H2, build 26300 |
| | WSL2 | WSL 2.6.3, kernel 6.6.87.2, 논리 프로세서 18개 |
| | Linux | Ubuntu 22.04.5 LTS |
| 소프트웨어 | Zenoh | zenoh-pico 1.10.2, eclipse-zenoh(Python) 1.10.2 |
| | 컴파일러 | GCC 11.4.0 |
| | Python | 3.10.12 |

_표 4. 시험 환경._

### 4.1 Router가 없거나 끊길 때

| 상황 | 결과 |
| :---: | --- |
| Router가 없는 상태에서 `z_open` 호출 | 오류 −102를 돌려주고 끝난다. 재시도는 응용에서 처리한다 |
| 발행 중에 router를 껐다가 다시 켬 | 프로그램을 다시 시작하지 않아도 연결되고, 이후 메시지가 도착한다 |
| 끊긴 동안 발행한 메시지 | 재연결 뒤에도 도착하지 않는다. 이때 예제 프로그램에는 오류가 표시되지 않았다 |

_표 5. `z_pub` 예제와 위 코드로 확인한 결과._

자동 재연결은 `Z_FEATURE_AUTO_RECONNECT`가 켜져 있을 때 동작하며 기본값은 켜짐이다. 끊긴 구간을 알아야 하면 3.2절처럼 메시지에 순번을 넣고 수신 쪽에서 빠진 번호를 센다.

### 4.2 받을 수 있는 메시지 크기

기본 빌드의 `z_sub` 예제에 크기를 바꿔 가며 메시지를 보냈다.

| Payload | 1,000 B | 2,000 B | 4,000 B | 4,090 B | 5,000 B | 20,000 B |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 수신 | 됨 | 됨 | 됨 | 안 됨 | 안 됨 | 안 됨 |

_표 6. 기본 빌드의 메시지 크기별 수신 여부._

나뉘어 온 메시지를 다시 합치는 버퍼의 크기가 `FRAG_MAX_SIZE`이고 기본값은 4,096바이트다. 이름과 헤더도 버퍼에 들어가므로 payload의 한계는 이보다 작다. 받지 못한 메시지에 대한 오류는 출력되지 않았고, 이후의 작은 메시지는 정상으로 도착했다. 더 큰 메시지를 받으려면 버퍼를 늘려 빌드한다.

```bash
cmake -S zenoh-pico -B zenoh-pico/build -DFRAG_MAX_SIZE=65536 -DBATCH_UNICAST_SIZE=8192
```

이 설정으로 빌드하면 20,000바이트 메시지도 도착했다. 버퍼가 커지는 만큼 RAM을 더 쓴다. 카메라 영상이나 point cloud처럼 큰 데이터는 Rust 구현이나 DDS를 쓰는 컴퓨터에서 처리한다.

### 4.3 선로로 나가는 크기

3.2절의 코드가 8바이트 payload를 보낼 때 `strace`로 본 송신 데이터는 16바이트였다. TCP와 IP 헤더는 제외한 값이다.

```text
0e 00  25 15 5d 01 01  08  13 00 00 00 9b 13 00 00
길이   헤더            payload 길이와 payload
```

앞의 2바이트는 뒤에 오는 길이(14)이고, `08` 다음의 8바이트가 순번 19와 속도 5,019다. 메시지에 `vehicle/wheel/speed`라는 이름은 들어 있지 않다. Publisher를 선언할 때 이름을 번호로 등록하고, 데이터에는 번호만 넣는다. DDS, SOME/IP와 비교한 값은 [차량 내부 통신 CAN, CAN FD, SOME/IP, DDS, Zenoh의 비교]({% post_url 2026-12-26-comm-13-in-vehicle-protocols %})에서 다룬다.

### 4.4 공개된 지연 측정

Liang 등(2023)은 64바이트 메시지를 왕복시켜 지연을 측정했다. 같은 표의 zenoh-pico는 UDP multicast를 썼다.

| 조건 | zenoh-pico | Zenoh(peer) | Cyclone DDS | ping |
| :---: | :---: | :---: | :---: | :---: |
| 컴퓨터 한 대 | 5 µs | 10 µs | 8 µs | 1 µs |
| 100 Gbit/s Ethernet | 13 µs | 16 µs | 38 µs | 7 µs |

_출처: Liang et al., 2023, 표 2와 표 3. Ryzen 7 5800X, Ubuntu 20.04._

zenoh-pico도 서버용 CPU에서 측정했으므로 MCU의 지연으로 볼 수 없다. 저자 중 한 명은 Zenoh 개발사 소속이다.

## 5. MCU 적용

### 5.1 지원 플랫폼

공식 저장소는 Zephyr(3.7 이상), FreeRTOS-Plus-TCP, ESP-IDF, Arduino(ESP32), Mbed OS, OpenCR, Raspberry Pi Pico, STM32 ThreadX용 구현과 예제를 제공한다. 목록에 없는 RTOS에서는 메모리 할당, mutex, task, 시계, 소켓 함수를 `zenoh-pico/system`의 형식에 맞춰 구현한다. AUTOSAR Classic OS는 목록에 없다.

### 5.2 코드 크기

쓰지 않는 기능을 제외하면 실행 파일이 작아진다. 다음은 `z_pub` 예제를 x86-64에서 크기 최적화(`MinSizeRel`, `--gc-sections`)로 빌드한 결과다.

| 빌드 | 코드와 상수(text) | 초기화된 데이터(data) |
| :---: | :---: | :---: |
| 기본 기능 전체 | 376,093 B | 1,168 B |
| TCP client 발행·구독만 | 250,074 B | 1,048 B |

_표 7. `size`로 본 실행 파일의 크기. ARM MCU의 크기는 명령어와 C 라이브러리가 달라 따로 빌드해 확인해야 한다._

제외한 기능은 query, queryable, liveliness, scouting, UDP, multicast, matching, unicast peer, fragmentation이다. Fragmentation을 제외하면 `BATCH_UNICAST_SIZE`(기본 2,048바이트)보다 큰 메시지를 보내거나 받을 수 없다.

### 5.3 적용 전에 확인할 것

| 항목 | 확인할 내용 |
| :---: | --- |
| 메모리 | Zenoh가 쓰는 heap과 task stack. 송수신 버퍼 크기를 바꾼 뒤 다시 측정 |
| 동작 시간 | 수신 callback은 읽기 task에서 실행되므로 오래 걸리는 작업은 다른 task로 넘김 |
| 끊김 처리 | 마지막 수신 시각을 확인해 오래된 값을 쓰지 않게 함 |
| 보안 | 기본 TCP는 암호화와 인증이 없음. TLS와 router의 접근 제어 사용 여부 결정 |
| 기능안전 | 안전 관련 신호에 쓰려면 CRC, 순번, timeout을 응용에서 확인하고 적용 규격의 요구사항을 따로 검토 |

_표 8. MCU에 적용하기 전에 확인할 항목._

## 정리

- zenoh-pico는 Zenoh 프로토콜의 C 구현이며, MCU는 보통 client로 router에 연결한다.
- Router가 없으면 `z_open`이 실패하므로 재시도 코드를 넣는다. 끊긴 동안의 메시지는 다시 오지 않는다.
- 1.10.2 기본 빌드는 4,000바이트 메시지를 받았고 4,090바이트부터 받지 못했다. 크기는 `FRAG_MAX_SIZE`로 바꾼다.
- 8바이트 payload는 TCP payload 기준 16바이트로 전송됐다.
- Payload의 형식은 정해 주지 않으므로 byte 순서와 버전을 따로 정한다.

## 참고 자료

- Eclipse zenoh-pico 1.10.2: <https://github.com/eclipse-zenoh/zenoh-pico/tree/1.10.2>
- Zenoh 문서, Deployment: <https://zenoh.io/docs/getting-started/deployment/>
- W.-Y. Liang, Y. Yuan, H.-J. Lin, "A Performance Study on the Throughput and Latency of Zenoh, MQTT, Kafka, and DDS," 2023: <https://arxiv.org/abs/2303.09419>

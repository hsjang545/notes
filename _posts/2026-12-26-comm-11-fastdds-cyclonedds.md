---
title: "ROS 2의 Fast DDS와 Cyclone DDS 선택 기준"
description: "ROS 2의 Fast DDS와 Cyclone DDS를 센서와 토픽, 우선순위별로 고르는 기준. 메시지 크기별 왕복 시간 측정 결과와 shared memory 설정."
date: 2026-12-26 16:00:00 +0900
categories: [ROS 2, DDS와 시간]
tags: [ros2, dds, fastdds, cyclonedds, rmw, shared-memory, latency]
series: comm
series_order: 11
---

> **이 글의 내용**
>
> - **목적**: 센서, 토픽, 우선순위에 따라 Fast DDS와 Cyclone DDS를 고르는 기준을 설명한다.
> - **대상**: ROS 2에서 쓸 DDS 구현을 정하는 사람
> - **다루는 내용**
>   1. **선택 기준**: 우선순위별, 센서와 토픽별
>   2. **상세 비교**: 기본 설정, 배포판별 지원
>   3. **왕복 시간 측정**: 320 B부터 6.2 MB까지
>   4. **설정과 확인**: 구현 변경, shared memory 크기
> - **기준 환경**: Core Ultra 5 125H, Ubuntu 22.04.5(WSL2), ROS 2 Humble, Fast DDS 2.6.11, Cyclone DDS 0.10.5. 모두 한 컴퓨터 안에서 측정함. 전체 사양은 3.1절
{: .prompt-summary }

## 1. 선택 기준

두 구현의 차이는 1 MB 이상의 메시지에서 커진다. 300 KB 이하에서는 왕복 시간 중앙값의 차이가 0.1 ms 안팎이라 속도 외의 조건으로 고른다.

이 글에서 "SHM 64 MB"는 shared memory segment를 기본 512 KB에서 64 MB로 늘린 Fast DDS다. 설정 파일은 4.2절에 있다.

### 1.1 우선순위별

| 우선순위 | 선택 | 근거 |
| :---: | :---: | --- |
| 큰 메시지의 지연 | Fast DDS, SHM 64 MB | 2 MB의 최대 왕복 시간이 8~11 ms. Cyclone DDS는 13~210 ms |
| 메모리와 CPU 절약 | Cyclone DDS | 1 KB 시험에서 프로세스의 RSS가 12 MB. Fast DDS는 21 MB, SHM 64 MB는 1 MB 시험에서 90 MB |
| 관리자 권한 없이 적용 | Fast DDS, SHM 64 MB | Cyclone DDS로 큰 메시지를 보내려면 kernel의 수신 버퍼를 늘려야 한다 |
| 유실된 메시지의 빠른 재전송 | Cyclone DDS | Heartbeat 주기가 100 ms 기준. Fast DDS는 3 s라 직접 줄여야 한다 ([ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})) |
| 네트워크 인터페이스 고정 | Cyclone DDS | 인터페이스 이름을 한 줄로 지정한다 |
| 설정 오류의 조기 발견 | Cyclone DDS | 설정 파일을 읽지 못하면 노드가 시작하지 않는다. Fast DDS 2.6은 기본 설정으로 계속 실행된다 |
| 추가 설치 없음 | Fast DDS | Humble, Jazzy, Kilted의 기본 구현 |

_표 1. 우선순위에 따른 선택._

### 1.2 센서와 토픽별

| 구분 | 토픽 | 크기와 주기의 예 | 선택 | 이유 |
| :---: | :---: | :---: | :---: | --- |
| 센서 | IMU, GNSS, 휠 속도 | 320 B, 200 Hz | 둘 다 가능 | 중앙값이 모두 0.3 ms 이하 |
| | Radar 객체 목록 | 수~수십 KB, 20 Hz | 둘 다 가능 | 100 KB까지 차이가 작다 |
| | 압축 영상 | 300 KB, 30 Hz | 둘 다 가능 | 중앙값이 모두 1 ms 안팎 |
| | LiDAR point cloud | 2 MB, 10 Hz | Fast DDS, SHM 64 MB | 중앙값은 Cyclone DDS와 비슷하고 최댓값이 짧다 |
| | 비압축 영상 | 6.2 MB, 10 Hz | Fast DDS, SHM 64 MB | Cyclone DDS는 최댓값이 109~928 ms |
| 시스템 | TF, 차량 상태, 제어 명령 | 1 KB 이하, 100 Hz | 둘 다 가능 | 왕복 0.3~0.4 ms |
| | 지도 | 수 MB, 시작할 때 한 번 | 둘 다 가능 | 한 번만 받으므로 수십 ms의 차이가 문제 되지 않는다 |
| | 서비스, action, 파라미터 | – | 서버와 같은 구현 | 구현이 다르면 동작하지 않는다 |

_표 2. 센서와 토픽에 따른 선택. 크기는 메시지 형식과 해상도에 따라 다르다._

토픽마다 구현을 따로 정할 수는 없다. 구현은 프로세스 단위로 정해지고, 섞어 쓰면 서비스가 동작하지 않고 큰 토픽이 빠진다 ([ROS 2에서 Fast DDS와 Cyclone DDS 혼용]({% post_url 2026-12-26-comm-14-mixed-rmw %})). 따라서 **시스템에서 가장 큰 토픽을 기준으로 하나를 정한다.** 카메라나 LiDAR의 원본 데이터를 노드끼리 주고받으면 Fast DDS에 SHM 64 MB를 적용하고, 작은 메시지만 오가는 소형 컴퓨터라면 Cyclone DDS를 쓴다.

다른 컴퓨터로 보내는 토픽은 shared memory를 쓰지 못한다. 이때는 구현보다 QoS, 대역폭, 수신 버퍼의 영향이 크며, 설정 방법은 [ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})에서 설명한다.

## 2. 상세 비교

### 2.1 기본 설정

| 구분 | 항목 | Fast DDS 2.6 | Cyclone DDS 0.10 |
| :---: | :---: | :---: | :---: |
| 전송 | 같은 컴퓨터 | Shared memory | UDP |
| | 다른 컴퓨터 | UDP | UDP |
| | Shared memory 사용 | 기본으로 켜짐. Segment 512 KB | iceoryx를 연결해 설정해야 함 |
| 네트워크 | 사용하는 인터페이스 | 사용 가능한 전체 | 스스로 고른 하나 |
| | UDP datagram의 최대 크기 | 65,500 B | 14,720 B |
| | Heartbeat 주기 | 3 s | 100 ms 기준으로 조절 |
| 설정 | 설정 파일 변수 | `FASTRTPS_DEFAULT_PROFILES_FILE` | `CYCLONEDDS_URI` |
| | 파일 경로가 틀릴 때 | 기본 설정으로 동작 | 노드 시작 실패 |
| 개발 | 관리 | eProsima | Eclipse 재단 |
| | 라이선스 | Apache-2.0 | EPL-2.0 또는 EDL-1.0 |

_표 3. 기본 설정의 차이. ROS 2의 RMW를 통해 사용할 때를 기준으로 한다._

두 구현이 함께 따르는 RTPS의 메시지와 discovery 절차는 [DDS와 RTPS의 구조]({% post_url 2026-12-26-comm-18-dds-rtps %})에서 다룬다.

### 2.2 배포판별 지원

| ROS 2 | Fast DDS | Cyclone DDS | 기본 구현 |
| :---: | :---: | :---: | :---: |
| Galactic | Tier 1 | Tier 1 | Cyclone DDS |
| Humble | Tier 1, 2.6 | Tier 1, 0.10 | Fast DDS |
| Jazzy | Tier 1, 2.14 | Tier 1, 0.10 | Fast DDS |
| Kilted | Tier 1, 3.2 | Tier 1, 0.10 | Fast DDS |

_표 4. 배포판별 버전과 기본 구현._

Kilted에서는 DDS가 아닌 `rmw_zenoh_cpp`도 Tier 1이다. DDS와 Zenoh는 [차량 내부 통신 CAN, CAN FD, SOME/IP, DDS, Zenoh의 비교]({% post_url 2026-12-26-comm-13-in-vehicle-protocols %})에서 비교한다.

## 3. 왕복 시간 측정

### 3.1 환경과 조건

한 프로세스가 `UInt8MultiArray`를 보내고 다른 프로세스가 그대로 돌려보낸다. 표의 값은 보낸 뒤 다시 받기까지의 시간으로, 한 방향의 지연이 아니다.

| 구분 | 항목 | 값 |
| :---: | :---: | --- |
| 컴퓨터 | CPU | Intel Core Ultra 5 125H, 14코어 18스레드 |
| | 메모리 | 32 GB LPDDR5X-7467. WSL2에 15 GiB 할당 |
| 운영체제 | Windows | Windows 11 Pro 26H2, build 26300 |
| | WSL2 | WSL 2.6.3, kernel 6.6.87.2, 논리 프로세서 18개 |
| | Linux | Ubuntu 22.04.5 LTS |
| 소프트웨어 | ROS 2 | Humble, rclcpp 16.0.18 |
| | Fast DDS | 2.6.11, rmw_fastrtps_cpp 6.2.10 |
| | Cyclone DDS | 0.10.5, rmw_cyclonedds_cpp 1.3.4 |
| | 컴파일러 | GCC 11.4.0, C++17, Release |
| 시스템 설정 | UDP 버퍼 | `rmem_max`, `rmem_default`, `wmem_max` 모두 212,992 B(기본값) |
| | Shared memory | `/dev/shm` 7.7 GB |
| | CPU | 코어 고정과 실시간 우선순위를 쓰지 않음 |
| 시험 | QoS | RELIABLE, KEEP_LAST 10 |
| | 반복 | 조건마다 3초씩 3회 |

_표 5. 측정 환경과 조건._

WSL2는 가상 머신이므로 같은 컴퓨터에 Ubuntu를 직접 설치하면 값이 달라질 수 있다. 실제 네트워크 카드를 거치지 않은 결과다.

### 3.2 결과

| 크기 | 주기 | Fast DDS 기본 | Fast DDS, SHM 64 MB | Cyclone DDS 기본 |
| :---: | :---: | :---: | :---: | :---: |
| 320 B | 200 Hz | 0.30 | 0.29 | 0.26 |
| 1 KB | 100 Hz | 0.37 | 0.37 | 0.32 |
| 100 KB | 30 Hz | 0.67 | 0.58 | 0.70 |
| 300 KB | 30 Hz | 1.10 | 1.09 | 1.02 |
| 1 MB | 30 Hz | 12.1 | 2.0 | 2.4 |
| 2 MB | 10 Hz | 14.5 | 4.2 | 5.1 |
| 6.2 MB | 10 Hz | 24.5 | 10.0 | 9.9 |

_표 6. 왕복 시간 중앙값 [ms]. 3회 중 가운데 값._

| 크기 | 주기 | Fast DDS 기본 | Fast DDS, SHM 64 MB | Cyclone DDS 기본 |
| :---: | :---: | :---: | :---: | :---: |
| 320 B | 200 Hz | 0.63~0.78 | 0.52~0.71 | 0.39~0.54 |
| 1 KB | 100 Hz | 0.57~0.68 | 0.60~0.67 | 0.55~0.80 |
| 100 KB | 30 Hz | 1.0~1.4 | 1.0~1.8 | 1.2~1.5 |
| 300 KB | 30 Hz | 1.6~2.4 | 1.9~2.5 | 1.8~2.7 |
| 1 MB | 30 Hz | 25~26 | 5.9~6.7 | 73~340 |
| 2 MB | 10 Hz | 35~50 | 8.3~10.9 | 13~210 |
| 6.2 MB | 10 Hz | 53~64 | 26~71 | 109~928 |

_표 7. 왕복 시간 p99의 3회 범위 [ms]. 100 KB 이상은 1회에 30~90개라 p99가 최댓값과 같다._

Cyclone DDS의 1 MB 시험에서 한 번 90개 중 86개만 돌아왔고, 나머지는 모두 도착했다. KEEP_LAST 10에서는 재전송이 끝나기 전에 새 메시지가 오래된 메시지를 밀어낼 수 있어 RELIABLE이라도 빠지는 메시지가 생긴다.

### 3.3 큰 메시지의 지연 원인

**Fast DDS**: 기본 shared memory segment가 512 KB라 1 MB 메시지가 들어가지 않는다. Segment를 64 MB로 늘리자 1 MB의 중앙값이 12.1 ms에서 2.0 ms로 줄었다.

**Cyclone DDS**: 같은 컴퓨터에서도 UDP를 쓴다. 메시지를 여러 datagram으로 나눠 보내는데, 받는 쪽의 버퍼가 차면 kernel이 datagram을 버리고 재전송을 기다리는 동안 지연이 늘어난다. 1 MB 메시지 120개를 왕복시키는 동안 `/proc/net/snmp`의 `RcvbufErrors`는 다음과 같이 늘었다.

| 설정 | 1회 | 2회 |
| :---: | :---: | :---: |
| Cyclone DDS 기본 | 1,277 | 1,053 |
| Fast DDS, UDP만 사용 | 626 | 834 |
| Fast DDS, SHM 64 MB | 0 | 0 |

_표 8. 수신 버퍼가 차서 버려진 datagram 수._

버퍼를 늘린 Cyclone DDS는 측정하지 않았다. 버퍼 설정은 [ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})의 3.3절을 따른다.

### 3.4 측정 프로그램

결과는 CPU, 메시지 타입, 노드 수에 따라 달라진다. 실제로 쓸 컴퓨터에서 다음 프로그램으로 다시 측정할 수 있다. ROS 2 메시지가 `std::vector`를 쓰므로 MISRA C++:2023의 동적 메모리 권고(21.6.1)는 지키지 않는다.

```cpp
// 왕복 시간 측정. 한 터미널에서 ./rtt pong, 다른 터미널에서 ./rtt ping <바이트> <Hz> <초>
#include <algorithm>
#include <chrono>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <limits>
#include <memory>
#include <string>
#include <utility>
#include <vector>

#include <rclcpp/rclcpp.hpp>
#include <std_msgs/msg/u_int8_multi_array.hpp>

namespace {

using float64_t = double;
static_assert(std::numeric_limits<float64_t>::is_iec559 && (sizeof(float64_t) == 8U), "float64_t must be 64-bit");
using Message = std_msgs::msg::UInt8MultiArray;
using Clock = std::chrono::steady_clock;
using Milliseconds = std::chrono::duration<float64_t, std::milli>;

constexpr std::size_t kQueue{10U};
constexpr std::size_t kIndexBytes{4U};

void write_index(std::vector<std::uint8_t>& data, const std::size_t index) {
  for (std::size_t i{0U}; i < kIndexBytes; ++i) {
    data[i] = static_cast<std::uint8_t>((index >> (8U * i)) & 0xFFU);
  }
}

[[nodiscard]] std::size_t read_index(const std::vector<std::uint8_t>& data) {
  std::size_t index{0U};
  for (std::size_t i{0U}; i < kIndexBytes; ++i) {
    index |= static_cast<std::size_t>(data[i]) << (8U * i);
  }
  return index;
}

[[nodiscard]] float64_t quantile(const std::vector<float64_t>& sorted, const float64_t q) {
  const auto rank = static_cast<std::size_t>(q * static_cast<float64_t>(sorted.size()));
  return sorted[std::min(rank, sorted.size() - 1U)];
}

// 받은 메시지를 그대로 돌려보낸다
void run_pong() {
  const auto node = std::make_shared<rclcpp::Node>("rtt_pong");
  const auto publisher = node->create_publisher<Message>("rtt/pong", kQueue);
  const auto subscription = node->create_subscription<Message>(
      "rtt/ping", kQueue, [&publisher](Message::UniquePtr message) { publisher->publish(std::move(message)); });
  rclcpp::spin(node);
}

void run_ping(const std::size_t size, const float64_t rate, const float64_t seconds) {
  const auto node = std::make_shared<rclcpp::Node>("rtt_ping");
  std::vector<Clock::time_point> sent{};
  std::vector<float64_t> rtt{};
  const auto publisher = node->create_publisher<Message>("rtt/ping", kQueue);
  const auto subscription = node->create_subscription<Message>(
      "rtt/pong", kQueue, [&sent, &rtt](const Message& message) {
        const std::size_t index{read_index(message.data)};
        if (index < sent.size()) {
          rtt.push_back(Milliseconds{Clock::now() - sent[index]}.count());
        }
      });
  rclcpp::executors::SingleThreadedExecutor executor{};
  executor.add_node(node);
  const auto spin_until = [&executor](const Clock::time_point until) {
    while (rclcpp::ok() && (Clock::now() < until)) {
      executor.spin_once(std::max(std::chrono::nanoseconds{1}, std::chrono::nanoseconds{until - Clock::now()}));
    }
  };
  while (rclcpp::ok() && ((publisher->get_subscription_count() == 0U) || (subscription->get_publisher_count() == 0U))) {
    spin_until(Clock::now() + std::chrono::milliseconds{10});
  }
  spin_until(Clock::now() + std::chrono::milliseconds{500});

  Message message{};
  message.data.assign(std::max(size, kIndexBytes), 0U);
  const auto count = static_cast<std::size_t>(rate * seconds);
  const auto period = std::chrono::duration_cast<Clock::duration>(std::chrono::duration<float64_t>{1.0 / rate});
  Clock::time_point due{Clock::now()};
  for (std::size_t i{0U}; i < count; ++i) {
    spin_until(due);
    write_index(message.data, i);
    sent.push_back(Clock::now());
    publisher->publish(message);
    due += period;
  }
  spin_until(Clock::now() + std::chrono::seconds{1});

  std::cout << "size " << size << " B, received " << rtt.size() << '/' << count;
  if (!rtt.empty()) {
    std::sort(rtt.begin(), rtt.end());
    std::cout << std::fixed << std::setprecision(2) << ", median " << quantile(rtt, 0.5) << " ms, p99 "
              << quantile(rtt, 0.99) << " ms";
  }
  std::cout << '\n';
}

}  // namespace

int main(int argc, char* argv[]) {
  std::int32_t status{1};
  try {
    const std::vector<std::string> args{rclcpp::init_and_remove_ros_arguments(argc, argv)};
    const std::string role{(args.size() > 1U) ? args[1] : ""};
    if (role == "pong") {
      run_pong();
      status = 0;
    } else if ((role == "ping") && (args.size() == 5U)) {
      run_ping(std::stoul(args[2]), std::stod(args[3]), std::stod(args[4]));
      status = 0;
    } else {
      std::cerr << "사용법: rtt pong | rtt ping <바이트> <Hz> <초>\n";
    }
    static_cast<void>(rclcpp::shutdown());
  } catch (...) {
    status = 1;
  }
  return status;
}
```

```cmake
cmake_minimum_required(VERSION 3.16)
project(rtt_bench CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_BUILD_TYPE Release)
find_package(ament_cmake REQUIRED)
find_package(rclcpp REQUIRED)
find_package(std_msgs REQUIRED)
add_executable(rtt rtt.cpp)
ament_target_dependencies(rtt rclcpp std_msgs)
```

```bash
cmake -S . -B build && cmake --build build
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp   # 두 터미널에 같은 값을 지정
./build/rtt pong                                # 터미널 1
./build/rtt ping 1000000 30 3                   # 터미널 2
```

## 4. 설정과 확인

### 4.1 구현 바꾸기

```bash
sudo apt install ros-humble-rmw-cyclonedds-cpp
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
ros2 daemon stop
ros2 doctor --report | grep middleware
```

`ros2 daemon`은 처음 실행했을 때의 구현을 계속 쓰므로, 바꾼 뒤에는 멈춘다. 모든 터미널과 systemd 서비스에 같은 값을 넣는다.

### 4.2 Fast DDS의 shared memory 늘리기

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<profiles xmlns="http://www.eprosima.com/XMLSchemas/fastRTPS_Profiles">
  <transport_descriptors>
    <transport_descriptor>
      <transport_id>shm</transport_id>
      <type>SHM</type>
      <segment_size>67108864</segment_size>
      <maxMessageSize>16777216</maxMessageSize>
    </transport_descriptor>
    <transport_descriptor>
      <transport_id>udp</transport_id>
      <type>UDPv4</type>
    </transport_descriptor>
  </transport_descriptors>
  <participant profile_name="large_shm" is_default_profile="true">
    <rtps>
      <userTransports>
        <transport_id>shm</transport_id>
        <transport_id>udp</transport_id>
      </userTransports>
      <useBuiltinTransports>false</useBuiltinTransports>
    </rtps>
  </participant>
</profiles>
```

```bash
export RMW_IMPLEMENTATION=rmw_fastrtps_cpp
export FASTRTPS_DEFAULT_PROFILES_FILE=/etc/ros/fastdds_shm.xml
```

| 항목 | 정하는 방법 |
| :---: | --- |
| `segment_size` | 동시에 보관할 메시지를 담을 크기. 6.2 MB 영상 10장이면 약 62 MB |
| `maxMessageSize` | 가장 큰 메시지보다 크게. `segment_size`보다 클 수 없다 |
| UDP transport | 다른 컴퓨터와 통신하려면 함께 넣는다 |

_표 9. Shared memory 설정값._

Segment는 participant마다 만들어지므로 프로세스가 많으면 `/dev/shm` 사용량이 커진다. 시험에서도 프로세스의 RSS가 1 MB 메시지 기준 27 MB에서 90 MB로 늘었다. `df -h /dev/shm`으로 남은 공간을 확인하고, 컨테이너에서는 `--ipc=host`나 `--shm-size`로 크기를 맞춘다.

### 4.3 적용 확인

| 확인할 것 | 방법 | 정상 결과 |
| :---: | --- | :---: |
| 사용 중인 구현 | `ros2 doctor --report` | 의도한 RMW 이름 |
| Shared memory 사용 | 노드 실행 중 `ls /dev/shm` | `fastrtps_`로 시작하는 파일 |
| 수신 버퍼 부족 | 시험 전후에 `nstat -az UdpRcvbufErrors` | 값이 늘지 않음 |
| 왕복 시간 | 3.4절의 프로그램 | 설정 전보다 p99 감소 |

_표 10. 설정이 적용됐는지 확인하는 방법._

## 정리

- 300 KB 이하의 토픽만 있으면 두 구현의 속도 차이가 작다. 메모리, 설정 방법, 설치 여부로 고른다.
- 한 컴퓨터에서 비압축 영상이나 point cloud를 주고받으면 Fast DDS의 shared memory를 늘려 쓴다.
- 구현은 시스템 전체에서 하나로 통일한다.

## 참고 자료

- REP 2000, ROS 2 Releases and Target Platforms: <https://www.ros.org/reps/rep-2000.html>
- ROS 2 Documentation, Working with multiple RMW implementations: <https://docs.ros.org/en/humble/How-To-Guides/Working-with-multiple-RMW-implementations.html>
- eProsima Fast DDS 2.6, Shared Memory Transport: <https://fast-dds.docs.eprosima.com/en/v2.6.10/fastdds/transport/shared_memory/shared_memory.html>
- Fast DDS 2.6.10 소스, `SharedMemTransport.cpp`: <https://github.com/eProsima/Fast-DDS/blob/v2.6.10/src/cpp/rtps/transport/shared_mem/SharedMemTransport.cpp>
- Eclipse Cyclone DDS 0.10 설정 항목: <https://github.com/eclipse-cyclonedds/cyclonedds/blob/releases/0.10.x/docs/manual/options.md>
- Eclipse Cyclone DDS 0.10, Shared Memory Exchange: <https://github.com/eclipse-cyclonedds/cyclonedds/blob/0.10.5/docs/manual/shared_memory.rst>
- ROS 2 Documentation, Different ROS 2 middleware vendors: <https://docs.ros.org/en/humble/Concepts/Intermediate/About-Different-Middleware-Vendors.html>

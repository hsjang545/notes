---
title: "MCAP 파일의 편집과 복구"
description: "rosbag2로 녹화한 MCAP에서 topic과 시간 구간을 골라내고, 이름과 timestamp를 고치고, 여러 bag을 합치고, 끊긴 파일을 복구하는 명령과 Python·C++ 코드."
date: 2026-12-26 12:00:00 +0900
categories: [ROS 2, rosbag2]
tags: [rosbag2, mcap, merge, timestamp, python, cpp]
series: daq
series_order: 7
math: true
---

> **이 글의 내용**
>
> - **목적**: rosbag2로 녹화한 MCAP 파일을 자르고, 합치고, 고치고, 복구하는 방법을 명령과 Python, C++ 코드로 설명한다.
> - **대상**: 녹화한 센서 데이터를 분석하기 전에 정리해야 하는 사람
> - **다루는 내용**
>   1. **작업별 방법**: 명령으로 할 일과 코드가 필요한 일
>   2. **편집 코드**: topic과 구간 선택, 이름 변경, 시각 수정, 병합
>   3. **끊긴 파일의 복구**: 색인이 없는 파일 다시 쓰기
>   4. **결과 확인**: 편집 전후의 대조
> - **기준 환경**: ROS 2 Humble(rosbag2 0.15.16에서 코드 실행), `mcap` CLI 0.4.0
{: .prompt-summary }

녹화한 MCAP에서 필요한 topic과 구간만 떼어 내거나, 잘못 찍힌 timestamp를 고치거나, 컴퓨터마다 따로 녹화한 bag을 하나로 합쳐야 할 때가 있다. 작업에 따라 명령 한 번으로 끝나기도 하고 코드를 써야 하기도 한다.

## 1. 작업별 방법

**Topic과 구간의 선택, 단순 병합, 압축, 복구는 `ros2 bag convert`나 `mcap` CLI로 한다. Topic 이름이나 timestamp를 바꿀 때와 이름이 겹치는 bag을 합칠 때는 코드를 쓴다.** 앞의 작업은 명령으로 끝나지만, 이름과 timestamp를 바꾸는 일은 두 명령으로 할 수 없기 때문이다.

### 1.1 작업별 권장

| 작업 | 권장 | 이유 |
| :---: | --- | --- |
| Topic 선택, 단순 병합, 압축, 끊긴 파일 복구 | `ros2 bag convert` 또는 `mcap` CLI | 어느 쪽으로도 된다. `ros2 bag convert`로 끊긴 파일을 복구할 때는 `ros2 bag reindex`를 먼저 실행한다. ROS가 없는 컴퓨터에서는 `mcap` CLI를 쓴다 |
| 시간 구간 선택 | `mcap filter`, Jazzy 이후에는 `ros2 bag convert`도 가능 | Humble의 `ros2 bag convert`로는 구간을 고를 수 없다. Humble에서 ROS만 쓴다면 코드가 필요하다 |
| 이름이 겹치는 bag의 병합 | 코드 | 이름과 형식이 같은 topic은 한 topic으로 섞인다 |
| Topic 이름, `header.stamp`, log time 수정 | 코드 | 두 명령으로는 바꿀 수 없다 |

`header.stamp`는 메시지 안에 든 시각이고, log time은 MCAP이 메시지마다 따로 적는 시각이다(1.3절).

### 1.2 명령별로 되는 작업

| 작업 | `ros2 bag convert` | `mcap` CLI | 코드 |
| :---: | :---: | :---: | :---: |
| Topic 선택 | 가능 | `mcap filter` | – |
| 시간 구간 선택 | Jazzy 이후 | `mcap filter` | Humble에서 ROS만 쓸 때 |
| 여러 bag 병합 | 가능 | `mcap merge` | 이름이 겹칠 때 |
| 압축, 색인 재생성 | 가능 | `mcap compress` | – |
| 끊긴 파일 복구 | `reindex` 후 `convert` | `mcap recover` | – |
| Topic 이름 변경 | 불가 | 불가 | 필요 |
| `header.stamp`, log time 수정 | 불가 | 불가 | 필요 |

`mcap` CLI는 ROS 없이 실행 파일 하나로 동작한다. 아래 명령은 0.4.0으로 실행해 확인했다. 메시지의 값을 CSV나 이미지로 꺼내는 작업은 타입마다 처리가 달라 따로 다룬다 ([MCAP 파일의 메시지 타입별 데이터 추출]({% post_url 2026-12-26-daq-13-mcap-extract-types %})).

```bash
# topic은 이름 전체와 일치하는 정규식, 시각은 log time 기준. start는 포함하고 end는 포함하지 않는다
mcap filter in.mcap -o out.mcap -y '/imu' -y '/lidar/.*' \
    --start 2026-12-17T01:00:00Z --end 2026-12-17T01:00:30Z

mcap merge --allow-duplicate-metadata host_a.mcap host_b.mcap -o merged.mcap
mcap recover broken.mcap -o recovered.mcap
```

rosbag2는 MCAP 파일마다 `rosbag2`라는 이름의 metadata를 적는다. `mcap merge`는 이름이 같은 metadata를 만나면 오류로 멈추므로 `--allow-duplicate-metadata`가 필요하다. 내용까지 같은 metadata는 하나만 남는다.

`ros2 bag convert`는 출력 설정을 YAML로 받는다. 입력을 여러 번 주면 병합이 되고, 출력을 여러 개 적으면 분리가 된다.

```yaml
# out.yaml
output_bags:
  - uri: picked
    storage_id: mcap
    topics: [/imu, /lidar/points]
    # Jazzy 이후: 시작과 끝을 모두 포함하는 log time 범위 [ns]
    # start_time_ns: 1797469200000000000
    # end_time_ns: 1797469230000000000
```

```bash
ros2 bag convert -i host_a -i host_b -o out.yaml
ros2 bag info picked
```

Topic을 모두 옮기려면 `topics` 대신 Humble에서는 `all: true`, Jazzy에서는 `all_topics: true`를 쓴다. 고른 topic이 하나도 없으면 빈 bag이 만들어진다. 두 입력에 이름과 형식이 같은 topic이 있으면 한 topic으로 섞이므로, 합치기 전에 이름이 겹치는지 확인한다.

명령이든 코드든 원본을 고치지 않고 새 파일을 만든다. MCAP은 레코드 위치를 색인에 적어 두는 형식이라 중간을 고치면 뒤의 위치가 모두 달라진다 ([ROS 2 bag의 SQLite3와 MCAP 저장 형식 비교]({% post_url 2026-12-26-comm-09-rosbag2-storage %})).

### 1.3 고칠 시각의 구분

메시지 하나에는 시각이 둘 있고 저장된 곳이 다르다.

| 시각 | 위치 | 쓰는 곳 |
| :---: | :---: | :---: |
| log time | MCAP Message 레코드의 필드 | 재생 순서, 구간 선택, `/clock` |
| `header.stamp` | 직렬화된 메시지 내부 | Sensor fusion, TF 조회 |

녹화한 컴퓨터의 clock이 $$\theta$$만큼 빨랐다면 그 컴퓨터의 log time에서 $$\theta$$를 뺀다. 드라이버가 같은 clock으로 stamp를 찍었다면 `header.stamp`에서도 빼야 하고, 센서가 자기 clock으로 찍은 stamp라면 그대로 둔다. 둘 중 하나만 고쳐야 할 때와 둘 다 고쳐야 할 때가 있으므로 topic마다 stamp의 출처를 먼저 확인한다. $$\theta$$가 녹화 중에 변했다면 상수를 빼는 방법으로는 고칠 수 없다.

`std_msgs/Header`가 첫 필드인 메시지는 stamp의 위치가 고정되어 있다. CDR 앞의 4바이트 헤더 뒤에 `sec`(int32)과 `nanosec`(uint32)이 차례로 온다. 메시지를 풀지 않고 이 8바이트만 바꾸면 메시지 형식을 몰라도 되고 이미지처럼 큰 메시지도 다시 직렬화하지 않는다. `tf2_msgs/TFMessage`처럼 배열 안에 header가 들어 있는 형식에는 쓸 수 없고, 역직렬화한 뒤 원소마다 고쳐야 한다.

![MCAP Message 레코드에서 log_time과 header.stamp의 위치](/assets/img/daq-07-mcap-edit/timestamp-layout.svg){: width="720" }
_그림 1. 두 시각이 저장된 위치. 숫자는 바이트 수이며 칸의 너비는 크기에 비례하지 않는다._

## 2. 편집 코드

### 2.1 시험용 bag

편집 코드를 시험할 작은 bag 두 개를 먼저 만든다. `host_b`는 clock이 1 ms 빠른 컴퓨터에서 녹화한 것으로 꾸몄다. 값은 모두 동작을 확인하려고 넣은 것이다.

**Python**

```python
"""확인용 bag 두 개를 만든다. /imu 10개(100 ms 간격), /image 5개(200 ms 간격)."""
from rclpy.serialization import serialize_message
from rosbag2_py import ConverterOptions, SequentialWriter, StorageOptions, TopicMetadata
from sensor_msgs.msg import Image, Imu

NS = 1_000_000_000
WIDTH, HEIGHT = 640, 480


def write_sample(uri: str, clock_offset_ns: int) -> None:
    writer = SequentialWriter()
    writer.open(StorageOptions(uri=uri, storage_id="mcap"), ConverterOptions("", ""))
    for name, kind in (("/imu", "Imu"), ("/image", "Image")):
        writer.create_topic(TopicMetadata(
            name=name, type=f"sensor_msgs/msg/{kind}", serialization_format="cdr"))
    for k in range(10):
        stamp_ns = 100 * NS + k * NS // 10 + clock_offset_ns
        imu = Imu()
        imu.header.frame_id = "sensor"
        imu.header.stamp.sec, imu.header.stamp.nanosec = divmod(stamp_ns, NS)
        imu.angular_velocity.z = 0.125 * k
        writer.write("/imu", serialize_message(imu), stamp_ns + 2_000_000)
        if k % 2 == 0:
            image = Image(height=HEIGHT, width=WIDTH, encoding="rgb8", step=3 * WIDTH)
            image.header = imu.header
            image.data = bytes([20 * k, 0, 0]) * (WIDTH * HEIGHT)
            writer.write("/image", serialize_message(image), stamp_ns + 5_000_000)


if __name__ == "__main__":
    write_sample("host_a", 0)
    write_sample("host_b", 1_000_000)  # clock이 1 ms 빠른 컴퓨터
```

**C++17**

```cpp
#include <cstddef>
#include <cstdint>
#include <exception>
#include <iostream>
#include <limits>
#include <string>

#include <rclcpp/time.hpp>
#include <rosbag2_cpp/writer.hpp>
#include <sensor_msgs/msg/image.hpp>
#include <sensor_msgs/msg/imu.hpp>

namespace {

using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

constexpr std::int64_t kSecond{1'000'000'000};
constexpr std::uint32_t kWidth{640U};
constexpr std::uint32_t kHeight{480U};

void write_sample(const std::string& uri, const std::int64_t clock_offset_ns) {
  rosbag2_storage::StorageOptions options{};
  options.uri = uri;
  options.storage_id = "mcap";
  rosbag2_cpp::Writer writer{};
  writer.open(options);
  for (std::int64_t k{0}; k < 10; ++k) {
    const std::int64_t stamp_ns{(100 * kSecond) + ((k * kSecond) / 10) + clock_offset_ns};
    sensor_msgs::msg::Imu imu{};
    imu.header.frame_id = "sensor";
    imu.header.stamp = rclcpp::Time{stamp_ns};
    imu.angular_velocity.z = 0.125 * static_cast<float64_t>(k);
    writer.write(imu, "/imu", rclcpp::Time{stamp_ns + 2'000'000});
    if ((k % 2) == 0) {
      sensor_msgs::msg::Image image{};
      image.header = imu.header;
      image.height = kHeight;
      image.width = kWidth;
      image.encoding = "rgb8";
      image.step = 3U * kWidth;
      image.data.resize(static_cast<std::size_t>(image.step) * kHeight);
      for (std::size_t pixel{0U}; pixel < (image.data.size() / 3U); ++pixel) {
        image.data.at(3U * pixel) = static_cast<std::uint8_t>(20 * k);
      }
      writer.write(image, "/image", rclcpp::Time{stamp_ns + 5'000'000});
    }
  }
}

std::int32_t run() {
  std::int32_t status{0};
  try {
    write_sample("host_a", 0);
    write_sample("host_b", 1'000'000);  // clock이 1 ms 빠른 컴퓨터
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    status = 1;
  }
  return status;
}

}  // namespace

std::int32_t main() {
  std::int32_t status{1};
  try {
    status = run();
  } catch (...) {
    status = 2;
  }
  return status;
}
```

### 2.2 편집 프로그램

네 작업은 모두 "읽고, 고르고, 고쳐서, log time 순서로 쓴다"는 같은 흐름이다. 그래서 입력마다 규칙을 적은 `Source`를 받아 새 bag 하나를 만드는 함수 `rewrite`로 묶었다.

| 하려는 일 | `Source`에 넣을 것 |
| :---: | --- |
| Topic 선택 | `topics`에 남길 이름만 적는다 |
| 이름 변경 | `topics`의 새 이름을 다르게 적는다 |
| 구간 선택 | `start_ns`, `end_ns` |
| Log time 수정 | `log_shift_ns` |
| `header.stamp` 수정 | Topic별 stamp 이동량 |
| 병합 | `Source`를 여러 개 전달한다 |

구간은 고치기 전의 log time으로 비교한다. 이름이 바뀐 뒤 서로 다른 입력의 topic이 같은 이름이 되면 오류로 멈춘다. 한번 섞이면 출처를 되찾을 수 없기 때문이다. `/tf`와 `/tf_static`은 여러 노드가 함께 발행하도록 만든 topic이라 합치는 것을 허용한다. 이때는 두 입력의 frame 이름이 겹치지 않아야 한다.

**Python**

```python
"""bag 여러 개를 log time 순서로 읽어 고치면서 새 bag 하나로 쓴다."""
import heapq
import struct
from collections import Counter
from collections.abc import Iterator
from dataclasses import dataclass, field
from pathlib import Path

from rosbag2_py import ConverterOptions, SequentialReader, SequentialWriter, StorageOptions, TopicMetadata

NS = 1_000_000_000
CDR_LE = b"\x00\x01"
SHARED = frozenset({"/tf", "/tf_static"})  # 여러 입력에 있어도 한 topic으로 합칠 이름


@dataclass(frozen=True)
class Source:
    uri: str
    topics: dict[str, str]             # {원래 이름: 새 이름}. 여기에 없는 topic은 버린다
    start_ns: int = 0                  # log time이 start 이상
    end_ns: int = 2**63 - 1            # end 미만인 메시지만 옮긴다
    log_shift_ns: int = 0              # log time에 더할 값
    stamp_shift_ns: dict[str, int] = field(default_factory=dict)  # {원래 이름: header.stamp에 더할 값}


def open_reader(uri: str) -> SequentialReader:
    reader = SequentialReader()
    reader.open(StorageOptions(uri=uri, storage_id="mcap"), ConverterOptions("", ""))
    return reader


def read_stamp(raw: bytes) -> int:
    """첫 필드가 std_msgs/Header인 CDR 메시지의 stamp [ns]."""
    if raw[:2] != CDR_LE:
        raise ValueError("little-endian CDR이 아니다")
    sec, nanosec = struct.unpack_from("<iI", raw, 4)
    return sec * NS + nanosec


def shift_stamp(raw: bytes, shift_ns: int) -> bytes:
    sec, nanosec = divmod(read_stamp(raw) + shift_ns, NS)
    return raw[:4] + struct.pack("<iI", sec, nanosec) + raw[12:]


def read_source(index: int, src: Source) -> Iterator[tuple[int, int, str, bytes]]:
    reader = open_reader(src.uri)
    while reader.has_next():
        name, raw, log_ns = reader.read_next()
        if name not in src.topics or not src.start_ns <= log_ns < src.end_ns:
            continue
        if name in src.stamp_shift_ns:
            raw = shift_stamp(raw, src.stamp_shift_ns[name])
        yield log_ns + src.log_shift_ns, index, src.topics[name], raw


def rewrite(sources: list[Source], output: str) -> Counter[str]:
    """새 topic 이름별로 쓴 메시지 수를 돌려준다."""
    writer = SequentialWriter()
    writer.open(StorageOptions(uri=output, storage_id="mcap"), ConverterOptions("", ""))
    types: dict[str, str] = {}
    for src in sources:
        for meta in open_reader(src.uri).get_all_topics_and_types():
            if meta.name not in src.topics:
                continue
            name = src.topics[meta.name]
            if name in types:
                if name not in SHARED or types[name] != meta.type:
                    raise ValueError(f"topic 이름 충돌: {name}")
                continue
            types[name] = meta.type
            writer.create_topic(TopicMetadata(
                name=name, type=meta.type, serialization_format=meta.serialization_format,
                offered_qos_profiles=meta.offered_qos_profiles))
    counts: Counter[str] = Counter()
    streams = [read_source(i, s) for i, s in enumerate(sources)]
    for log_ns, _, name, raw in heapq.merge(*streams, key=lambda m: m[:2]):
        writer.write(name, raw, log_ns)
        counts[name] += 1
    return counts


def show(uri: str) -> None:
    reader = open_reader(uri)
    while reader.has_next():
        name, raw, log_ns = reader.read_next()
        print(f"{name} log={log_ns} stamp={read_stamp(raw)}")


def main() -> None:
    window = (100 * NS + NS // 5, 100 * NS + NS // 2)
    rewrite([
        Source("host_a", {"/imu": "/a/imu", "/image": "/a/image"}, *window),
        Source("host_b", {"/imu": "/b/imu"}, *window,
               log_shift_ns=-1_000_000, stamp_shift_ns={"/imu": -1_000_000}),
    ], "edited")
    show("edited")

    # 기록이 끊긴 파일: 앞에서부터 60 %만 남긴다
    data = Path("host_a/host_a_0.mcap").read_bytes()
    Path("broken.mcap").write_bytes(data[:len(data) * 6 // 10])
    counts = rewrite([Source("broken.mcap", {"/imu": "/imu", "/image": "/image"})], "recovered")
    for name in sorted(counts):
        print(f"{name} recovered={counts[name]}")


if __name__ == "__main__":
    main()
```

**C++17**

```cpp
#include <array>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <filesystem>
#include <iostream>
#include <limits>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>

#include <rosbag2_cpp/reader.hpp>
#include <rosbag2_cpp/writer.hpp>

namespace {

constexpr std::int64_t kSecond{1'000'000'000};
constexpr std::size_t kStampOffset{4U};  // CDR 헤더 4바이트 뒤가 stamp.sec
constexpr std::size_t kStampEnd{12U};
constexpr std::int64_t kMaxSec{std::numeric_limits<std::int32_t>::max()};

struct TopicRule {
  std::string name{};                // 새 이름
  std::int64_t stamp_shift_ns{0};    // header.stamp에 더할 값
};

struct Source {
  std::string uri{};
  std::map<std::string, TopicRule> topics{};  // 원래 이름으로 찾는다. 없는 topic은 버린다
  std::int64_t start_ns{0};                   // log time이 start 이상
  std::int64_t end_ns{std::numeric_limits<std::int64_t>::max()};  // end 미만
  std::int64_t log_shift_ns{0};               // log time에 더할 값
};

using Message = rosbag2_storage::SerializedBagMessage;
using MessagePtr = std::shared_ptr<Message>;

[[nodiscard]] rosbag2_storage::StorageOptions mcap_options(const std::string& uri) {
  rosbag2_storage::StorageOptions options{};
  options.uri = uri;
  options.storage_id = "mcap";
  return options;
}

[[nodiscard]] std::int64_t load_u32(const std::uint8_t* const bytes, const std::size_t offset) {
  std::int64_t value{0};
  for (std::size_t i{4U}; i > 0U; --i) {
    value = (value * 256) + static_cast<std::int64_t>(bytes[(offset + i) - 1U]);
  }
  return value;
}

void store_u32(std::uint8_t* const bytes, const std::size_t offset, const std::int64_t value) {
  std::int64_t rest{value};
  for (std::size_t i{0U}; i < 4U; ++i) {
    bytes[offset + i] = static_cast<std::uint8_t>(rest % 256);
    rest /= 256;
  }
}

// 첫 필드가 std_msgs/Header인 CDR 메시지의 stamp [ns]
[[nodiscard]] std::int64_t read_stamp(const Message& message) {
  const rcutils_uint8_array_t& raw{*message.serialized_data};
  if (raw.buffer_length < kStampEnd) {
    throw std::runtime_error{"message is too short"};
  }
  if ((raw.buffer[0] != 0U) || (raw.buffer[1] != 1U)) {
    throw std::runtime_error{"not little-endian CDR"};
  }
  return (load_u32(raw.buffer, kStampOffset) * kSecond) + load_u32(raw.buffer, kStampOffset + 4U);
}

void shift_stamp(const Message& message, const std::int64_t shift_ns) {
  const std::int64_t stamp_ns{read_stamp(message) + shift_ns};
  if ((stamp_ns < 0) || ((stamp_ns / kSecond) > kMaxSec)) {
    throw std::runtime_error{"stamp is out of range"};
  }
  store_u32(message.serialized_data->buffer, kStampOffset, stamp_ns / kSecond);
  store_u32(message.serialized_data->buffer, kStampOffset + 4U, stamp_ns % kSecond);
}

// 규칙에 맞는 메시지만 고쳐서 하나씩 낸다. 끝나면 빈 포인터를 준다. source는 읽는 동안 살아 있어야 한다.
class SourceReader final {
 public:
  void open(const Source& source) {
    source_ = &source;
    reader_.open(mcap_options(source.uri));
  }

  [[nodiscard]] MessagePtr next() {
    MessagePtr result{};
    while ((result == nullptr) && reader_.has_next()) {
      const MessagePtr message{reader_.read_next()};
      const auto rule = source_->topics.find(message->topic_name);
      if ((rule != source_->topics.end()) && (message->time_stamp >= source_->start_ns) &&
          (message->time_stamp < source_->end_ns)) {
        if (rule->second.stamp_shift_ns != 0) {
          shift_stamp(*message, rule->second.stamp_shift_ns);
        }
        message->topic_name = rule->second.name;
        message->time_stamp += source_->log_shift_ns;
        result = message;
      }
    }
    return result;
  }

 private:
  const Source* source_{nullptr};
  rosbag2_cpp::Reader reader_{};
};

[[nodiscard]] bool is_shared(const std::string& name) {
  return (name == "/tf") || (name == "/tf_static");  // 여러 입력에 있어도 한 topic으로 합칠 이름
}

// 새 topic 이름별로 쓴 메시지 수를 돌려준다.
template <std::size_t N>
[[nodiscard]] std::map<std::string, std::uint64_t> rewrite(const std::array<Source, N>& sources,
                                                           const std::string& output) {
  rosbag2_cpp::Writer writer{};
  writer.open(mcap_options(output));
  std::map<std::string, std::string> types{};
  for (const Source& source : sources) {
    rosbag2_cpp::Reader reader{};
    reader.open(mcap_options(source.uri));
    for (rosbag2_storage::TopicMetadata meta : reader.get_all_topics_and_types()) {
      const auto rule = source.topics.find(meta.name);
      if (rule != source.topics.end()) {
        meta.name = rule->second.name;
        const auto known = types.find(meta.name);
        if (known == types.end()) {
          types[meta.name] = meta.type;
          writer.create_topic(meta);
        } else if ((!is_shared(meta.name)) || (known->second != meta.type)) {
          throw std::runtime_error{"topic name conflict: " + meta.name};
        } else {
          // 같은 형식의 공유 topic은 이미 만들었다
        }
      }
    }
  }

  std::array<SourceReader, N> readers{};
  std::array<MessagePtr, N> heads{};
  for (std::size_t i{0U}; i < N; ++i) {
    readers[i].open(sources[i]);
    heads[i] = readers[i].next();
  }
  std::map<std::string, std::uint64_t> counts{};
  bool remaining{true};
  while (remaining) {
    std::size_t best{N};
    for (std::size_t i{0U}; i < N; ++i) {
      if ((heads[i] != nullptr) &&
          ((best == N) || (heads[i]->time_stamp < heads[best]->time_stamp))) {
        best = i;
      }
    }
    remaining = best < N;
    if (remaining) {
      writer.write(heads[best]);
      ++counts[heads[best]->topic_name];
      heads[best] = readers[best].next();
    }
  }
  return counts;
}

void show(const std::string& uri) {
  rosbag2_cpp::Reader reader{};
  reader.open(mcap_options(uri));
  while (reader.has_next()) {
    const MessagePtr message{reader.read_next()};
    std::cout << message->topic_name << " log=" << message->time_stamp
              << " stamp=" << read_stamp(*message) << '\n';
  }
}

void edit_samples() {
  constexpr std::int64_t start_ns{(100 * kSecond) + (kSecond / 5)};
  constexpr std::int64_t end_ns{(100 * kSecond) + (kSecond / 2)};
  std::array<Source, 2U> hosts{};
  hosts[0].uri = "host_a";
  hosts[0].topics["/imu"].name = "/a/imu";
  hosts[0].topics["/image"].name = "/a/image";
  hosts[1].uri = "host_b";
  hosts[1].topics["/imu"].name = "/b/imu";
  hosts[1].topics["/imu"].stamp_shift_ns = -1'000'000;
  hosts[1].log_shift_ns = -1'000'000;
  for (Source& host : hosts) {
    host.start_ns = start_ns;
    host.end_ns = end_ns;
  }
  static_cast<void>(rewrite(hosts, "edited"));
  show("edited");

  // 기록이 끊긴 파일: 앞에서부터 60 %만 남긴다
  const std::filesystem::path broken{"broken.mcap"};
  static_cast<void>(std::filesystem::copy_file("host_a/host_a_0.mcap", broken));
  std::filesystem::resize_file(broken, (std::filesystem::file_size(broken) * 6U) / 10U);
  std::array<Source, 1U> cut{};
  cut[0].uri = broken.string();
  cut[0].topics["/imu"].name = "/imu";
  cut[0].topics["/image"].name = "/image";
  const std::map<std::string, std::uint64_t> counts{rewrite(cut, "recovered")};
  for (const auto& [name, count] : counts) {
    std::cout << name << " recovered=" << count << '\n';
  }
}

std::int32_t run() {
  std::int32_t status{0};
  try {
    edit_samples();
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    status = 1;
  }
  return status;
}

}  // namespace

std::int32_t main() {
  std::int32_t status{1};
  try {
    status = run();
  } catch (...) {
    status = 2;
  }
  return status;
}
```

C++ 코드는 rosbag2가 메시지를 `std::shared_ptr`로 주고받고 이름과 설정을 `std::string`으로 정해 두어 동적 메모리를 쓴다. 직렬화된 메시지는 C 구조체의 포인터로 오므로, 길이를 먼저 확인하고 stamp 8바이트를 한 바이트씩 읽고 쓴다.

두 프로그램의 출력은 같다.

```text
/a/imu log=100202000000 stamp=100200000000
/b/imu log=100202000000 stamp=100200000000
/a/image log=100205000000 stamp=100200000000
/a/imu log=100302000000 stamp=100300000000
/b/imu log=100302000000 stamp=100300000000
/a/imu log=100402000000 stamp=100400000000
/b/imu log=100402000000 stamp=100400000000
/a/image log=100405000000 stamp=100400000000
/image recovered=3
/imu recovered=5
```

`host_b`의 1 ms가 log time과 stamp에서 모두 빠져 두 IMU의 시각이 같아졌고, 100.2 s 이상 100.5 s 미만의 메시지만 남았다. 마지막 두 줄은 다음 절의 복구 결과다.

이 코드는 topic을 고르더라도 입력 파일을 처음부터 끝까지 읽는다. 색인이 있는 큰 파일에서 짧은 구간만 꺼낸다면 Python의 `reader.set_filter()`와 `reader.seek()`를 먼저 불러 읽는 양을 줄인다. MCAP의 attachment와 사용자 metadata는 rosbag2 API로 읽히지 않으므로 옮겨지지 않는다. 필요하면 `mcap filter`를 쓴다.

> Jazzy에서는 이름이 조금 다르다. C++의 `time_stamp`는 `recv_timestamp`와 `send_timestamp`로 나뉘었고, Python의 `TopicMetadata`는 첫 인자로 `id`를 받는다.
{: .prompt-info }

## 3. 끊긴 파일의 복구

녹화 프로세스가 강제로 종료되거나 전원이 끊기면 파일 끝의 summary와 `metadata.yaml`이 없다. 메시지는 앞에서부터 chunk 단위로 쓰여 있으므로 완성된 chunk까지는 읽을 수 있다.

명령으로는 두 가지 방법이 있다.

```bash
# rosbag2만 쓸 때. 폴더 안의 파일 이름은 이름_번호.mcap 꼴이어야 한다
mkdir cut
cp broken_0.mcap cut/cut_0.mcap
ros2 bag reindex -s mcap cut          # metadata.yaml을 만든다
ros2 bag convert -i cut -o out.yaml   # 색인이 있는 새 파일로 옮긴다

# mcap CLI. 일부를 잃으면 종료 코드 3을 돌려준다
mcap recover broken.mcap -o recovered.mcap
```

앞의 `rewrite`도 같은 일을 한다. rosbag2의 MCAP 플러그인은 색인이 없으면 `no message indices found, falling back to reading in file order`라는 경고를 내고 파일을 앞에서부터 훑는다. 시험에서는 메시지 15개(IMU 10, 이미지 5)가 든 파일을 60 %에서 잘랐고, 완성된 chunk 세 개에 있던 8개가 나왔다. 잘린 chunk 안의 메시지는 버려진다.

색인이 없는 파일은 저장된 순서대로 읽히고, 이 순서는 log time 순서와 조금 다를 수 있다. `rewrite`의 병합은 입력마다 log time이 정렬되어 있다고 전제하므로, 끊긴 파일은 하나씩 복구한 다음에 합친다. 복구한 새 파일에는 색인이 있어 log time 순서로 읽힌다. 복구한 파일은 원본과 따로 두고, 정상으로 끝난 녹화가 아니라는 사실을 함께 적어 둔다.

## 4. 결과 확인

편집한 파일은 다음 순서로 확인한다.

1. `ros2 bag info`로 topic 이름, 메시지 수, 시작과 끝 시각을 본다.
2. Topic마다 입력과 출력의 메시지 수를 비교한다. 전체 합계만 보면 한 topic에서 줄고 다른 topic에서 늘어난 경우를 놓친다. `rewrite`가 돌려주는 개수는 쓰기를 요청한 수이므로, 출력 파일을 다시 읽어 센 값과 비교한다.
3. 고친 topic의 log time과 stamp를 원본과 비교해 이동량이 의도한 값과 부호까지 맞는지 본다.
4. `mcap doctor`로 파일 구조를 검사한다.

병합했을 때는 두 입력이 겹치는 구간도 확인한다. 입력의 시작 시각을 $$s_i$$, 종료 시각을 $$e_i$$라 하면 모두 데이터가 있는 구간의 길이는 $$\min_i e_i - \max_i s_i$$다. 음수면 짝이 틀렸거나 clock이 크게 어긋난 것이다. 메시지 수가 맞아도 clock이 맞는지는 알 수 없으므로 녹화할 때의 동기화 상태를 따로 확인한다.

## 정리

- Topic과 구간의 선택, 단순 병합, 복구는 `ros2 bag convert`와 `mcap` CLI로 처리한다.
- Topic 이름과 timestamp를 바꾸거나 이름이 겹치는 bag을 합칠 때는 읽고 고쳐 쓰는 코드를 만든다.
- Log time과 `header.stamp`는 따로 저장되어 있다. 어느 clock으로 찍은 값인지 확인하고 필요한 쪽을 고친다.
- 끊긴 MCAP은 완성된 chunk까지 읽을 수 있다. 합치기 전에 파일마다 먼저 복구한다.

## 참고 자료

- rosbag2 README, Converting bags: <https://github.com/ros2/rosbag2/tree/humble#converting-bags>, <https://github.com/ros2/rosbag2/tree/jazzy#convert>
- MCAP CLI 안내: <https://mcap.dev/guides/cli>
- MCAP CLI의 `filter`, `merge`, `recover` 옵션: <https://github.com/foxglove/mcap/blob/releases/mcap-cli/v0.4.0/rust/cli/src/cli.rs>
- MCAP Format Specification: <https://mcap.dev/spec>
- rosbag2 MCAP 플러그인 소스(Humble): <https://github.com/ros2/rosbag2/blob/humble/rosbag2_storage_mcap/src/mcap_storage.cpp>

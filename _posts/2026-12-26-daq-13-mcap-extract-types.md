---
title: "MCAP 파일의 메시지 타입별 데이터 추출"
description: "MCAP에 든 영상, point cloud, IMU, GNSS, 궤적, TF, CAN을 메시지 타입에 맞는 파일로 꺼내는 Python과 C++ 코드. 사용자 정의 메시지를 패키지 없이 읽는 방법도 다룬다."
date: 2026-12-26 11:00:00 +0900
categories: [ROS 2, rosbag2]
tags: [rosbag2, mcap, pointcloud2, image, can, python, cpp]
series: daq
series_order: 13
math: true
---

> **이 글의 내용**
>
> - **목적**: MCAP으로 녹화한 센서 데이터를 메시지 타입별로 추출해 PNG, PCD, CSV 같은 일반 파일로 저장하는 방법을 Python과 C++ 코드로 설명한다.
> - **대상**: rosbag2로 녹화한 센서 데이터를 ROS 밖의 도구나 학습 코드로 넘기는 사람
> - **다루는 내용**
>   1. **타입별 추출 기준**: 출력 형식, 확인할 필드, 남길 timestamp
>   2. **영상과 point cloud**: Image, CompressedImage, PointCloud2
>   3. **측정값과 궤적**: Imu, NavSatFix, Odometry, TF, CAN frame
>   4. **타입 판별과 실행**: 원하는 타입의 topic만 골라 추출
>   5. **사용자 정의 메시지**: 파일 안의 schema로 패키지 없이 읽기
>   6. **추출 결과의 확인**: 메시지 수와 값의 대조
> - **기준 환경**: ROS 2 Humble(rosbag2 0.15.16, OpenCV 4.5.4), 사용자 정의 메시지의 Python 코드는 rosbags 0.11.11
{: .prompt-summary }

추출 코드의 잘못은 대개 오류를 내지 않는다. 행 끝의 padding을 지나치면 기울어진 이미지가 저장되고, covariance에 적힌 "값 없음" 표시를 지나치면 방향을 측정하지 않는 IMU의 방향이 0으로 남는다. 어느 필드를 봐야 하는지는 메시지 타입마다 다르다.

## 1. 타입별 추출 기준

### 1.1 출력 형식

| 타입 | 출력 | 먼저 볼 필드 |
| :---: | :---: | :---: |
| `sensor_msgs/msg/Image` | PNG, `32FC1`은 TIFF | `encoding`, `step`, `is_bigendian` |
| `sensor_msgs/msg/CompressedImage` | 들어 있는 JPEG, PNG 그대로 | `format`, `data`의 첫 바이트 |
| `sensor_msgs/msg/PointCloud2` | PCD(binary) | `fields`, `point_step`, `row_step` |
| `sensor_msgs/msg/Imu` | CSV | `*_covariance[0]` |
| `sensor_msgs/msg/NavSatFix` | CSV | `status.status`, `position_covariance_type` |
| `nav_msgs/msg/Odometry`, `geometry_msgs/msg/PoseStamped` | TUM 궤적 | `header.frame_id`, `child_frame_id` |
| `tf2_msgs/msg/TFMessage` | CSV | `transforms`의 원소마다 있는 header |
| `can_msgs/msg/Frame` | CSV | `is_extended`, `is_rtr`, `dlc` |
| 그 밖의 타입 | JSON Lines | MCAP의 Schema 레코드 |

이 글의 코드는 타입 이름으로 처리 함수를 찾는 프로그램 하나다. 2장과 3장에 타입별 함수를 싣고 4장에서 하나로 묶는다. Python과 C++ 코드는 각각 순서대로 이어 붙이면 `extract.py`와 `extract.cpp`가 된다.

이미지와 point cloud는 메시지마다 파일을 하나 만들고 topic마다 목록 CSV를 둔다. `/cam/front`는 `cam/front.csv`와 `cam/front/000000_<stamp>.png`가 된다. 이름 앞의 번호는 topic 안의 순서다. Stamp만 이름으로 쓰면 드라이버가 stamp를 채우지 않았거나 같은 값을 두 번 썼을 때 파일이 덮어써진다.

### 1.2 파일에 남길 timestamp

`log_time`은 녹화 노드가 메시지를 받은 시각이고, `header.stamp`는 드라이버가 메시지 안에 적은 시각이다. 센서끼리 맞출 때는 `header.stamp`를 쓰고, stamp가 비었거나 다른 clock으로 찍힌 topic만 `log_time`으로 대신한다. 어느 쪽이 맞는지는 추출한 뒤에야 드러나는 경우가 많으므로 CSV에는 둘 다 적는다. Stamp의 출처를 가리는 방법은 따로 정리했다.

시각은 나노초 단위의 정수로 둔다. 초 단위 `float64`로 바꾸면 현재의 Unix time에서 이웃한 두 값의 간격이 약 0.24 µs라 그보다 작은 자리가 사라진다. pandas로 읽을 때도 빈칸이 있는 정수 열은 `float64`로 바뀌므로 `dtype={"stamp_ns": "int64"}`처럼 지정한다.

측정값은 유효숫자 17자리로 적는다. `float64`를 이렇게 적으면 다시 읽었을 때 같은 값이 된다. `0.1`이 `0.10000000000000001`로 보이는 것은 정상이다.

**Python**

```python
"""MCAP bag의 topic을 타입에 맞는 파일로 꺼낸다. 사용법: python3 extract.py <bag> <출력 폴더>"""
import sys
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from numpy.lib import recfunctions
from rclpy.serialization import deserialize_message
from rosbag2_py import ConverterOptions, SequentialReader, StorageFilter, StorageOptions
from rosidl_runtime_py.utilities import get_message

NS = 1_000_000_000


def to_ns(stamp: Any) -> int:
    return stamp.sec * NS + stamp.nanosec


def num(*values: float) -> list[str]:
    return [f"{v:.17g}" for v in values]  # float64를 되읽어도 같은 값이 되는 자릿수


def xyz(v: Any) -> list[str]:
    return num(v.x, v.y, v.z)


def quat(q: Any) -> list[str]:
    return num(q.x, q.y, q.z, q.w)
```

**C++17**

```cpp
#include <algorithm>
#include <array>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <limits>
#include <map>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

#include <can_msgs/msg/frame.hpp>
#include <geometry_msgs/msg/pose_stamped.hpp>
#include <nav_msgs/msg/odometry.hpp>
#include <opencv2/imgcodecs.hpp>
#include <opencv2/imgproc.hpp>
#include <rclcpp/serialization.hpp>
#include <rosbag2_cpp/reader.hpp>
#include <sensor_msgs/msg/compressed_image.hpp>
#include <sensor_msgs/msg/image.hpp>
#include <sensor_msgs/msg/imu.hpp>
#include <sensor_msgs/msg/nav_sat_fix.hpp>
#include <sensor_msgs/msg/point_cloud2.hpp>
#include <tf2_msgs/msg/tf_message.hpp>

namespace {

namespace fs = std::filesystem;
using BagMessage = rosbag2_storage::SerializedBagMessage;
using Stamp = builtin_interfaces::msg::Time;
using Bytes = std::vector<std::uint8_t>;
using float64_t = double;
static_assert(sizeof(float64_t) == sizeof(std::uint64_t), "float64_t must be 64 bits wide");
static_assert(std::numeric_limits<float64_t>::is_iec559, "float64_t must be IEEE 754");

template <typename MessageT>
[[nodiscard]] MessageT decode(const BagMessage& bag_message) {
  const rclcpp::SerializedMessage raw{*bag_message.serialized_data};
  MessageT message{};
  rclcpp::Serialization<MessageT>{}.deserialize_message(&raw, &message);
  return message;
}

[[nodiscard]] std::int64_t to_ns(const Stamp& stamp) {
  return (static_cast<std::int64_t>(stamp.sec) * 1'000'000'000) + static_cast<std::int64_t>(stamp.nanosec);
}

// 0으로 채운 10진수
[[nodiscard]] std::string padded(const std::uint64_t value, const std::int32_t width) {
  std::ostringstream text{};
  text << std::setfill('0') << std::setw(width) << value;
  return text.str();
}

void put_xyz(std::ostream& table, const std::array<float64_t, 3U>& v, const char separator) {
  table << v[0] << separator << v[1] << separator << v[2];
}

void put_quat(std::ostream& table, const geometry_msgs::msg::Quaternion& q, const char separator) {
  table << q.x << separator << q.y << separator << q.z << separator << q.w;
}

// 파일로 꺼낸 메시지의 표 한 행
void put_file(std::ostream& table, const BagMessage& raw, const Stamp& stamp, const fs::path& path,
              const std::string& note) {
  table << raw.time_stamp << ',' << to_ns(stamp) << ',' << path.filename().string() << ',' << note << '\n';
}

[[nodiscard]] fs::path file_path(const fs::path& stem, const Stamp& stamp, const std::string_view suffix) {
  return fs::path{stem.string() + "_" + std::to_string(to_ns(stamp)) + std::string{suffix}};
}

void write_file(const fs::path& path, const std::string& header, const Bytes& data) {
  std::ofstream file{path, std::ios::binary};
  file << header;
  for (const std::uint8_t byte : data) {
    static_cast<void>(file.put(static_cast<char>(byte)));
  }
  file.close();
  if (!file) {
    throw std::runtime_error{"cannot write " + path.string()};
  }
}
```

C++ 코드는 ROS 2 메시지와 rosbag2, OpenCV가 `std::vector`와 `std::string`으로 데이터를 주고받아 동적 메모리를 쓰고, 표준 stream이 바이트를 `char`로만 받아 쓰기 직전에 형을 바꾼다.

## 2. 영상과 point cloud

### 2.1 Image

`data`는 이미지를 행 순서로 이어 놓은 바이트이고, 읽는 방법은 다른 필드가 정한다.

- **`encoding`**: 채널의 순서와 자료형이다. OpenCV는 BGR 순서로 저장하므로 `rgb8`은 채널을 바꿔야 한다. 바꾸지 않아도 저장은 되고 빨강과 파랑이 뒤바뀐다.
- **`step`**: 한 행의 바이트 수다. `width × 픽셀 크기`보다 크면 행 끝에 padding이 있다. `data`를 곧바로 `(height, width)`로 바꾸면 행이 조금씩 밀린다.
- **`is_bigendian`**: 16비트 이상인 이미지의 바이트 순서다. 8비트 이미지에는 영향이 없다.

Depth는 단위가 encoding에 따라 다르다. REP 118은 `32FC1`을 미터, `16UC1`을 밀리미터로 정했다. 측정할 수 없는 픽셀은 `32FC1`에서 NaN, `16UC1`에서 0이다. `16UC1`은 16비트 PNG로 손실 없이 저장된다. `32FC1`을 PNG로 바꾸려면 정수로 반올림해야 하므로 `float32` TIFF로 저장한다. 읽을 때는 `cv2.IMREAD_UNCHANGED`를 준다. 이 옵션이 없으면 OpenCV가 8비트 3채널로 바꾼다.

**Python**

```python
# encoding: (자료형, 채널 수, 확장자)
PIXELS = {"mono8": ("u1", 1, ".png"), "bgr8": ("u1", 3, ".png"), "rgb8": ("u1", 3, ".png"),
          "mono16": ("u2", 1, ".png"), "16UC1": ("u2", 1, ".png"), "32FC1": ("f4", 1, ".tiff")}


def image(msg: Any, log_ns: int, stem: Path) -> Iterator[list[str]]:
    if msg.encoding not in PIXELS:
        raise ValueError(f"지원하지 않는 encoding: {msg.encoding}")
    kind, channels, suffix = PIXELS[msg.encoding]
    dtype = np.dtype((">" if msg.is_bigendian else "<") + kind)
    pixels = np.ndarray((msg.height, msg.width, channels), dtype, msg.data,
                        strides=(msg.step, channels * dtype.itemsize, dtype.itemsize))
    pixels = pixels.astype(dtype.newbyteorder("="))  # 행 끝의 padding이 없는 복사본
    if msg.encoding == "rgb8":
        pixels = cv2.cvtColor(pixels, cv2.COLOR_RGB2BGR)
    path = stem.with_name(f"{stem.name}_{to_ns(msg.header.stamp)}{suffix}")
    if not cv2.imwrite(str(path), pixels):
        raise OSError(f"저장 실패: {path}")
    yield [str(log_ns), str(to_ns(msg.header.stamp)), path.name, msg.encoding]
```

**C++17**

{% raw %}
```cpp
struct PixelFormat {
  std::string_view encoding{};
  std::int32_t cv_type{0};
  std::string_view suffix{};
};

constexpr std::array<PixelFormat, 6U> kPixels{{{"mono8", CV_8UC1, ".png"},
                                               {"bgr8", CV_8UC3, ".png"},
                                               {"rgb8", CV_8UC3, ".png"},
                                               {"mono16", CV_16UC1, ".png"},
                                               {"16UC1", CV_16UC1, ".png"},
                                               {"32FC1", CV_32FC1, ".tiff"}}};

void image(const BagMessage& raw, const fs::path& stem, std::ostream& table) {
  auto msg = decode<sensor_msgs::msg::Image>(raw);
  const auto format = std::find_if(kPixels.begin(), kPixels.end(), [&msg](const PixelFormat& candidate) {
    return candidate.encoding == msg.encoding;
  });
  if (format == kPixels.end()) {
    throw std::runtime_error{"unsupported encoding: " + msg.encoding};
  }
  const auto step = static_cast<std::size_t>(msg.step);
  const std::size_t sample{static_cast<std::size_t>(CV_ELEM_SIZE1(format->cv_type))};
  const std::size_t row_bytes{static_cast<std::size_t>(CV_ELEM_SIZE(format->cv_type)) * msg.width};
  if ((step < row_bytes) || (msg.data.size() < (step * msg.height))) {
    throw std::runtime_error{"image data is too short"};
  }
  if (msg.is_bigendian != 0U) {
    for (std::size_t row{0U}; row < msg.height; ++row) {
      for (std::size_t at{0U}; at < row_bytes; at += sample) {
        const auto first = msg.data.begin() + static_cast<std::ptrdiff_t>((row * step) + at);
        std::reverse(first, first + static_cast<std::ptrdiff_t>(sample));
      }
    }
  }
  // step을 넘기면 행 끝의 padding을 건너뛴다
  const auto rows = static_cast<std::int32_t>(msg.height);
  const auto columns = static_cast<std::int32_t>(msg.width);
  const std::int32_t cv_type{format->cv_type};
  const cv::Mat view{rows, columns, cv_type, msg.data.data(), step};
  cv::Mat pixels{view};
  if (msg.encoding == "rgb8") {
    cv::cvtColor(view, pixels, cv::COLOR_RGB2BGR);
  }
  const fs::path path{file_path(stem, msg.header.stamp, format->suffix)};
  if (!cv::imwrite(path.string(), pixels)) {
    throw std::runtime_error{"cannot write " + path.string()};
  }
  put_file(table, raw, msg.header.stamp, path, msg.encoding);
}
```
{% endraw %}

목록에 없는 encoding은 오류로 멈춘다. `bayer_rggb8` 같은 Bayer 이미지는 `mono8`처럼 1채널로 저장하고 배열 이름을 함께 남기면 나중에 demosaic할 수 있다. OpenCV의 Bayer 상수는 이름을 붙이는 기준이 달라 ROS의 `bayer_rggb8`이 `COLOR_BayerBG2BGR`에 해당한다. `cv_bridge`도 이렇게 짝짓는다.

### 2.2 CompressedImage

`data`가 이미 JPEG이나 PNG 파일의 내용이므로 그대로 파일에 쓴다. 풀었다가 JPEG으로 다시 저장하면 손실이 한 번 더 생기고, PNG로 저장하면 화질은 그대로인데 파일만 커진다.

확장자는 `format`이 아니라 `data`의 첫 바이트로 정한다. `format`은 드라이버마다 `jpeg`, `rgb8; jpeg compressed bgr8`처럼 다르게 적는다. 앞의 `rgb8`은 압축하기 전 topic의 encoding이고, 파일의 채널 순서를 뜻하지 않는다.

`compressed_depth_image_transport`가 만든 메시지는 앞에 12바이트의 `ConfigHeader`(압축 방식 `int32`, 양자화 계수 `float32` 두 개)가 붙는다. 이 부분을 떼지 않으면 PNG로 열리지 않는다. 떼고 난 PNG의 뜻은 원래 encoding에 따라 다르다.

- **`16UC1`**: 픽셀 값이 원래의 depth다. 그대로 저장한다.
- **`32FC1`**: 픽셀 값 $$v$$는 양자화한 역수 depth다. 계수를 $$A$$, $$B$$라 하면 depth는 $$A/(v-B)$$이고 $$v=0$$은 값이 없는 픽셀이다. PNG를 depth로 읽으면 틀리므로 코드는 오류를 낸다.

**Python**

```python
def compressed(msg: Any, log_ns: int, stem: Path) -> Iterator[list[str]]:
    data = bytes(msg.data)
    if "compressedDepth" in msg.format:
        if not msg.format.startswith("16UC1"):
            raise ValueError(f"역수 depth는 따로 복원해야 한다: {msg.format}")
        data = data[12:]  # int32 하나와 float32 두 개로 된 ConfigHeader
    if data.startswith(b"\xff\xd8\xff"):
        suffix = ".jpg"
    elif data.startswith(b"\x89PNG"):
        suffix = ".png"
    else:
        raise ValueError(f"JPEG이나 PNG가 아니다: {msg.format}")
    path = stem.with_name(f"{stem.name}_{to_ns(msg.header.stamp)}{suffix}")
    path.write_bytes(data)
    yield [str(log_ns), str(to_ns(msg.header.stamp)), path.name, msg.format]
```

**C++17**

```cpp
template <std::size_t N>
[[nodiscard]] bool starts_with(const Bytes& data, const std::array<std::uint8_t, N>& magic) {
  return (data.size() >= N) && std::equal(magic.begin(), magic.end(), data.begin());
}

void compressed(const BagMessage& raw, const fs::path& stem, std::ostream& table) {
  constexpr std::array<std::uint8_t, 3U> jpeg{0xFFU, 0xD8U, 0xFFU};
  constexpr std::array<std::uint8_t, 4U> png{0x89U, 0x50U, 0x4EU, 0x47U};
  constexpr std::ptrdiff_t config_header{12};  // int32 하나와 float32 두 개로 된 ConfigHeader
  auto msg = decode<sensor_msgs::msg::CompressedImage>(raw);
  if (msg.format.find("compressedDepth") != std::string::npos) {
    if ((msg.format.rfind("16UC1", 0U) != 0U) || (msg.data.size() < 12U)) {
      throw std::runtime_error{"inverse depth needs its own decoder: " + msg.format};
    }
    static_cast<void>(msg.data.erase(msg.data.begin(), msg.data.begin() + config_header));
  }
  std::string_view suffix{".jpg"};
  if (starts_with(msg.data, png)) {
    suffix = ".png";
  } else if (!starts_with(msg.data, jpeg)) {
    throw std::runtime_error{"neither JPEG nor PNG: " + msg.format};
  } else {
    // JPEG이면 처음 정한 확장자를 쓴다
  }
  const fs::path path{file_path(stem, msg.header.stamp, suffix)};
  write_file(path, "", msg.data);
  put_file(table, raw, msg.header.stamp, path, msg.format);
}
```

첫 바이트가 JPEG도 PNG도 아니면 TIFF, RVL로 압축한 depth, H.264 같은 영상일 수 있다. 영상 codec은 frame 사이의 차이를 저장하므로 메시지 하나를 이미지 하나로 꺼낼 수 없고, 앞에서부터 차례로 decoding해야 한다.

### 2.3 PointCloud2

점 하나의 배치는 `fields`에 적혀 있다. `offset`은 점의 시작에서 센 위치, `datatype`은 1(`INT8`)부터 8(`FLOAT64`)까지의 번호, `count`는 원소 수다. 점과 점 사이는 `point_step`, 행과 행 사이는 `row_step`이다.

- `x, y, z, intensity`가 `float32` 네 개로 붙어 있다고 가정하지 않는다. `z`와 `intensity` 사이에 빈 4바이트가 있는 배치가 흔하고, `ring`은 보통 `uint16`이다. `offset`을 무시하면 다른 필드의 바이트를 숫자로 읽는다.
- `count`를 0으로 적는 드라이버가 있다. 코드는 1로 본다.
- `is_dense`가 false면 NaN인 점이 있을 수 있다. `height`가 1보다 큰 정렬된 point cloud에서 NaN을 지우면 행과 열의 관계가 깨지므로 추출할 때는 남긴다.
- 점별 시각의 이름, 자료형, 단위는 드라이버마다 다르다. Velodyne 드라이버는 `float32`인 `time`, Ouster 드라이버는 `uint32`인 `t`를 쓴다. 추출할 때 단위를 바꾸지 않고 자료형까지 그대로 옮긴다. 단위를 알아내는 방법은 따로 다뤘다.

PCD는 필드 이름과 자료형을 header에 적으므로 `ring`과 점별 시각을 잃지 않는다. 점 사이의 빈 바이트와 행 끝의 padding은 제외하고 붙여 쓴다. KITTI처럼 `float32` 네 개를 나열한 `.bin`은 필드 정보가 없어 순서와 자료형을 따로 적어 둬야 하고, `float64` 시각을 `float32`로 줄이면 정밀도가 떨어진다. PCD에는 frame 이름과 stamp를 적을 자리가 없어 목록 CSV에 남긴다.

**Python**

```python
# PointField.datatype: PCD의 (TYPE, SIZE)
POINT_TYPES = {1: ("I", 1), 2: ("U", 1), 3: ("I", 2), 4: ("U", 2),
               5: ("I", 4), 6: ("U", 4), 7: ("F", 4), 8: ("F", 8)}


def cloud(msg: Any, log_ns: int, stem: Path) -> Iterator[list[str]]:
    if msg.is_bigendian:
        raise ValueError("big-endian point cloud는 지원하지 않는다")
    fields = [(f.name, *POINT_TYPES[f.datatype], max(f.count, 1), f.offset) for f in msg.fields]
    layout = np.dtype({
        "names": [f[0] for f in fields],
        "formats": [(f"<{kind.lower()}{size}", (count,)) for _, kind, size, count, _ in fields],
        "offsets": [f[4] for f in fields], "itemsize": msg.point_step})
    points = np.ndarray((msg.height, msg.width), layout, msg.data,
                        strides=(msg.row_step, msg.point_step))
    header = "\n".join([
        "# .PCD v0.7 - Point Cloud Data file format", "VERSION 0.7",
        " ".join(["FIELDS", *(f[0] for f in fields)]),
        " ".join(["SIZE", *(str(f[2]) for f in fields)]),
        " ".join(["TYPE", *(f[1] for f in fields)]),
        " ".join(["COUNT", *(str(f[3]) for f in fields)]),
        f"WIDTH {msg.width}", f"HEIGHT {msg.height}", "VIEWPOINT 0 0 0 1 0 0 0",
        f"POINTS {msg.width * msg.height}", "DATA binary", ""])
    path = stem.with_name(f"{stem.name}_{to_ns(msg.header.stamp)}.pcd")
    path.write_bytes(header.encode() + recfunctions.repack_fields(points).tobytes())
    yield [str(log_ns), str(to_ns(msg.header.stamp)), path.name, msg.header.frame_id]
```

**C++17**

{% raw %}
```cpp
struct PointType {
  char kind{'F'};
  std::size_t size{0U};
};

// PointField.datatype 1~8의 PCD TYPE과 SIZE
constexpr std::array<PointType, 8U> kPointTypes{
    {{'I', 1U}, {'U', 1U}, {'I', 2U}, {'U', 2U}, {'I', 4U}, {'U', 4U}, {'F', 4U}, {'F', 8U}}};

void cloud(const BagMessage& raw, const fs::path& stem, std::ostream& table) {
  const auto msg = decode<sensor_msgs::msg::PointCloud2>(raw);
  const auto point_step = static_cast<std::size_t>(msg.point_step);
  const auto row_step = static_cast<std::size_t>(msg.row_step);
  if (msg.is_bigendian || (row_step < (point_step * msg.width)) ||
      (msg.data.size() < (row_step * msg.height))) {
    throw std::runtime_error{"unsupported point cloud layout"};
  }
  std::ostringstream names{};
  std::ostringstream sizes{};
  std::ostringstream kinds{};
  std::ostringstream counts{};
  for (const auto& field : msg.fields) {
    const PointType type{kPointTypes.at(static_cast<std::size_t>(field.datatype) - 1U)};
    const std::size_t count{static_cast<std::size_t>(std::max(field.count, 1U))};
    if ((field.offset + (type.size * count)) > point_step) {
      throw std::runtime_error{"field is outside of the point: " + field.name};
    }
    names << ' ' << field.name;
    sizes << ' ' << type.size;
    kinds << ' ' << type.kind;
    counts << ' ' << count;
  }
  Bytes packed{};
  for (std::size_t row{0U}; row < msg.height; ++row) {
    for (std::size_t column{0U}; column < msg.width; ++column) {
      const std::size_t point{(row * row_step) + (column * point_step)};
      for (const auto& field : msg.fields) {
        const std::size_t size{kPointTypes.at(static_cast<std::size_t>(field.datatype) - 1U).size *
                               static_cast<std::size_t>(std::max(field.count, 1U))};
        const auto first = msg.data.begin() + static_cast<std::ptrdiff_t>(point + field.offset);
        static_cast<void>(packed.insert(packed.end(), first, first + static_cast<std::ptrdiff_t>(size)));
      }
    }
  }
  std::ostringstream header{};
  header << "# .PCD v0.7 - Point Cloud Data file format\nVERSION 0.7\nFIELDS" << names.str() << "\nSIZE"
         << sizes.str() << "\nTYPE" << kinds.str() << "\nCOUNT" << counts.str() << "\nWIDTH " << msg.width
         << "\nHEIGHT " << msg.height << "\nVIEWPOINT 0 0 0 1 0 0 0\nPOINTS "
         << (static_cast<std::uint64_t>(msg.width) * msg.height) << "\nDATA binary\n";
  const fs::path path{file_path(stem, msg.header.stamp, ".pcd")};
  write_file(path, header.str(), packed);
  put_file(table, raw, msg.header.stamp, path, msg.header.frame_id);
}
```
{% endraw %}

## 3. 측정값과 궤적

### 3.1 Imu와 NavSatFix

`Imu`의 단위는 가속도 m/s², 각속도 rad/s다. g나 deg/s로 내보내는 드라이버도 있으므로, 정지한 구간에서 가속도의 크기가 9.8에 가까운지 본다. Covariance의 첫 원소에는 특별한 뜻이 있다.

| `covariance[0]` | 뜻 | 추출할 때 |
| :---: | --- | --- |
| -1 | 그 항목을 측정하지 않는다 | 빈칸 |
| 아홉 값이 모두 0 | Covariance를 모른다. 측정값은 유효하다 | 측정값을 적는다 |
| 그 밖의 값 | 분산 | 측정값을 적는다 |

6축 IMU는 `orientation_covariance[0]`이 -1이고 `orientation`에는 기본값 (0, 0, 0, 1)이나 0이 들어 있다. 이 표시를 보지 않으면 차가 한 번도 회전하지 않은 것처럼 보인다.

`NavSatFix`에서는 `status.status`가 0 이상인 행만 위치로 쓴다. -1은 위치를 구하지 못한 상태이고, Jazzy에는 값을 채우지 않았다는 뜻의 -2가 추가됐다. RTK fix와 float은 이 필드로 구분되지 않으므로 수신기의 고유 메시지를 함께 녹화해야 한다. `altitude`는 해발고도가 아니라 WGS 84 타원체고이고, 모르면 NaN이다. `position_covariance`는 동, 북, 위 순서의 m²다. `position_covariance_type`이 0이면 이 값을 쓰지 않는다.

**Python**

```python
def imu(msg: Any, log_ns: int, _: Path) -> Iterator[list[str]]:
    row = [str(log_ns), str(to_ns(msg.header.stamp))]
    for values, covariance in ((quat(msg.orientation), msg.orientation_covariance),
                               (xyz(msg.angular_velocity), msg.angular_velocity_covariance),
                               (xyz(msg.linear_acceleration), msg.linear_acceleration_covariance)):
        row += [""] * len(values) if covariance[0] == -1.0 else values
    yield row


def fix(msg: Any, log_ns: int, _: Path) -> Iterator[list[str]]:
    c = msg.position_covariance
    yield [str(log_ns), str(to_ns(msg.header.stamp)), str(msg.status.status), str(msg.status.service),
           *num(msg.latitude, msg.longitude, msg.altitude),
           str(msg.position_covariance_type), *num(c[0], c[4], c[8])]
```

**C++17**

```cpp
void imu(const BagMessage& raw, const fs::path& /*stem*/, std::ostream& table) {
  const auto msg = decode<sensor_msgs::msg::Imu>(raw);
  const auto& w = msg.angular_velocity;
  const auto& a = msg.linear_acceleration;
  table << raw.time_stamp << ',' << to_ns(msg.header.stamp) << ',';
  // covariance의 첫 원소가 -1이면 그 항목을 내지 않는 센서다
  if (msg.orientation_covariance[0] > -1.0) {
    put_quat(table, msg.orientation, ',');
  } else {
    table << ",,,";
  }
  table << ',';
  if (msg.angular_velocity_covariance[0] > -1.0) {
    put_xyz(table, {w.x, w.y, w.z}, ',');
  } else {
    table << ",,";
  }
  table << ',';
  if (msg.linear_acceleration_covariance[0] > -1.0) {
    put_xyz(table, {a.x, a.y, a.z}, ',');
  } else {
    table << ",,";
  }
  table << '\n';
}

void fix(const BagMessage& raw, const fs::path& /*stem*/, std::ostream& table) {
  const auto msg = decode<sensor_msgs::msg::NavSatFix>(raw);
  table << raw.time_stamp << ',' << to_ns(msg.header.stamp) << ','
        << static_cast<std::int32_t>(msg.status.status) << ',' << msg.status.service << ',' << msg.latitude
        << ',' << msg.longitude << ',' << msg.altitude << ','
        << static_cast<std::uint32_t>(msg.position_covariance_type) << ',' << msg.position_covariance[0]
        << ',' << msg.position_covariance[4] << ',' << msg.position_covariance[8] << '\n';
}
```

### 3.2 궤적과 TF

Odometry와 PoseStamped는 궤적 평가 도구가 읽는 TUM 형식으로 쓴다. 한 줄에 `timestamp tx ty tz qx qy qz qw`를 빈칸으로 나눠 적고, quaternion은 `w`가 마지막이다. Eigen의 생성자처럼 `w`를 먼저 받는 라이브러리로 전달할 때 순서를 바꾼다. Timestamp는 초 단위라서 `sec`과 `nanosec`을 문자열로 이어 붙인다. `sec + nanosec * 1e-9`로 계산하면 뒷자리가 바뀐다.

`Odometry`의 pose는 `header.frame_id` 기준이고 twist는 `child_frame_id` 기준이다. TUM에는 twist와 frame 이름이 들어가지 않으므로, 속도가 필요하면 `pose_stamped`처럼 함수를 따로 두고 CSV로 쓴다. 두 궤적을 비교하기 전에 같은 지점의 궤적인지도 확인한다. 하나는 IMU, 하나는 뒤 차축 중심이면 회전할 때마다 차이가 생긴다.

`TFMessage`는 메시지 하나에 transform이 여러 개 들어 있고 stamp도 원소마다 다르다. 첫 원소만 읽으면 나머지 frame이 사라진다. 각 행은 child frame의 원점과 방향을 parent frame에서 나타낸 값이다. `/tf_static`은 보통 시작할 때 한 번만 발행되므로 시간 구간으로 자르면 빠지기 쉽다. 이 topic은 구간과 관계없이 전부 꺼낸다. 센서에서 `map`까지처럼 여러 단계를 거친 pose는 이 표로 바로 얻을 수 없고, `tf2`의 buffer에 넣어 원하는 시각으로 조회해야 한다.

**Python**

```python
def tum(stamp: Any, pose: Any) -> list[str]:
    return [f"{stamp.sec}.{stamp.nanosec:09d}", *xyz(pose.position), *quat(pose.orientation)]


def odometry(msg: Any, _log_ns: int, _: Path) -> Iterator[list[str]]:
    yield tum(msg.header.stamp, msg.pose.pose)


def pose_stamped(msg: Any, _log_ns: int, _: Path) -> Iterator[list[str]]:
    yield tum(msg.header.stamp, msg.pose)


def transforms(msg: Any, log_ns: int, _: Path) -> Iterator[list[str]]:
    for t in msg.transforms:  # 메시지 하나에 여러 개가 들어 있다
        yield [str(log_ns), str(to_ns(t.header.stamp)), t.header.frame_id, t.child_frame_id,
               *xyz(t.transform.translation), *quat(t.transform.rotation)]
```

**C++17**

```cpp
void put_tum(std::ostream& table, const Stamp& stamp, const geometry_msgs::msg::Pose& pose) {
  table << stamp.sec << '.' << padded(static_cast<std::uint64_t>(stamp.nanosec), 9) << ' ';
  put_xyz(table, {pose.position.x, pose.position.y, pose.position.z}, ' ');
  table << ' ';
  put_quat(table, pose.orientation, ' ');
  table << '\n';
}

void odometry(const BagMessage& raw, const fs::path& /*stem*/, std::ostream& table) {
  const auto msg = decode<nav_msgs::msg::Odometry>(raw);
  put_tum(table, msg.header.stamp, msg.pose.pose);
}

void pose_stamped(const BagMessage& raw, const fs::path& /*stem*/, std::ostream& table) {
  const auto msg = decode<geometry_msgs::msg::PoseStamped>(raw);
  put_tum(table, msg.header.stamp, msg.pose);
}

void transforms(const BagMessage& raw, const fs::path& /*stem*/, std::ostream& table) {
  const auto msg = decode<tf2_msgs::msg::TFMessage>(raw);
  for (const auto& t : msg.transforms) {  // 메시지 하나에 여러 개가 들어 있다
    table << raw.time_stamp << ',' << to_ns(t.header.stamp) << ',' << t.header.frame_id << ','
          << t.child_frame_id << ',';
    const auto& move = t.transform.translation;
    put_xyz(table, {move.x, move.y, move.z}, ',');
    table << ',';
    put_quat(table, t.transform.rotation, ',');
    table << '\n';
  }
}
```

### 3.3 CAN frame

ROS 2 공통 메시지에는 CAN frame이 없고, 드라이버들은 흔히 `can_msgs/msg/Frame`을 쓴다. 필드는 `header`, `id`(`uint32`), `is_rtr`, `is_extended`, `is_error`, `dlc`(`uint8`), `data`(`uint8[8]`)다.

- `data`는 언제나 8바이트다. `dlc`만큼만 꺼내지 않으면 쓰이지 않은 바이트가 신호로 decoding된다.
- 숫자가 같아도 standard ID와 extended ID는 다른 메시지다. `is_extended`를 함께 남긴다.
- `is_rtr`인 frame에는 데이터가 없다. `is_error`인 frame은 decoding에서 제외한다.
- 이 타입은 Classical CAN만 담는다. CAN FD를 녹화했다면 다른 타입이 쓰였을 것이므로 그 정의를 확인한다.

물리값으로 바꾸는 일은 DBC를 적용하는 다음 단계로 남긴다. DBC의 신호 정의와 byte order는 [CAN의 frame 구조와 동작 원리]({% post_url 2026-12-26-comm-15-can-frame %})에서 다룬다. 원래의 바이트가 있으면 DBC가 바뀌어도 다시 계산할 수 있다.

**Python**

```python
def can(msg: Any, log_ns: int, _: Path) -> Iterator[list[str]]:
    size = 0 if msg.is_rtr else min(msg.dlc, 8)
    yield [str(log_ns), str(to_ns(msg.header.stamp)), f"{msg.id:X}", str(int(msg.is_extended)),
           str(int(msg.is_rtr)), str(int(msg.is_error)), str(msg.dlc), bytes(msg.data[:size]).hex()]
```

**C++17**

```cpp
void can(const BagMessage& raw, const fs::path& /*stem*/, std::ostream& table) {
  const auto msg = decode<can_msgs::msg::Frame>(raw);
  const std::size_t size{msg.is_rtr ? 0U : std::min(static_cast<std::size_t>(msg.dlc), msg.data.size())};
  table << raw.time_stamp << ',' << to_ns(msg.header.stamp) << ',' << std::hex << std::uppercase << msg.id
        << std::dec << ',' << msg.is_extended << ',' << msg.is_rtr << ',' << msg.is_error << ','
        << static_cast<std::uint32_t>(msg.dlc) << ',' << std::hex << std::nouppercase << std::setfill('0');
  for (std::size_t i{0U}; i < size; ++i) {
    table << std::setw(2) << static_cast<std::uint32_t>(msg.data.at(i));
  }
  table << std::dec << '\n';
}
```

`can_msgs`가 설치되어 있지 않으면 C++ 코드는 빌드되지 않는다. 이 함수와 include, 표의 줄을 삭제하고 5장의 방법으로 읽는다.

## 4. 타입 판별과 실행

`get_all_topics_and_types()`로 topic과 타입을 얻고, 표에 있는 타입만 골라 storage filter에 넣는다. Filter에 없는 topic은 저장 플러그인이 넘겨주지 않으므로 큰 이미지 topic을 역직렬화하지 않고 IMU만 꺼낼 수 있다. 빈 filter는 모든 topic을 뜻하므로 고른 것이 없을 때는 읽지 않는다. 처리하지 않은 topic은 `skip`으로 출력해 빠진 것을 알 수 있게 한다.

**Python**

```python
@dataclass(frozen=True)
class Rule:
    suffix: str
    header: str  # 비어 있으면 머리글을 쓰지 않고 빈칸으로 구분한다
    handler: Callable[[Any, int, Path], Iterator[list[str]]]


RULES = {
    "sensor_msgs/msg/Image": Rule(".csv", "log_ns,stamp_ns,file,encoding", image),
    "sensor_msgs/msg/CompressedImage": Rule(".csv", "log_ns,stamp_ns,file,format", compressed),
    "sensor_msgs/msg/PointCloud2": Rule(".csv", "log_ns,stamp_ns,file,frame_id", cloud),
    "sensor_msgs/msg/Imu": Rule(".csv", "log_ns,stamp_ns,qx,qy,qz,qw,wx,wy,wz,ax,ay,az", imu),
    "sensor_msgs/msg/NavSatFix": Rule(
        ".csv", "log_ns,stamp_ns,status,service,lat_deg,lon_deg,alt_m,cov_type,var_e,var_n,var_u", fix),
    "nav_msgs/msg/Odometry": Rule(".tum", "", odometry),
    "geometry_msgs/msg/PoseStamped": Rule(".tum", "", pose_stamped),
    "tf2_msgs/msg/TFMessage": Rule(".csv", "log_ns,stamp_ns,parent,child,x,y,z,qx,qy,qz,qw", transforms),
    "can_msgs/msg/Frame": Rule(".csv", "log_ns,stamp_ns,id,extended,rtr,error,dlc,data", can),
}


def extract(uri: str, out_dir: Path) -> bool:
    """꺼낸 메시지 수가 bag에 적힌 수와 모두 같으면 True."""
    reader = SequentialReader()
    reader.open(StorageOptions(uri=uri, storage_id="mcap"), ConverterOptions("", ""))
    expected = {t.topic_metadata.name: t.message_count
                for t in reader.get_metadata().topics_with_message_count}
    types = {t.name: t.type for t in reader.get_all_topics_and_types()}
    chosen = {name: RULES[kind] for name, kind in sorted(types.items()) if kind in RULES}
    for name in sorted(types.keys() - chosen.keys()):
        print(f"skip {name} {types[name]}")
    if not chosen:
        return True
    reader.set_filter(StorageFilter(topics=list(chosen)))

    tables, counts = {}, dict.fromkeys(chosen, 0)
    for name, rule in chosen.items():
        stem = out_dir / name.lstrip("/")
        stem.mkdir(parents=True, exist_ok=True)
        tables[name] = Path(f"{stem}{rule.suffix}").open("w", encoding="utf-8", newline="\n")
        if rule.header:
            tables[name].write(rule.header + "\n")
    classes = {name: get_message(types[name]) for name in chosen}
    while reader.has_next():
        name, raw, log_ns = reader.read_next()
        rule = chosen[name]
        stem = out_dir / name.lstrip("/") / f"{counts[name]:06d}"
        for row in rule.handler(deserialize_message(raw, classes[name]), log_ns, stem):
            tables[name].write(("," if rule.header else " ").join(row) + "\n")
        counts[name] += 1
    for table in tables.values():
        table.close()
    for name, count in counts.items():
        print(f"{name} {types[name]} {count}/{expected[name]}")
    return all(count == expected[name] for name, count in counts.items())


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: extract <bag> <out_dir>")
    sys.exit(0 if extract(sys.argv[1], Path(sys.argv[2])) else 1)
```

**C++17**

{% raw %}
```cpp
using Handler = void (*)(const BagMessage&, const fs::path&, std::ostream&);

struct Rule {
  std::string_view type{};
  std::string_view suffix{};
  std::string_view header{};  // 비어 있으면 머리글을 쓰지 않는다
  Handler handler{nullptr};
};

constexpr std::array<Rule, 9U> kRules{
    {{"sensor_msgs/msg/Image", ".csv", "log_ns,stamp_ns,file,encoding\n", &image},
     {"sensor_msgs/msg/CompressedImage", ".csv", "log_ns,stamp_ns,file,format\n", &compressed},
     {"sensor_msgs/msg/PointCloud2", ".csv", "log_ns,stamp_ns,file,frame_id\n", &cloud},
     {"sensor_msgs/msg/Imu", ".csv", "log_ns,stamp_ns,qx,qy,qz,qw,wx,wy,wz,ax,ay,az\n", &imu},
     {"sensor_msgs/msg/NavSatFix", ".csv",
      "log_ns,stamp_ns,status,service,lat_deg,lon_deg,alt_m,cov_type,var_e,var_n,var_u\n", &fix},
     {"nav_msgs/msg/Odometry", ".tum", "", &odometry},
     {"geometry_msgs/msg/PoseStamped", ".tum", "", &pose_stamped},
     {"tf2_msgs/msg/TFMessage", ".csv", "log_ns,stamp_ns,parent,child,x,y,z,qx,qy,qz,qw\n", &transforms},
     {"can_msgs/msg/Frame", ".csv", "log_ns,stamp_ns,id,extended,rtr,error,dlc,data\n", &can}}};

struct Output {
  Handler handler{nullptr};
  std::string type{};
  fs::path folder{};
  std::ofstream table{};
  std::uint64_t count{0U};
};

// 꺼낸 메시지 수가 bag에 적힌 수와 모두 같으면 true
[[nodiscard]] bool extract(const std::string& uri, const fs::path& out_dir) {
  rosbag2_storage::StorageOptions options{};
  options.uri = uri;
  options.storage_id = "mcap";
  rosbag2_cpp::Reader reader{};
  reader.open(options);

  std::map<std::string, std::string> types{};  // 이름순으로 돈다
  for (const auto& topic : reader.get_all_topics_and_types()) {
    types[topic.name] = topic.type;
  }
  std::map<std::string, Output> outputs{};
  rosbag2_storage::StorageFilter filter{};
  for (const auto& [name, type] : types) {
    const std::string_view wanted{type};
    const auto rule = std::find_if(kRules.begin(), kRules.end(),
                                   [wanted](const Rule& candidate) { return candidate.type == wanted; });
    if (rule == kRules.end()) {
      std::cout << "skip " << name << ' ' << type << '\n';
    } else {
      Output& output{outputs[name]};
      output.handler = rule->handler;
      output.type = type;
      output.folder = out_dir / name.substr(1U);
      static_cast<void>(fs::create_directories(output.folder));
      output.table.exceptions(std::ios::badbit | std::ios::failbit);
      output.table.open(output.folder.string() + std::string{rule->suffix});
      output.table << rule->header << std::setprecision(17);  // float64를 되읽어도 같은 값이 되는 자릿수
      filter.topics.push_back(name);
    }
  }
  bool complete{true};
  if (!outputs.empty()) {
    reader.set_filter(filter);
    while (reader.has_next()) {
      const auto message = reader.read_next();
      Output& output{outputs.at(message->topic_name)};
      output.handler(*message, output.folder / padded(output.count, 6), output.table);
      ++output.count;
    }
    std::map<std::string, std::uint64_t> expected{};
    for (const auto& topic : reader.get_metadata().topics_with_message_count) {
      expected[topic.topic_metadata.name] = topic.message_count;
    }
    for (const auto& [name, output] : outputs) {
      complete = complete && (output.count == expected[name]);
      std::cout << name << ' ' << output.type << ' ' << output.count << '/' << expected[name] << '\n';
    }
  }
  return complete;
}

std::int32_t run(const std::int32_t argc, const char* const* const argv) {
  std::int32_t status{1};
  try {
    if (argc != 3) {
      std::cerr << "usage: extract <bag> <out_dir>\n";
    } else if (extract(argv[1], fs::path{argv[2]})) {
      status = 0;
    } else {
      std::cerr << "message count mismatch\n";
    }
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
  }
  return status;
}

}  // namespace

std::int32_t main(std::int32_t argc, char* argv[]) {
  std::int32_t status{1};
  try {
    status = run(argc, argv);
  } catch (...) {
    status = 2;
  }
  return status;
}
```
{% endraw %}

```bash
source /opt/ros/humble/setup.bash
python3 extract.py my_bag out
```

C++ 프로그램은 5장의 `custom.cpp`까지 함께 이렇게 빌드한다.

```cmake
cmake_minimum_required(VERSION 3.16)
project(mcap_extract CXX)
set(CMAKE_CXX_STANDARD 17)
set(EXTRACT_DEPS rclcpp rosbag2_cpp sensor_msgs nav_msgs geometry_msgs tf2_msgs can_msgs)
foreach(package ament_cmake ${EXTRACT_DEPS} OpenCV mcap_vendor rosx_introspection)
  find_package(${package} REQUIRED)
endforeach()
add_executable(extract extract.cpp)
ament_target_dependencies(extract ${EXTRACT_DEPS} OpenCV)
add_executable(custom custom.cpp)
target_link_libraries(custom mcap_vendor::mcap rosx_introspection::rosx_introspection)
```

```bash
cmake -S . -B build
cmake --build build
./build/extract my_bag out
```

특정 타입만 꺼내려면 `RULES`(C++은 `kRules`)에서 필요한 줄만 남긴다. 새 타입은 함수 하나와 표의 한 줄을 더한다.

> Jazzy에서는 C++의 `time_stamp`가 `recv_timestamp`로 바뀌었다.
{: .prompt-info }

## 5. 사용자 정의 메시지

앞의 프로그램은 메시지 패키지가 설치된 컴퓨터에서만 그 타입을 읽는다. MCAP은 Schema 레코드에 `.msg` 정의를 하위 타입까지 담고 있으므로, 이 정의로 해석하면 패키지가 없어도 된다. Python은 `rosbags`, C++은 `mcap`과 `rosx_introspection`(`ros-humble-rosx-introspection`)을 썼다. Python 쪽은 ROS가 없어도 동작한다. ROS 2 메시지를 읽는 다른 Python 라이브러리로 `mcap-ros2-support`가 있다.

중첩된 필드와 길이가 변하는 배열은 CSV의 열로 펴기 어려워 메시지 하나를 JSON 한 줄로 쓴다.

**Python**

```python
"""MCAP에 저장된 정의로 topic 하나를 JSON Lines로 꺼낸다. 사용법: python3 custom.py <bag> <topic>"""
import json
import sys
from dataclasses import MISSING, fields, is_dataclass
from pathlib import Path
from typing import Any

from rosbags.highlevel import AnyReader


def plain(value: Any) -> Any:
    if is_dataclass(value):
        # 상수와 타입 이름은 기본값이 있는 필드로 들어 있다
        return {f.name: plain(getattr(value, f.name)) for f in fields(value) if f.default is MISSING}
    if isinstance(value, list):
        return [plain(v) for v in value]
    return value.tolist() if hasattr(value, "tolist") else value


def dump(bag: Path, topic: str) -> None:
    with AnyReader([bag]) as reader:
        chosen = [c for c in reader.connections if c.topic == topic]
        if not chosen:
            raise ValueError(f"topic이 없다: {topic}")
        for connection, log_ns, raw in reader.messages(connections=chosen):
            message = plain(reader.deserialize(raw, connection.msgtype))
            print(json.dumps({"log_ns": log_ns, "message": message}, ensure_ascii=False))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: custom <bag> <topic>")
    dump(Path(sys.argv[1]), sys.argv[2])
```

**C++17**

```cpp
#include <cstddef>
#include <cstdint>
#include <exception>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <string_view>

#include <mcap/reader.hpp>
#include <rosx_introspection/ros_parser.hpp>

namespace {

void dump(const std::string_view file, const std::string_view topic) {
  mcap::McapReader reader{};
  if (!reader.open(file).ok()) {
    throw std::runtime_error{"cannot open the file"};
  }
  mcap::ReadMessageOptions options{};
  options.topicFilter = [topic](const std::string_view name) { return name == topic; };
  options.readOrder = mcap::ReadMessageOptions::ReadOrder::LogTimeOrder;
  const auto on_problem = [](const mcap::Status& problem) { throw std::runtime_error{problem.message}; };

  std::map<mcap::SchemaId, RosMsgParser::Parser> parsers{};
  RosMsgParser::ROS2_Deserializer deserializer{};
  for (const auto& view : reader.readMessages(on_problem, options)) {
    if ((view.schema == nullptr) || (view.schema->encoding != "ros2msg")) {
      throw std::runtime_error{"the topic has no ros2msg schema"};
    }
    auto parser = parsers.find(view.schema->id);
    if (parser == parsers.end()) {
      std::string definition{};
      for (const std::byte byte : view.schema->data) {
        definition.push_back(static_cast<char>(byte));
      }
      parser = parsers.try_emplace(view.schema->id, std::string{topic},
                                   RosMsgParser::ROSType{view.schema->name}, definition).first;
      // 기본값은 원소가 100개를 넘는 배열을 버린다
      parser->second.setMaxArrayPolicy(RosMsgParser::Parser::DISCARD_LARGE_ARRAYS, 10'000U);
    }
    // MCAP은 std::byte로, 해석기는 uint8_t로 바이트를 받는다
    const auto* const bytes = reinterpret_cast<const std::uint8_t*>(view.message.data);
    std::string json{};
    constexpr std::int32_t indent{0};
    constexpr bool ignore_constants{true};  // false면 상수가 있는 메시지에서 읽는 위치가 어긋난다
    if (!parser->second.deserializeIntoJson({bytes, view.message.dataSize}, &json, &deserializer, indent,
                                            ignore_constants)) {
      throw std::runtime_error{"an array is longer than the limit"};
    }
    std::cout << "{\"log_ns\": " << view.message.logTime << ", \"message\": " << json << "}\n";
  }
}

std::int32_t run(const std::int32_t argc, const char* const* const argv) {
  std::int32_t status{1};
  try {
    if (argc == 3) {
      dump(argv[1], argv[2]);
      status = 0;
    } else {
      std::cerr << "usage: custom <file.mcap> <topic>\n";
    }
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
  }
  return status;
}

}  // namespace

std::int32_t main(std::int32_t argc, char* argv[]) {
  std::int32_t status{1};
  try {
    status = run(argc, argv);
  } catch (...) {
    status = 2;
  }
  return status;
}
```

```bash
python3 custom.py my_bag /diagnostics > diagnostics.jsonl
./build/custom my_bag/my_bag_0.mcap /diagnostics > diagnostics.jsonl
```

MCAP은 바이트를 `std::byte`로 전달하고 해석기는 `uint8_t`로 받으므로 이 경계에서 포인터의 형을 바꾼다.

`rosx_introspection`의 기본값 두 개를 바꿔야 했다. 원소가 100개를 넘는 배열은 버리고, 상수도 출력하려 한다. 상수가 있는 `DiagnosticStatus`나 `NavSatStatus`를 기본값으로 읽으면 `not enough data to decode` 오류가 났고, 상수를 빼도록 지정하면 정상으로 읽혔다(2.2.0).

Schema가 비어 있는 파일도 있다. Humble의 MCAP 플러그인은 녹화하는 컴퓨터에서 `.msg` 파일을 찾지 못하면 오류를 출력하고 정의가 빈 Schema를 쓴다. 이런 파일은 녹화할 때와 같은 버전의 정의가 따로 있어야 읽을 수 있다. 값에 NaN이 있으면 두 프로그램 모두 `NaN`을 쓰는데 이는 JSON 표준에 없는 표기라 거부하는 도구가 있다.

## 6. 추출 결과의 확인

1. **메시지 수**: 프로그램이 `꺼낸 수/bag에 적힌 수`를 topic마다 출력하고, 하나라도 다르면 0이 아닌 값으로 끝난다. TF는 메시지 하나가 여러 행이 되므로 행의 수와 비교하지 않는다.
2. **값**: 추출한 파일을 다시 읽어 메시지와 비교한다. 이미지는 padding을 제외한 픽셀 배열, PCD는 필드별 배열이 모두 같아야 한다. `CompressedImage`는 `data`와 파일의 바이트가 같은지 본다. NaN은 자기 자신과도 다르므로 `np.array_equal(a, b, equal_nan=True)`를 쓴다.
3. **눈으로 볼 것**: 색, 기울어짐, depth의 단위는 몇 장을 열어 확인한다. 같은 코드의 오해가 쓰기와 읽기에 모두 들어 있으면 왕복 비교를 통과한다.
4. **시각**: `stamp_ns`가 0이거나 뒤로 가는 행, `log_ns - stamp_ns`가 음수이거나 갑자기 변하는 행을 찾는다.

이 글의 코드는 표의 타입을 모두 넣은 작은 bag을 만들어 확인했다. 두 언어의 출력 파일은 바이트까지 같았고, 이미지(행 끝의 padding과 big-endian 포함)와 PCD를 되읽은 값은 넣은 값과 같았다. PCD는 PCL 1.12로도 열었다. JSON은 해석한 값을 비교했다. 실제 드라이버의 메시지로 시험한 것은 아니므로, 가진 bag에서 위의 순서로 다시 확인한다.

추출하기 전에 topic이나 구간을 줄이거나 끊긴 파일을 복구하는 방법은 [MCAP 파일의 편집과 복구]({% post_url 2026-12-26-daq-07-mcap-edit %})에 있다.

## 정리

- 타입 이름으로 처리 함수를 고르고, 필요한 topic만 storage filter로 읽는다.
- Image는 `encoding`, `step`, `is_bigendian`을, PointCloud2는 `fields`의 `offset`과 `datatype`을 따라 읽는다. CompressedImage는 다시 압축하지 않는다.
- `covariance[0] = -1`, `status < 0`, NaN은 값이 없다는 표시다. 0이나 정상값으로 바꾸지 않는다.
- `log_time`과 `header.stamp`를 모두 나노초 정수로 남긴다.
- 패키지가 없는 타입은 MCAP에 저장된 정의로 읽는다.

## 참고 자료

- sensor_msgs 메시지 정의(Humble): <https://github.com/ros2/common_interfaces/tree/humble/sensor_msgs/msg>
- 이미지 encoding 목록: <https://github.com/ros2/common_interfaces/blob/humble/sensor_msgs/include/sensor_msgs/image_encodings.hpp>
- NavSatStatus(Jazzy): <https://github.com/ros2/common_interfaces/blob/jazzy/sensor_msgs/msg/NavSatStatus.msg>
- nav_msgs 메시지 정의: <https://github.com/ros2/common_interfaces/tree/humble/nav_msgs/msg>
- tf2_msgs/TFMessage: <https://github.com/ros2/geometry2/blob/humble/tf2_msgs/msg/TFMessage.msg>
- can_msgs/Frame: <https://github.com/ros-industrial/ros_canopen/blob/dashing-devel/can_msgs/msg/Frame.msg>
- REP 118, Depth Images: <https://www.ros.org/reps/rep-0118.html>
- cv_bridge의 Bayer 변환: <https://github.com/ros-perception/vision_opencv/blob/humble/cv_bridge/src/cv_bridge.cpp>
- compressed_depth_image_transport의 codec: <https://github.com/ros-perception/image_transport_plugins/blob/humble/compressed_depth_image_transport/src/codec.cpp>
- 점별 시각의 자료형: <https://github.com/ros-drivers/velodyne/blob/ros2/velodyne_pointcloud/include/velodyne_pointcloud/pointcloudXYZIRT.hpp>, <https://github.com/ouster-lidar/ouster-ros/blob/ros2/ouster-ros/include/ouster_ros/os_point.h>
- PCD 파일 형식: <https://pointclouds.org/documentation/tutorials/pcd_file_format.html>
- TUM RGB-D 데이터셋의 궤적 형식: <https://cvg.cit.tum.de/data/datasets/rgbd-dataset/file_formats>
- rosbag2 StorageFilter: <https://github.com/ros2/rosbag2/blob/humble/rosbag2_storage/include/rosbag2_storage/storage_filter.hpp>
- rosbag2 MCAP 플러그인: <https://github.com/ros2/rosbag2/blob/humble/rosbag2_storage_mcap/src/mcap_storage.cpp>
- rosbags AnyReader: <https://ternaris.gitlab.io/rosbags/topics/highlevel.html>
- rosx_introspection: <https://github.com/facontidavide/rosx_introspection>
- mcap-ros2-support: <https://github.com/foxglove/mcap/tree/main/python/mcap-ros2-support>

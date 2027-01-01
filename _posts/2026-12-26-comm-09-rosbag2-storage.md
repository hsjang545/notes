---
title: "ROS 2 bag의 SQLite3와 MCAP 저장 형식 비교"
description: "rosbag2 녹화에 MCAP을 권하는 이유와 SQLite3와의 차이. 파일 구조, 쓰기 속도, viewer 지원, 녹화 설정을 비교한다."
date: 2026-12-26 09:00:00 +0900
categories: [ROS 2, rosbag2]
tags: [rosbag2, mcap, sqlite3, cdr, serialization, qos]
series: comm
series_order: 9
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: SQLite3와 MCAP 가운데 무엇으로 녹화할지 정한다.
> - **대상**: ROS 2로 센서 데이터를 녹화하거나 녹화된 bag을 분석하는 사람
> - **다루는 내용**
>   1. **권장 형식과 이유**: MCAP을 권하는 이유와 SQLite3가 나은 경우
>   2. **상세 비교**: 항목별 차이
>   3. **파일 구조**: 두 형식의 내부와 공통 부분
>   4. **쓰기 속도**: 공개 benchmark의 설정별 결과
>   5. **Viewer 지원**: 도구별로 열 수 있는 형식과 용도
>   6. **녹화 설정**: 압축, 분할, cache, QoS
> - **기준 환경**: ROS 2 Humble, Jazzy
{: .prompt-summary }

## 1. 권장 형식과 이유

**새로 녹화한다면 MCAP을 쓴다. 기본 형식이 SQLite3인 Humble에서도 플러그인을 설치해 MCAP으로 녹화하는 것을 권한다.**

### 1.1 MCAP을 권하는 이유

- **대용량 센서 데이터를 빠르게 쓴다.** 카메라 영상과 point cloud처럼 큰 메시지를 여러 센서에서 동시에 받으면 저장 속도가 모자라 메시지를 잃을 수 있다. 1 MiB 메시지를 기본 설정으로 쓴 공개 benchmark에서 MCAP은 2132.0 MiB/s, SQLite3는 1184.9 MiB/s로 약 1.8배 차이가 났다. 작은 메시지가 섞이면 두 형식이 비슷하다(4장).
- **다른 PC나 협업하는 사람에게 파일만 넘겨도 읽을 수 있다.** 메시지 정의가 파일에 함께 저장되므로, 사용자 정의 메시지도 Foxglove 같은 도구에서 메시지 패키지 없이 열린다. Humble의 `.db3`에는 정의가 없어서 받는 쪽도 같은 메시지 패키지를 갖춰야 한다.
- **시간이 지나도 해석할 수 있다.** 메시지 패키지가 바뀌거나 없어져도 녹화할 때의 정의가 파일에 남아 있다.
- **이후 배포판과 이어진다.** Iron부터 MCAP이 rosbag2의 기본 형식이다. Humble에서도 플러그인만 설치하면 쓸 수 있어, 배포판을 올려도 저장 형식을 바꿀 필요가 없다.
- **녹화가 끊겨도 복구할 수 있다.** 프로그램이 멈추거나 전원이 나가도 저장 장치에 기록된 완성된 chunk까지는 읽는다. SQLite3는 기본 설정에서 파일이 손상될 수 있다.
- **지원하는 도구가 많다.** Foxglove, Lichtblick, PlotJuggler, Rerun에서 바로 열린다(5장).
- **ROS가 없는 환경에서도 쓴다.** `mcap` CLI와 여러 언어의 라이브러리로 내용을 확인하고 필요한 topic을 꺼낼 수 있다.
- **압축해도 필요한 구간을 바로 찾는다.** Chunk 단위로 압축하고 색인을 유지하므로 파일 전체를 풀지 않아도 된다.

### 1.2 Humble에서 MCAP으로 녹화하기

```bash
sudo apt install ros-humble-rosbag2-storage-mcap
ros2 bag record -s mcap -o run_001 /imu /lidar/points
```

재생하거나 변환할 컴퓨터에도 같은 플러그인을 설치한다. 이미 `.db3`로 녹화한 bag은 `ros2 bag convert`로 옮긴다. 사용자 정의 메시지는 그 패키지를 설치한 환경에서 변환해야 정의가 함께 들어간다.

### 1.3 SQLite3가 나은 경우

- Humble의 rqt_bag으로 확인해야 한다. 이 버전은 MCAP을 읽지 못한다.
- `.db3`를 SQL로 직접 읽는 도구를 이미 쓰고 있다. 전원이 끊길 수 있는 환경이면 `resilient` 설정을 켜고, 떨어진 쓰기 속도로 충분한지 확인한다.

## 2. 상세 비교

| 구분 | 항목 | SQLite3 | MCAP |
| :---: | :---: | :---: | :---: |
| 기본 | 확장자 | `.db3` | `.mcap` |
| | 기본 형식인 배포판 | Humble까지 | Iron부터 |
| | 파일의 성격 | 관계형 데이터베이스 | 이어 쓰는 레코드의 나열 |
| 저장 내용 | 메시지 | CDR 바이트 | CDR 바이트(같음) |
| | 메시지 정의 | Iron부터 저장 | 항상 저장 |
| 쓰기 | 1 MiB 메시지, 기본 설정 | 1184.9 MiB/s | 2132.0 MiB/s |
| | 녹화가 끊겼을 때 | 기본 설정에서는 손상될 수 있음 | 완성된 chunk까지 읽음 |
| | 압축 | rosbag2의 파일·메시지 압축 | Chunk 압축(색인을 유지) |
| 읽기 | 시간 구간 찾기 | `timestamp` 색인 | ChunkIndex와 MessageIndex |
| | ROS 없이 읽기 | `sqlite3`로 조회, CDR 해석은 따로 | `mcap` CLI와 여러 언어의 라이브러리 |
| | 직접 여는 viewer | Foxglove, Lichtblick, rqt_bag | Foxglove, Lichtblick, PlotJuggler, Rerun, rqt_bag(Jazzy 이후) |
| 편집 | 사후 수정 | SQL로 행을 수정 | 새 파일로 다시 씀 |

_표 1. SQLite3와 MCAP의 차이. 쓰기 속도의 조건은 4장에 있다._

## 3. 파일 구조

### 3.1 저장 플러그인

rosbag2는 녹화와 재생을 맡는 부분과 파일에 쓰는 부분이 나뉘어 있다. 파일에 쓰는 부분은 플러그인이고 `-s` 옵션으로 고른다.

```mermaid
flowchart LR
    T["Subscription<br/>(직렬화된 메시지)"] --> C["Cache<br/>(double buffer)"]
    C --> W["Writer<br/>(분할, 압축)"]
    W --> S["sqlite3 플러그인<br/>.db3"]
    W --> M["mcap 플러그인<br/>.mcap"]
    W --> Y["metadata.yaml"]
```
_그림 1. 녹화 경로. 메시지는 받은 바이트 그대로 저장되고 역직렬화되지 않는다._

기본 형식은 Iron에서 바뀌었다.

| 배포판 | 기본 저장 형식 | 다른 형식을 쓰려면 |
| :---: | :---: | --- |
| Humble | SQLite3 | `ros-humble-rosbag2-storage-mcap`을 설치하고 `-s mcap` |
| Iron 이후(Jazzy, Kilted, Lyrical) | MCAP | `-s sqlite3` |

bag은 파일 하나가 아니라 폴더다. 폴더에는 데이터 파일과 `metadata.yaml`이 들어 있다.

### 3.2 메시지의 바이트(CDR)

두 형식 모두 메시지를 CDR(Common Data Representation) 바이트로 저장한다. DDS가 네트워크로 보내는 것과 같은 바이트다. `std_msgs/msg/String`에 "hello"를 넣으면 다음과 같다.

```text
00 01 00 00              헤더: little-endian CDR
06 00 00 00              문자열 길이 6 (h e l l o + NUL)
68 65 6c 6c 6f 00        "hello\0"
```

필드 값만 정의된 순서대로 놓이고 필드 이름은 없다. 각 값은 자기 크기의 배수 위치에 놓이며 필요하면 padding이 들어간다. 따라서 메시지 정의가 없으면 바이트를 해석할 수 없고, 정의가 바뀌면 옛 데이터를 잘못 읽는다. `float32` 필드 두 개의 순서만 바뀐 경우에는 오류도 없이 두 값이 뒤바뀐다.

이 때문에 bag 안에 메시지 정의가 있는지가 중요하다. MCAP은 Humble에서도 정의를 함께 저장한다. SQLite3는 Iron부터 저장하므로, Humble에서 만든 `.db3`에 사용자 정의 메시지가 있다면 그때의 메시지 패키지를 따로 보관해야 한다.

### 3.3 SQLite3

`.db3`는 일반적인 SQLite 데이터베이스다. Humble이 만드는 table은 다음과 같다.

| Table | 주요 열 |
| :---: | --- |
| `topics` | `id`, `name`, `type`, `serialization_format`, `offered_qos_profiles` |
| `messages` | `id`, `topic_id`, `timestamp`(수신 시각, ns), `data`(CDR 바이트) |
| `schema`, `metadata` | Schema 버전, 배포판, `metadata.yaml`과 같은 내용 |

`messages.timestamp`에 색인이 하나 있다. Iron부터는 메시지 정의를 담는 `message_definitions` table이 더해진다. ROS 없이 `sqlite3` 명령으로 바로 조회할 수 있다는 점이 편리하다.

```sql
SELECT t.name, COUNT(*), (MAX(m.timestamp) - MIN(m.timestamp)) / 1e9 AS span_s
FROM messages AS m JOIN topics AS t ON m.topic_id = t.id GROUP BY t.id;
```

기본 설정은 `journal_mode=MEMORY`, `synchronous=OFF`로 속도를 우선한다. 쓰는 도중 전원이 끊기면 데이터베이스가 손상될 수 있다. `--storage-preset-profile resilient`를 주면 WAL을 쓰는 안전한 설정으로 바뀌고 쓰기 속도가 떨어진다.

### 3.4 MCAP

MCAP은 앞에서부터 이어 쓰는 레코드의 나열이다. 레코드는 opcode 1바이트, 내용의 길이 8바이트(little-endian), 내용으로 이루어진다.

```mermaid
flowchart TB
    M1["Magic (8바이트)"] --> H["Header<br/>profile = ros2"]
    H --> D["Data section<br/>Chunk, MessageIndex, Chunk, MessageIndex, ..."]
    D --> E["DataEnd"]
    E --> S["Summary section<br/>Schema, Channel, Statistics, ChunkIndex, ..."]
    S --> F["Footer<br/>summary의 위치"]
    F --> M2["Magic (8바이트)"]
```
_그림 2. Humble의 rosbag2가 만든 MCAP 파일의 레코드 순서._

| 레코드 | 내용 |
| :---: | --- |
| Schema | 메시지 형식의 이름과 정의(`.msg` 본문) |
| Channel | Topic 이름, 직렬화 형식, 참조하는 Schema, QoS metadata |
| Message | Channel 번호, `log_time`, `publish_time`, CDR 바이트 |
| Chunk | Schema, Channel, Message를 묶은 덩어리. 압축과 CRC의 단위 |
| MessageIndex | 바로 앞 Chunk 안에서 각 메시지의 시각과 위치 |
| ChunkIndex | Chunk마다 시작·끝 시각과 파일에서의 위치 |
| Statistics | Channel별 메시지 수, 전체 시간 범위 |

읽는 프로그램은 파일 끝의 Footer에서 summary의 위치를 찾고, ChunkIndex로 필요한 시간대의 chunk만 읽는다. 큰 파일에서 짧은 구간을 꺼낼 때 전체를 읽지 않아도 되는 것은 이 색인 덕분이다. Chunk 크기는 rosbag2 플러그인에서 기본 768 KiB다. Chunk를 크게 하면 압축률이 좋아지고 색인이 작아지지만, 메시지 하나를 읽으려고 풀어야 하는 양과 녹화가 끊겼을 때 잃는 양이 늘어난다.

녹화가 강제로 끝나면 summary와 Footer가 없다. 앞쪽의 완성된 chunk는 그대로 남아 있으므로 순서대로 읽어 복구할 수 있다 ([MCAP 파일의 편집과 복구]({% post_url 2026-12-26-daq-07-mcap-edit %})).

`log_time`은 녹화 노드가 메시지를 받은 시각이다. `publish_time`은 규격에서 발행한 시각을 뜻하지만, Humble의 플러그인은 여기에도 `log_time`과 같은 값을 쓴다. Jazzy부터 두 값을 `recv_timestamp`와 `send_timestamp`로 구분해 저장한다. 센서가 측정한 시각은 둘 다 아니며 메시지 안의 `header.stamp`에 있다.

#### 파일이 정상으로 닫혔는지 확인

구조가 단순해 라이브러리 없이도 레코드를 훑을 수 있다. 다음 프로그램은 내용을 건너뛰면서 레코드 수를 세고, Footer와 끝의 magic이 있는지 확인한다. 실제 파일에는 `scan`에 파일 stream을 전달한다. 내용을 읽지 않으므로 파일이 커도 오래 걸리지 않는다.

**Python**

```python
"""MCAP 최상위 레코드를 세고 파일이 정상으로 닫혔는지 확인한다."""
import io
import struct
from collections import Counter
from typing import BinaryIO

MAGIC = b"\x89MCAP0\r\n"
FOOTER = 0x02
NAMES = {
    0x01: "Header", 0x02: "Footer", 0x03: "Schema", 0x04: "Channel", 0x05: "Message",
    0x06: "Chunk", 0x07: "MessageIndex", 0x08: "ChunkIndex", 0x09: "Attachment",
    0x0A: "AttachmentIndex", 0x0B: "Statistics", 0x0C: "Metadata", 0x0D: "MetadataIndex",
    0x0E: "SummaryOffset", 0x0F: "DataEnd",
}


def scan(stream: BinaryIO) -> tuple[Counter[int], bool]:
    """(opcode별 개수, 정상 종료 여부). 내용은 읽지 않고 건너뛴다."""
    size = stream.seek(0, io.SEEK_END)
    stream.seek(0)
    if stream.read(len(MAGIC)) != MAGIC:
        raise ValueError("not an MCAP file")
    counts: Counter[int] = Counter()
    while True:
        head = stream.read(9)
        if len(head) < 9:
            return counts, False
        opcode, length = struct.unpack("<BQ", head)
        if length > size - stream.tell():
            return counts, False  # 레코드가 중간에 끊겼다
        stream.seek(length, io.SEEK_CUR)
        counts[opcode] += 1
        if opcode == FOOTER:
            return counts, stream.read(len(MAGIC)) == MAGIC


def report(label: str, data: bytes) -> None:
    counts, closed = scan(io.BytesIO(data))
    print(label, "closed" if closed else "not closed")
    for opcode, count in sorted(counts.items()):
        print(f"  {NAMES.get(opcode, 'unknown')} {count}")


# 크기만 맞춘 레코드로 만든 최소 파일: Header, Chunk 두 개와 색인, DataEnd, ChunkIndex 두 개, Footer
LAYOUT = [(0x01, 8), (0x06, 64), (0x07, 22), (0x06, 64), (0x07, 22), (0x0F, 4), (0x08, 74), (0x08, 74), (0x02, 20)]
sample = MAGIC + b"".join(struct.pack("<BQ", op, n) + bytes(n) for op, n in LAYOUT) + MAGIC
report("complete:", sample)
report("cut:", sample[:150])
```

**C++17**

{% raw %}
```cpp
// MCAP 최상위 레코드를 세고 파일이 정상으로 닫혔는지 확인한다.
#include <array>
#include <cstddef>
#include <cstdint>
#include <exception>
#include <iostream>
#include <istream>
#include <sstream>
#include <stdexcept>
#include <string>
#include <string_view>

namespace {

constexpr std::string_view kMagic{"\x89" "MCAP0\r\n"};
constexpr std::uint32_t kFooter{2U};
constexpr std::array<std::string_view, 16U> kNames{
    "unknown",      "Header",     "Footer",          "Schema",     "Channel",  "Message",
    "Chunk",        "MessageIndex", "ChunkIndex",    "Attachment", "AttachmentIndex",
    "Statistics",   "Metadata",   "MetadataIndex",   "SummaryOffset", "DataEnd"};

struct ScanResult {
  std::array<std::uint32_t, kNames.size()> counts{};  // opcode로 찾는다. 0번은 모르는 opcode
  bool closed{false};
};

[[nodiscard]] bool read_magic(std::istream& stream) {
  std::array<char, 8U> bytes{};
  static_cast<void>(stream.read(bytes.data(), 8));
  return stream.good() && (std::string_view{bytes.data(), bytes.size()} == kMagic);
}

// opcode 1바이트와 리틀 엔디언 길이 8바이트. 다 읽지 못하면 false
[[nodiscard]] bool read_head(std::istream& stream, std::uint32_t& opcode, std::uint64_t& length) {
  std::array<char, 9U> head{};
  static_cast<void>(stream.read(head.data(), 9));
  opcode = static_cast<std::uint32_t>(static_cast<std::uint8_t>(head[0]));
  length = 0U;
  for (std::size_t i{8U}; i > 0U; --i) {
    length = (length * 256U) + static_cast<std::uint64_t>(static_cast<std::uint8_t>(head[i]));
  }
  return stream.good();
}

// 내용은 읽지 않고 건너뛴다
[[nodiscard]] ScanResult scan(std::istream& stream) {
  static_cast<void>(stream.seekg(0, std::ios::end));
  const std::int64_t size{static_cast<std::int64_t>(stream.tellg())};
  static_cast<void>(stream.seekg(0, std::ios::beg));
  if (!read_magic(stream)) {
    throw std::runtime_error{"not an MCAP file"};
  }
  ScanResult result{};
  std::uint32_t opcode{0U};
  std::uint64_t length{0U};
  bool more{read_head(stream, opcode, length)};
  while (more) {
    const std::int64_t rest{size - static_cast<std::int64_t>(stream.tellg())};
    if (length > static_cast<std::uint64_t>(rest)) {
      more = false;  // 레코드가 중간에 끊겼다
    } else {
      static_cast<void>(stream.seekg(static_cast<std::int64_t>(length), std::ios::cur));
      ++result.counts.at((opcode < kNames.size()) ? static_cast<std::size_t>(opcode) : 0U);
      if (opcode == kFooter) {
        result.closed = read_magic(stream);
        more = false;
      } else {
        more = read_head(stream, opcode, length);
      }
    }
  }
  return result;
}

void report(const std::string_view label, const std::string& data) {
  std::istringstream stream{data};
  const ScanResult result{scan(stream)};
  std::cout << label << (result.closed ? " closed\n" : " not closed\n");
  for (std::size_t i{0U}; i < kNames.size(); ++i) {
    if (result.counts.at(i) != 0U) {
      std::cout << "  " << kNames.at(i) << ' ' << result.counts.at(i) << '\n';
    }
  }
}

struct Record {
  std::uint8_t opcode{0U};
  std::uint8_t length{0U};
};

// 크기만 맞춘 레코드로 만든 최소 파일: Header, Chunk 두 개와 색인, DataEnd, ChunkIndex 두 개, Footer
constexpr std::array<Record, 9U> kLayout{{{1U, 8U}, {6U, 64U}, {7U, 22U}, {6U, 64U}, {7U, 22U},
                                          {15U, 4U}, {8U, 74U}, {8U, 74U}, {2U, 20U}}};

[[nodiscard]] std::string make_sample() {
  std::string data{kMagic};
  for (const Record& record : kLayout) {
    data.push_back(static_cast<char>(record.opcode));
    data.push_back(static_cast<char>(record.length));
    static_cast<void>(data.append(static_cast<std::size_t>(record.length) + 7U, '\0'));  // 길이의 나머지 7바이트와 내용
  }
  static_cast<void>(data.append(kMagic));
  return data;
}

std::int32_t run() {
  std::int32_t status{0};
  try {
    const std::string sample{make_sample()};
    report("complete:", sample);
    report("cut:", sample.substr(0U, 150U));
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
{% endraw %}

C++의 stream은 바이트를 `char`로 주기 때문에 숫자로 쓰기 전에 `std::uint8_t`로 바꾼다. Memory의 바이트열을 stream으로 읽으려고 `std::string`과 `std::istringstream`을 쓰므로 동적 메모리도 쓴다. 입력은 크기만 맞춘 작은 바이트열이다. 뒷부분을 자른 두 번째 입력은 완성된 chunk가 하나이고 정상으로 닫히지 않았다고 나온다.

```text
complete: closed
  Header 1
  Footer 1
  Chunk 2
  MessageIndex 2
  ChunkIndex 2
  DataEnd 1
cut: not closed
  Header 1
  Chunk 1
  MessageIndex 1
```

### 3.5 metadata.yaml

`metadata.yaml`에는 저장 형식, topic 목록과 QoS, topic별 메시지 수, 시작 시각과 길이, 파일 목록이 들어 있다. `ros2 bag info`와 `ros2 bag play`는 이 파일을 먼저 읽는다. 녹화가 정상으로 끝날 때 완성되므로 강제로 끝난 bag에는 없을 수 있다. 이때는 `ros2 bag reindex -s mcap <폴더>`로 데이터 파일에서 다시 만든다.

파일 이름도 여기에 적혀 있다. `.mcap`이나 `.db3`의 이름을 직접 바꾸면 bag을 열 수 없으므로 폴더 이름만 바꾼다. 이 파일의 형식 버전은 Humble이 5, Jazzy가 9다. 버전 9는 QoS를 적는 방식이 달라서, 새 배포판에서 녹화한 bag을 옛 배포판에서 열면 실패할 수 있다. 현재 Humble 소스에는 이 방식을 읽는 처리가 들어 있으므로 rosbag2를 최신 패키지로 올린 뒤 확인한다.

## 4. 쓰기 속도

MCAP을 만든 Foxglove가 2022년 11월에 두 플러그인의 쓰기 속도를 측정하고 원자료를 공개했다. MCAP을 만든 쪽의 시험이라는 점을 감안하고 본다. 아래 값은 공개된 CSV에서 Intel NUC(i5-7260U) 결과를 설정별로 평균한 것이다. 메시지 250 MiB를 RAM disk에 쓰는 시험을 5회 반복했고, cache는 10 MiB다. "혼합"은 용량 기준으로 1 MiB 메시지 70 %, 10 KiB 20 %, 100 B 10 %다.

| 설정 | 1 MiB | 10 KiB | 100 B | 혼합 |
| :---: | :---: | :---: | :---: | :---: |
| SQLite3 기본 | 1184.9 | 856.5 | 42.1 | 335.0 |
| SQLite3 `resilient` | 526.3 | 327.0 | 39.2 | 220.4 |
| MCAP 기본 | 2132.0 | 1598.3 | 37.5 | 332.8 |
| MCAP, chunk 없음 | 3146.6 | 1794.4 | 185.3 | 1185.8 |
| MCAP, CRC 켬 | 111.0 | 110.5 | 25.8 | 83.8 |
| MCAP, zstd 압축(CRC 끔) | 319.6 | 295.8 | 32.7 | 170.2 |

단위는 MiB/s다. 이 표에서 세 가지를 읽을 수 있다.

- 이미지나 point cloud처럼 큰 메시지는 MCAP이 1.8배 빠르다. 작은 메시지가 섞이면 기본 설정의 두 형식이 비슷하다.
- 100 B 메시지에서는 어느 형식이든 수십 MiB/s로 떨어진다. 메시지 수가 많아 하나마다 드는 처리 비용이 커지기 때문이다. MCAP은 chunk와 메시지 색인을 쓰지 않으면 크게 빨라진다. 대신 색인이 없어 구간을 읽을 때 파일 전체를 훑어야 한다.
- CRC와 압축은 CPU를 쓴다. 이 컴퓨터에서 CRC를 켠 설정은 큰 메시지에서도 111 MiB/s였다.

RAM disk에 쓴 결과이므로 실제 녹화 속도는 저장 장치의 연속 쓰기 속도를 넘지 못한다. 플러그인도 rosbag2 0.17.0과 MCAP 플러그인 0.5.0 시점의 것이다. 절대값보다 설정 사이의 차이를 참고하고, 쓰려는 컴퓨터에서 예상 data rate로 다시 확인한다.

## 5. Viewer 지원

### 5.1 도구별 지원 형식

녹화를 확인하는 도구는 bag 파일을 직접 여는 것과, `ros2 bag play`가 발행하는 topic을 구독하는 것으로 나뉜다. 직접 여는 도구만 저장 형식의 영향을 받는다.

| 도구 | SQLite3(`.db3`) | MCAP | ROS 2 설치 |
| :---: | :---: | :---: | :---: |
| Foxglove | 열 수 있음. 사용자 정의 메시지는 제한 | 열 수 있음 | 필요 없음 |
| Lichtblick | 열 수 있음 | 열 수 있음 | 필요 없음 |
| PlotJuggler 4 | 지원 파일 목록에 없음 | 열 수 있음 | 필요 없음 |
| Rerun | 지원하지 않음 | 열 수 있음 | 필요 없음 |
| rqt_bag(Humble) | 열 수 있음 | 읽지 못함 | 필요 |
| rqt_bag(Jazzy 이후) | 열 수 있음 | 열 수 있음 | 필요 |
| RViz2 | 재생으로 확인 | 재생으로 확인 | 필요 |

_표 2. 2026년 12월의 공식 문서와 소스 기준. Humble의 rqt_bag은 1.1.6으로 직접 확인했다._

### 5.2 용도별 도구

도구를 고를 때는 형식과 함께 무엇을 보려는지를 따진다. 메시지를 파일로 꺼내는 코드는 [MCAP 파일의 메시지 타입별 데이터 추출]({% post_url 2026-12-26-daq-13-mcap-extract-types %})에 있다.

| 보려는 것 | 맞는 도구 | 이유 |
| :---: | :---: | --- |
| 영상, point cloud, 지도, 그래프를 한 화면에서 | Foxglove, Lichtblick | 3D, Image, Map, Plot panel을 한 시간축에 배치 |
| 숫자 신호의 비교와 필터 | PlotJuggler | 끌어다 놓는 시계열 plot, 미분, 적분, FFT |
| 좌표계와 센서 정합 | RViz2 | TF tree를 기준으로 표시하며, 개발에 쓰던 설정을 그대로 사용 |
| Topic별로 메시지가 끊긴 구간 | rqt_bag | Topic마다 메시지 시각을 timeline에 표시 |
| Python이나 C++ 코드에서 본 처리 결과 | Rerun | SDK로 원본과 계산 결과를 함께 기록 |

### 5.3 도구별 주의점

#### Foxglove와 Lichtblick

Foxglove는 MCAP을 만든 회사의 viewer다. `.db3`도 열지만 Humble의 `.db3`에는 메시지 정의가 없어서 사용자 정의 메시지를 제대로 재생하기 어렵다. 공식 문서도 MCAP으로 먼저 변환하라고 권한다. 같은 형식의 파일 여러 개를 함께 열면 한 녹화처럼 합쳐서 보여 준다. 로컬 파일을 열려면 developer seat가 있는 계정이 필요하다.

3D panel은 `PointCloud2`, `LaserScan`, `MarkerArray`, `OccupancyGrid`, `TFMessage` 등 정해진 타입을 그리고, Map panel은 `NavSatFix`를 그린다. 목록에 없는 사용자 정의 메시지는 Raw Messages와 Plot으로 본다.

Lichtblick은 MPL-2.0으로 공개된 viewer로, 브라우저와 데스크톱에서 쓴다. `.db3`, `.mcap`, ROS 1의 `.bag`을 연다.

#### RViz2

RViz2에는 bag 파일을 여는 기능이 없다. 재생해서 topic으로 받아야 하므로 저장 형식은 `ros2 bag play`가 처리한다.

```bash
ros2 bag play drive_01 --clock 100
rviz2 --ros-args -p use_sim_time:=true
```

`--clock`과 `use_sim_time`을 함께 쓰지 않으면 RViz2는 현재 시각으로 TF를 찾는다. 녹화된 시각의 TF와 맞지 않아 아무것도 표시되지 않을 수 있다. `/tf_static`과 센서 topic의 QoS가 맞지 않을 때도 화면이 비어 있다 ([ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})).

#### rqt_bag

Humble의 rqt_bag은 `metadata.yaml`에서 파일 이름을 얻은 뒤 `sqlite3` 모듈로 그 파일을 직접 연다. MCAP bag을 주면 topic 목록까지는 나오지만 메시지를 읽을 때 `file is not a database` 오류가 난다. Jazzy의 rqt_bag은 rosbag2의 reader를 거치므로 두 형식을 모두 읽는다. Humble에서 MCAP으로 녹화한다면 다른 viewer를 쓰거나 SQLite3로 변환해서 연다.

#### PlotJuggler와 Rerun

PlotJuggler 4는 MCAP 안의 ROS 2 메시지를 ROS 없이 해석한다. `.db3`는 지원 파일 목록에 없다. ROS용으로 배포되는 `plotjuggler-ros` 패키지에는 rosbag을 여는 plugin이 따로 있다.

Rerun은 MCAP bag만 읽는다. `Image`, `PointCloud2`, `Imu`, `NavSatFix` 같은 타입은 자동으로 그리고, 나머지 ROS 2 메시지는 필드 값으로 풀어서 보여 준다. `.db3`는 `ros2 bag convert`로 변환한 뒤 연다.

## 6. 녹화 설정

| 설정 | 옵션 | 정하는 기준 |
| :---: | :---: | :---: |
| 저장 형식 | `-s mcap` | 1장의 권장 |
| 압축 | `--storage-preset-profile` | CPU 여유와 저장 용량 |
| 분할 | `-d`(초), `-b`(바이트) | 잃어도 되는 시간 |
| Cache | `--max-cache-size` | 저장 장치가 멈출 수 있는 시간 |
| QoS | `--qos-profile-overrides-path` | 자동으로 정해진 QoS로 받지 못하는 topic |

_표 3. 녹화 전에 정할 설정._

### 6.1 압축

압축 방법은 두 가지이고 읽을 때의 차이가 크다.

| 방법 | 설정 | 특징 |
| :---: | --- | --- |
| MCAP chunk 압축 | `--storage-preset-profile zstd_fast` 또는 `zstd_small` | 필요한 chunk만 풀어 읽는다 |
| rosbag2 파일 압축 | `--compression-mode file --compression-format zstd` | 분할된 파일 하나를 다 쓴 뒤 압축하고, 읽을 때 파일 전체를 푼다 |

MCAP에서는 chunk 압축을 쓴다. `--compression-mode message`는 SQLite3용이며 MCAP 플러그인은 지원하지 않는다. JPEG이나 H.264처럼 이미 압축된 topic은 다시 압축해도 거의 줄지 않는다.

Chunk 설정을 직접 정하려면 YAML 파일을 `--storage-config-file`로 전달한다.

```yaml
# mcap_writer.yaml
compression: "Zstd"
compressionLevel: "Fast"
chunkSize: 4194304      # 4 MiB
noChunkCRC: false       # chunk마다 CRC를 남긴다. 쓰기 속도를 확인하고 켠다
```

### 6.2 분할

긴 녹화는 파일을 나눈다. `-d`는 초, `-b`는 바이트 기준이고 둘 다 주면 먼저 도달한 쪽에서 나뉜다. 마지막 파일이 깨져도 앞의 파일은 정상으로 닫혀 있다는 것이 분할의 가장 큰 이점이다. 분할 간격은 잃어도 되는 시간으로 정한다.

```bash
ros2 bag record -s mcap -o run_001 -d 60 \
    --storage-preset-profile zstd_fast \
    --max-cache-size 536870912 \
    /imu /lidar/points /camera/image_raw
```

### 6.3 Cache

Cache는 저장 장치가 잠시 느려질 때를 버티는 memory다. `--max-cache-size`의 기본값은 100 MiB이고, 버퍼 두 개를 번갈아 쓰므로 memory는 최대 두 배까지 든다. 버퍼가 차면 그 뒤에 온 메시지를 버리고 `Cache buffers lost messages per topic` 경고에 topic별 개수를 남긴다. Data rate가 $$R$$이고 저장 장치가 $$t$$ 동안 멈출 수 있다면 cache는 $$Rt$$보다 커야 한다. 예를 들어 200 MB/s로 녹화하면서 1 s의 멈춤을 버티려면 200 MB 이상이 필요하다. 평균 쓰기 속도가 data rate보다 낮으면 cache를 키워도 버리는 시점만 늦춰진다.

### 6.4 QoS

QoS는 publisher에 맞춰 자동으로 정해진다. 한 topic의 모든 publisher가 `RELIABLE`이면 `RELIABLE`로 구독하고, 하나라도 `BEST_EFFORT`이면 `BEST_EFFORT`로 구독한다. 두 종류가 섞여 있으면 경고를 남긴다. `TRANSIENT_LOCAL`도 모든 publisher가 제공할 때만 요청한다. 뒤에 시작한 publisher가 다른 QoS를 쓰면 연결되지 않을 수 있으므로, 중요한 topic은 파일로 고정한다 ([ROS 2 QoS와 DDS 대용량 메시지 전송]({% post_url 2026-12-26-comm-08-ros2-dds %})).

```yaml
# qos.yaml, ros2 bag record --qos-profile-overrides-path qos.yaml ...
/tf_static:
  history: keep_all
  reliability: reliable
  durability: transient_local
```

네트워크에서 잃은 메시지와 cache에서 버린 메시지는 원인이 다르다. 녹화 노드의 경고에 없는데 메시지가 부족하다면 녹화 노드에 도착하기 전에 사라진 것이다. 녹화한 뒤의 개수 확인은 따로 한다.

## 정리

- 두 형식 모두 CDR 바이트를 그대로 저장한다. 차이는 색인, 메시지 정의, 끊겼을 때 남는 데이터에 있다.
- 기본 형식은 Humble이 SQLite3, Iron부터 MCAP이다.
- Foxglove, Lichtblick, PlotJuggler, Rerun은 MCAP을 ROS 2 없이 연다. RViz2는 재생이 필요하고, Humble의 rqt_bag은 MCAP을 읽지 못한다.
- 압축은 MCAP의 chunk 압축을 쓰고, 파일 분할은 잃어도 되는 시간에 맞춘다.
- Cache는 저장 장치가 멈추는 시간을 버티는 용도다. 평균 쓰기 속도의 부족은 해결하지 못한다.

## 참고 자료

- rosbag2 README(Humble): <https://github.com/ros2/rosbag2/tree/humble>
- ROS 2 Iron 릴리스 노트, 기본 bag 형식의 변경: <https://docs.ros.org/en/rolling/Releases/Release-Iron-Irwini.html>
- rosbag2_storage_mcap README, 저장 설정과 preset: <https://github.com/ros2/rosbag2/tree/jazzy/rosbag2_storage_mcap>
- MCAP Format Specification: <https://mcap.dev/spec>
- MCAP, rosbag2 storage plugin benchmark(2022): <https://mcap.dev/guides/benchmarks/rosbag2-storage-plugins>, 원자료 <https://mcap.dev/files/nuc_throughput_results.csv>
- Foxglove, Local data: <https://docs.foxglove.dev/docs/visualization/connecting/local-data>, 3D panel: <https://docs.foxglove.dev/docs/visualization/panels/3d>, Map panel: <https://docs.foxglove.dev/docs/visualization/panels/map>, ROS 2: <https://docs.foxglove.dev/docs/getting-started/frameworks/ros2>
- Lichtblick, Local data: <https://lichtblick-suite.github.io/docs/docs/connecting-to-data/local-data>
- PlotJuggler README: <https://github.com/PlotJuggler/PlotJuggler>, ROS plugins: <https://github.com/PlotJuggler/plotjuggler-ros-plugins>
- Rerun, Working with MCAP: <https://rerun.com/docs/convert/working-with-mcap>, 지원 메시지: <https://rerun.com/docs/convert/message-formats>
- rqt_bag 소스(Humble, Jazzy): <https://github.com/ros-visualization/rqt_bag>

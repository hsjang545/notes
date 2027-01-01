---
title: "ROS 2에서 Fast DDS와 Cyclone DDS 혼용"
description: "Fast DDS 노드와 Cyclone DDS 노드를 함께 실행했을 때 토픽, 서비스, action, 파라미터의 동작 시험 결과와 노드별 구현 지정, 혼용 확인 방법."
date: 2026-12-26 17:00:00 +0900
categories: [ROS 2, DDS와 시간]
tags: [ros2, dds, fastdds, cyclonedds, rmw, interoperability, launch]
series: comm
series_order: 14
---

> **이 글의 내용**
>
> - **목적**: Fast DDS 노드와 Cyclone DDS 노드를 함께 실행할 때 되는 기능과 안 되는 기능, 구성 방법을 설명한다.
> - **대상**: 구현이 다른 노드를 연결해야 하거나, 서비스 응답이 오지 않는 원인을 찾는 사람
> - **다루는 내용**
>   1. **혼용 여부 확인**: GID로 구현 구분
>   2. **시험 결과**: 기능별 동작, 실패 원인, 토픽 크기별 유실
>   3. **구성 방법**: 상황별 구성과 launch 파일
> - **기준 환경**: Core Ultra 5 125H, Ubuntu 22.04.5(WSL2), ROS 2 Humble, Fast DDS 2.6.11, Cyclone DDS 0.10.5. 모두 한 컴퓨터 안에서 시험함
{: .prompt-summary }

두 구현을 함께 실행하면 **100 KB 이하의 토픽은 정상으로 전달되지만 서비스, action, 파라미터는 동작하지 않고 1 MB 이상의 토픽은 늦어지거나 빠진다.** ROS 2 문서는 시스템 전체에 같은 ROS 배포판과 같은 RMW 구현을 쓰라고 안내한다. 하나로 통일할 때의 선택 기준은 [ROS 2의 Fast DDS와 Cyclone DDS 선택 기준]({% post_url 2026-12-26-comm-11-fastdds-cyclonedds %})에서 설명한다.

## 1. 혼용 여부 확인

토픽의 endpoint 정보에 나오는 GID의 앞 두 바이트가 구현을 나타낸다. `01.0f`는 Fast DDS, `01.10`은 Cyclone DDS다. GID의 바탕인 GUID의 구조는 [DDS와 RTPS의 구조]({% post_url 2026-12-26-comm-18-dds-rtps %})에 있다.

```bash
ros2 topic info -v /chatter | grep -E 'Node name|GID'
```

```text
Node name: talker
GID: 01.0f.ec.c6.79.09.cd.23.00.00.00.00.00.00.12.03.00.00.00.00.00.00.00.00
Node name: listener
GID: 01.10.dd.11.97.ab.05.19.8d.e6.ae.be.00.00.15.04.00.00.00.00.00.00.00.00
```

서비스 호출이 응답 없이 멈추거나 특정 노드만 영상을 자주 놓치면 이 방법으로 구현이 같은지 본다.

혼용은 의도하지 않아도 생긴다. `RMW_IMPLEMENTATION`은 설정한 shell에서 실행한 프로세스에만 적용되므로, 한 터미널이나 systemd 서비스에서 빠지면 그 노드만 기본 구현으로 실행된다. `ros2 bag record`, RViz, `ros2 param` 같은 도구도 마찬가지다.

## 2. 시험 결과

### 2.1 시험 환경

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

_표 1. 시험 환경._

### 2.2 기능별 결과

Fast DDS와 Cyclone DDS의 역할을 서로 바꿔 두 번 시험했다. 같은 구현끼리는 서비스, action, 파라미터 조회가 모두 성공했다.

| 기능 | 결과 | 확인한 내용 |
| :---: | :---: | --- |
| 노드와 토픽 목록 | 정상 | 상대 구현의 노드가 `ros2 node list`에 나온다 |
| 작은 토픽 | 정상 | `std_msgs/String` 수신 |
| Transient local 토픽 | 정상 | 먼저 발행된 메시지를 나중에 켠 구독자가 받음 |
| 1 MB 이상의 토픽 | 지연, 유실 | 2.3절의 측정 결과 |
| 서비스 | 실패 | 서버는 찾지만 응답을 받지 못함 |
| Action | 실패 | 목표를 보낸 뒤 8초 안에 결과가 오지 않음 |
| 파라미터 조회 | 실패 | `ros2 param get`이 12초 안에 끝나지 않음 |

_표 2. 두 구현을 섞었을 때의 동작._

Fast DDS로 실행한 서비스를 Cyclone DDS에서 호출하는 시험은 다음 명령으로 재현할 수 있다. Client는 응답을 기다리며 끝나지 않는다.

```bash
# 터미널 1
RMW_IMPLEMENTATION=rmw_fastrtps_cpp ros2 run demo_nodes_cpp add_two_ints_server
# 터미널 2
RMW_IMPLEMENTATION=rmw_cyclonedds_cpp ros2 run demo_nodes_cpp add_two_ints_client
```

서비스가 실패하는 것은 요청과 응답을 짝짓는 식별 번호의 위치가 달라서다. Cyclone DDS의 RMW는 번호를 메시지 본문 앞에 붙이고, Fast DDS의 RMW는 본문 밖의 RTPS 정보로 보낸다. 받는 쪽은 본문을 잘못 해석하거나 버린다. Action과 파라미터도 내부에서 서비스를 쓰므로 함께 실패한다. 이 문제는 2020년에 보고됐고 2026년 12월 현재 해결되지 않았다(rmw_cyclonedds 이슈 184번).

그림 1은 위의 시험에서 호출한 `add_two_ints`의 요청이다. Fast DDS의 RMW가 `a`와 `b`를 읽는 위치에 Cyclone DDS의 RMW는 식별 번호를 넣는다.

![두 RMW가 서비스 요청의 식별 번호를 넣는 위치](/assets/img/comm-14-mixed-rmw/request-layout.svg){: width="720" }
_그림 1. RMW별 서비스 요청의 구성. 숫자는 바이트 수다. `a`와 `b`는 더할 두 정수다._

Cyclone DDS로 만든 action 서버를 Fast DDS 쪽에서 호출하면 다음 오류가 나온다.

```text
[RTPS_READER_HISTORY Error] Change payload size of '32' bytes is larger than
the history payload size of '19' bytes and cannot be resized.
```

### 2.3 토픽 크기별 결과

`UInt8MultiArray`를 RELIABLE, KEEP_LAST 10으로 보내고 상대가 그대로 돌려보내게 했다. 측정 프로그램은 [ROS 2의 Fast DDS와 Cyclone DDS 선택 기준]({% post_url 2026-12-26-comm-11-fastdds-cyclonedds %})의 3.4절에 있는 것을 쓰고, 두 프로세스의 `RMW_IMPLEMENTATION`을 다르게 지정했다.

| 크기 | 주기 | 중앙값 [ms] | p99 [ms] | 돌아온 메시지 |
| :---: | :---: | :---: | :---: | :---: |
| 1 KB | 100 Hz | 0.37~0.41 | 0.68~0.78 | 300 / 300 |
| 100 KB | 30 Hz | 0.71~0.80 | 1.2~1.5 | 90 / 90 |
| 1 MB | 30 Hz | 7.7~19.0 | 128~431 | 85~89 / 90 |
| 6.2 MB | 10 Hz | 290~880 | 941~1,314 | 16~29 / 30 |

_표 3. 두 구현 사이의 왕복 시간. 역할을 바꿔 3회씩, 모두 6회의 범위._

서로 다른 구현은 shared memory를 함께 쓰지 못해 같은 컴퓨터에서도 UDP로 통신한다. 6.2 MB 영상은 한쪽 구현만 쓸 때보다 유실이 많았다. Fast DDS의 shared memory를 늘려도 Cyclone DDS와의 통신에는 쓰이지 않는다.

## 3. 구성 방법

특정 장비의 드라이버나 이미 배포된 프로그램 때문에 구현을 통일할 수 없으면 두 구현 사이로 보내는 데이터를 제한한다.

| 상황 | 구성 |
| :---: | --- |
| 작은 토픽만 주고받음 | 같은 domain에서 함께 실행. 서로 호출하는 서비스, action, 파라미터가 없는지 확인 |
| 영상이나 point cloud를 주고받음 | 해당 토픽을 쓰는 노드는 모두 같은 구현으로 통일 |
| 서비스나 action을 호출함 | 서버와 client를 같은 구현으로 통일. 어려우면 요청과 결과를 토픽 두 개로 바꿈 |
| 주고받을 데이터가 없음 | `ROS_DOMAIN_ID`를 나눠 서로 찾지 않게 함 |

_표 4. 혼용 구성._

예를 들어 카메라와 LiDAR의 드라이버, 인지, 기록 노드는 Fast DDS로 묶고, 차량 상태를 발행하는 노드만 Cyclone DDS로 실행할 수 있다. 다음 launch 파일은 노드마다 구현을 지정한다.

```python
from launch import LaunchDescription
from launch_ros.actions import Node

FAST = {"RMW_IMPLEMENTATION": "rmw_fastrtps_cpp"}
CYCLONE = {"RMW_IMPLEMENTATION": "rmw_cyclonedds_cpp"}


def generate_launch_description():
    return LaunchDescription([
        Node(package="demo_nodes_cpp", executable="talker", additional_env=FAST),
        Node(package="demo_nodes_cpp", executable="listener", additional_env=CYCLONE),
    ])
```

`ros2 param`, RViz처럼 따로 실행하는 도구는 터미널의 `RMW_IMPLEMENTATION`을 대상 노드와 맞춘 뒤 실행한다.

## 정리

- 토픽의 GID가 `01.0f`로 시작하면 Fast DDS, `01.10`으로 시작하면 Cyclone DDS다.
- 두 구현 사이에서는 서비스, action, 파라미터를 쓸 수 없다.
- 1 MB 이상의 토픽은 구현이 같은 노드끼리만 주고받는다.
- 통일할 수 없으면 작은 토픽만 두 구현 사이로 보낸다.

## 참고 자료

- ROS 2 Documentation, Different ROS 2 middleware vendors: <https://docs.ros.org/en/humble/Concepts/Intermediate/About-Different-Middleware-Vendors.html>
- rmw_cyclonedds 이슈 184, Service interoperability with FastRTPS: <https://github.com/ros2/rmw_cyclonedds/issues/184>
- ROS 2 Documentation, Working with multiple RMW implementations: <https://docs.ros.org/en/humble/How-To-Guides/Working-with-multiple-RMW-implementations.html>

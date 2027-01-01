---
title: "SDV와 AIDV의 정의와 E/E 구조"
description: "SDV와 AIDV라는 용어의 정의와 차이, SDV 단계 구분, domain 구조와 zonal 구조의 차이, zone 제어기와 중앙 컴퓨터의 역할, 공개된 배선·제어기 감소 수치, 현대차그룹과 현대모비스의 발표 내용."
date: 2026-12-26 17:50:00 +0900
categories: [SDV·AIDV, 개념과 E/E 구조]
tags: [sdv, aidv, ee-architecture, zonal, zone-controller, hpc, ota, hyundai, hyundai-mobis]
series: sdv
series_order: 1
math: false
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: SDV와 AIDV의 뜻과, 이를 위한 차량 전기·전자(E/E) 구조를 설명한다.
> - **대상**: SDV 관련 개발이나 연구를 시작하는 사람
> - **다루는 내용**
>   1. **용어**: SDV와 AIDV의 정의, 차이, SDV의 단계
>   2. **E/E 구조**: Domain 구조와 zonal 구조
>   3. **구성 요소**: Zone 제어기, 중앙 컴퓨터, 통신, 소프트웨어 플랫폼
>   4. **공개된 수치**: 제어기와 배선의 감소량
>   5. **현대차그룹과 현대모비스**: E/E 구조, 일정, 제어기와 소프트웨어
>   6. **규정과 표준**: 사이버보안과 소프트웨어 업데이트
> - **기준 자료**: 완성차·부품사 발표, AUTOSAR 문서, 논문. 2026년 12월에 확인
{: .prompt-summary }

## 1. 용어

### 1.1 SDV와 AIDV

**SDV(software-defined vehicle)는 하드웨어와 소프트웨어를 분리해, 판매한 뒤에도 소프트웨어로 기능을 더하거나 바꿀 수 있게 만든 차량이다. AIDV(AI-defined vehicle)는 그 기능의 동작을 학습한 모델이 정하는 비중이 커진 차량을 가리킨다.** AIDV는 SDV의 업데이트와 중앙 컴퓨터를 바탕으로 하므로 둘은 이어지는 개념이다.

| 항목 | SDV | AIDV |
| :---: | :---: | :---: |
| 기능을 정하는 것 | 소프트웨어 | 학습한 모델과 소프트웨어 |
| 기능을 바꾸는 방법 | 코드 수정과 배포 | 데이터 수집, 재학습, 모델 배포 |
| 필요한 기반 | OTA, 중앙 컴퓨터, 표준 API | SDV의 기반, AI 가속기, 데이터 수집 체계 |
| 검증 대상 | 요구사항에 대한 동작 | 동작과 학습 데이터, 모델의 성능 범위 |

_표 1. SDV와 AIDV의 차이._

같은 용어라도 회사마다 강조하는 점이 다르다.

| 용어 | 출처 | 설명 |
| :---: | :---: | --- |
| SDV | Renault Group, 2023 | 중앙 집중형 구조를 통해 차량을 수명 동안 업그레이드할 수 있는 것 |
| | Bosch | 소프트웨어와 하드웨어의 분리에 중점을 두며, 차량의 동작과 기능을 상당 부분 소프트웨어가 정함 |
| AIDV | Arm, 2025 | AI가 차량의 기능, 지능, 사용자 상호작용 전반에 들어간 차량. SDV가 발전한 형태 |
| | TomTom, 2026 | 사람이 작성한 규칙 대신 계속 개선되는 학습 모델이 성능과 동작을 정하는 차량. SDV의 연장 |

_표 2. 기업이 설명한 SDV와 AIDV._

### 1.2 SDV의 단계

Elektrobit의 Moritz Neukirchner는 2024년에 SDV를 0~5단계로 나눈 표를 공개했다. 이후 Eclipse SDV의 공개 프로젝트(SDV-LVL)가 되었다. SAE의 자율주행 단계처럼 0~5를 쓰지만 표준은 아니다.

| 단계 | 이름 | 할 수 있는 것 |
| :---: | :---: | --- |
| 0 | Software enabled | 소프트웨어로 기능을 구현(주차 보조, ACC 등) |
| 1 | Connected | 휴대전화 앱 등과 연결 |
| 2 | Updateable | OTA로 오류를 수정 |
| 3 | Upgradeable | OTA로 이미 판매한 차량에 새 기능을 추가 |
| 4 | Software platform | 제조사가 정한 기능을 전 차종에 함께 배포 |
| 5 | Innovation platform | 외부 개발자가 기능을 제공하고 운전자가 골라 설치 |

_표 3. SDV의 단계. 출처: Automotive World, 2024._

제안자는 3단계부터를 SDV로 본다. OTA가 되더라도 오류 수정만 가능하면 2단계다.

## 2. E/E 구조

### 2.1 Domain 구조와 zonal 구조

Domain 구조는 기능으로, zonal 구조는 차량 안의 위치로 제어기를 묶는다.

```mermaid
flowchart TB
  subgraph D["Domain 구조: 기능별"]
    G1["Central gateway"] --- P["Powertrain<br/>domain 제어기"] & A["ADAS<br/>domain 제어기"] & B["Body<br/>domain 제어기"]
    P --- P1["앞, 뒤의<br/>구동 ECU"]
    A --- A1["앞, 옆, 뒤의<br/>센서"]
    B --- B1["앞, 옆, 뒤의<br/>차체 ECU"]
  end
```
_그림 1. Domain 구조. 같은 기능의 장치가 차량 곳곳에 있어 배선이 길어진다._

```mermaid
flowchart TB
  subgraph Z["Zonal 구조: 위치별"]
    H["중앙 컴퓨터"] --- Z1["앞 zone 제어기"] & Z2["실내 zone 제어기"] & Z3["뒤 zone 제어기"]
    Z1 --- S1["앞쪽의 센서,<br/>조명, 액추에이터"]
    Z2 --- S2["실내의 스위치,<br/>시트, 도어"]
    Z3 --- S3["뒤쪽의 센서,<br/>조명, 액추에이터"]
  end
```
_그림 2. Zonal 구조. 장치는 가까운 zone 제어기에 연결하고, zone 제어기와 중앙 컴퓨터는 빠른 네트워크로 연결한다._

| 항목 | Domain 구조 | Zonal 구조 |
| :---: | :---: | --- |
| 묶는 기준 | 구동, ADAS, 차체 같은 기능 | 앞, 뒤, 실내 같은 위치 |
| 배선 | 장치에서 해당 domain 제어기까지 | 장치에서 가까운 zone 제어기까지 |
| 기능을 추가할 때 | 해당 domain의 제어기를 수정 | 주로 중앙 컴퓨터의 소프트웨어를 수정 |
| 네트워크 부하 | Domain 안에서 대부분 처리 | 여러 기능의 데이터가 한 이더넷 구간에 모임 |
| 전원 분배 | 퓨즈 박스 중심 | Zone 제어기에서 분배, 전자식 퓨즈 사용 |

_표 4. 두 구조의 차이._

### 2.2 Zonal 구조에서 새로 확인할 것

배선이 줄어드는 대신 서로 다른 기능이 같은 제어기와 네트워크를 쓴다.

- **영향 범위**: Zone 제어기 하나가 멈추면 그 구역의 여러 기능이 함께 멈춘다. 제동처럼 안전과 관련된 기능은 이중화나 별도 경로가 필요한지 확인한다.
- **지연**: 센서에서 중앙 컴퓨터를 거쳐 액추에이터까지 가는 경로가 길어진다. 빠른 제어 루프는 zone 제어기나 장치에 둘 수 있다.
- **우선순위**: 제어 신호와 카메라 데이터가 같은 이더넷을 쓰면 VLAN과 TSN 등으로 나눈다.
- **시각**: 여러 zone의 데이터를 합치려면 같은 시각 기준이 필요하다.

## 3. 구성 요소

| 구성 요소 | 역할 | 통신 |
| :---: | --- | :---: |
| 중앙 컴퓨터(HPC, HPVC) | 자율주행, 인포테인먼트, 주행 제어 등 주요 기능의 연산을 모아 처리 | 1 Gbit/s 이상의 이더넷 |
| Zone 제어기 | 구역 안 장치의 데이터와 전원을 모아 연결 | 위로는 이더넷, 아래로는 CAN, LIN, 10BASE-T1S |
| 센서, 액추에이터 | 측정과 구동. 일부는 자체 MCU로 제어 | CAN, LIN, 10BASE-T1S |
| 클라우드 | OTA 배포, 차량 데이터 수집, 모델 학습 | 이동통신 |

_표 5. Zonal 차량의 구성 요소._

10BASE-T1S는 10 Mbit/s의 이더넷으로, 한 선에 여러 장치를 연결하는 버스 방식을 지원한다. TI는 10BASE-T1S가 쓰이더라도 CAN과 LIN을 계속 사용할 것으로 설명한다.

AUTOSAR는 용도에 따라 두 플랫폼을 둔다. Classic Platform은 센서와 액추에이터를 직접 제어하는 ECU를, Adaptive Platform은 연산량이 많고 소프트웨어를 자주 바꾸는 컴퓨터를 대상으로 한다. 통신에는 두 플랫폼 모두 SOME/IP를 지원하고, Adaptive는 DDS도 지원한다. 두 규격은 [SOME/IP의 메시지와 서비스 탐색]({% post_url 2026-12-26-comm-17-someip %})과 [DDS와 RTPS의 구조]({% post_url 2026-12-26-comm-18-dds-rtps %})에서 다룬다. 통신 방식의 차이는 [차량 내부 통신 CAN, CAN FD, SOME/IP, DDS, Zenoh의 비교]({% post_url 2026-12-26-comm-13-in-vehicle-protocols %})에서 비교한다.

## 4. 공개된 수치

Zonal 구조를 적용해 줄인 제어기와 배선의 양이다. 비교 기준이 회사마다 다르다.

| 출처 | 비교 기준 | 배선 | 무게와 제어기 |
| :---: | :---: | :---: | :---: |
| Rivian R1 2세대 | R1 1세대 | 1.6마일(약 2.6 km) 감소 | 차량 한 대에 44 lb(약 20 kg) 감소 |
| BMW Neue Klasse | 이전 세대 | 600 m 감소 | Wiring harness 30 % 감소 |
| 현대차그룹 CODA | 밝히지 않음 | Wiring harness 28 % 감소 | 제어기 수 약 66 % 감소 |
| Aptiv | OEM 한 곳을 대상으로 한 검토 | 전선 수백 가닥 제거 | 8.5 kg 감소, ECU 9개 통합 |

_표 6. 배선과 무게의 감소. Rivian과 BMW는 회사가 밝힌 양산 차량의 값, 현대차그룹은 양산 전 구조에 대해 밝힌 값, Aptiv는 부품사의 검토 결과다._

BMW의 30 %는 차량 전체가 아니라 wiring harness의 무게다. 전기차에서는 줄어든 무게가 주행거리에도 영향을 준다.

## 5. 현대차그룹과 현대모비스

### 5.1 현대차그룹의 E/E 구조

현대차그룹은 2025년 3월 Pleos 25에서 SDV용 E/E 구조를 CODA(Computing & I/O Domain-based Architecture)라는 이름으로 공개했다. 이름에 domain이 들어가지만 제어기는 zone별로 통합한다. 고성능 컴퓨터(HPVC) 한 개와 zone 제어기로 구성하고, 차량 내부 통신에 이더넷을 사용한다.

| 구분 | 이름 | 내용 |
| :---: | :---: | --- |
| 구조 | CODA | 하드웨어와 소프트웨어를 분리하고 HPVC와 zone 제어기로 구성 |
| 소프트웨어 | Pleos Vehicle OS | 차량 제어용 운영체제. 표준화한 모듈 구조로 업데이트와 기능 확장을 지원 |
| | Pleos Connect | Android Automotive OS 기반 인포테인먼트. 2026년 5월 더 뉴 그랜저에 처음 적용, 2030년까지 약 2천만 대 적용 계획 |
| AI | Gleo AI | Pleos Connect의 음성 어시스턴트 |
| | Atria AI | 포티투닷이 개발하는 자율주행 AI |

_표 7. 현대차그룹이 발표한 SDV와 AI 구성._

그룹은 Pleos Connect를 공개하면서 AI 음성 어시스턴트로 차량과 사용자의 상호작용을 높여 SDV에서 AIDV로 확장할 기반을 마련했다고 설명했다. 자율주행에서는 차량 데이터를 수집해 학습하고 검증한 모델을 다시 배포하는 순환 구조(data flywheel)를 제시했다.

### 5.2 발표한 일정

| 발표 | 내용 |
| :---: | --- |
| 2022년 10월 | 2025년까지 모든 차종에 OTA 적용. 제어기를 편의, 주행, 인포테인먼트, ADAS의 네 domain으로 통합 |
| 2024년 1월 | CES에서 HPVC와 zone 제어기로 구성한 구조를 공개 |
| 2025년 3월 | Pleos 공개, 2028년 SDV 양산 계획 발표 |
| 2026년 8월 | 2027년 말까지 양산 준비, 2028년 초부터 SDV 출시. 첫 양산 SDV에 NVIDIA와 협력한 레벨 2+ 적용 |
| 2026년 9월 | NVIDIA 기반 레벨 2+는 2028년 상반기, Atria AI 기반 레벨 2++는 2029년 하반기 양산 계획 |

_표 8. 현대차그룹의 SDV와 자율주행 발표. 계획은 발표 시점의 내용이다._

2022년에는 기능별 domain 구조, 2024년부터는 zonal 구조를 발표했다.

### 5.3 현대모비스

현대모비스는 SDV에 들어가는 제어기와 소프트웨어 플랫폼, 개발·검증 환경을 맡는다.

| 분야 | 내용 | 시기 |
| :---: | --- | :---: |
| 통합제어기 | 주행 제어기와 주차 제어기를 하나로 합친 ADAS 통합제어기 공개 | 2026년 9월 |
| SoC 협력 | Qualcomm과 SDV·ADAS 공동 개발 MOU. Snapdragon Ride Flex 기반의 주행·주차 솔루션부터 개발 | 2026년 1월 |
| 소프트웨어 플랫폼 | Eclipse SDV의 S-Core 참여. 한 제어기에서 여러 소프트웨어를 분리해 실행하는 Linux 컨테이너 기술 공개 | 2026년 5월 |
| 개발 환경 | Wind River와 Mobis Development Studio 구축. 가상 환경의 시뮬레이션과 시험 자동화에 사용 | 2025년 9월 |
| 검증 | dSPACE SYNECT를 중심으로 HIL 장비, CI/CD, 시험 도구를 연결한 자동 시험 체계 운영 | dSPACE 사례 |

_표 9. 현대모비스의 SDV 관련 공개 내용._

통합제어기와 컨테이너는 제어기 수를 줄이면서 여러 기능을 한 하드웨어에서 분리해 실행하기 위한 기술이고, 자동 시험 체계는 소프트웨어를 자주 바꿀 때 회귀 시험을 반복하기 위한 것이다.

## 6. 규정과 표준

판매한 뒤 소프트웨어를 바꾸면 보안과 업데이트 절차가 형식 승인의 대상이 된다.

| 구분 | 문서 | 내용 |
| :---: | :---: | --- |
| 규정 | UN R155 | 사이버보안과 관리 체계(CSMS) |
| | UN R156 | 소프트웨어 업데이트와 관리 체계(SUMS) |
| 표준 | ISO/SAE 21434 | 도로 차량의 사이버보안 엔지니어링 |
| | ISO 24089 | 도로 차량의 소프트웨어 업데이트 엔지니어링 |

_표 10. SDV와 관련된 규정과 표준._

규정은 형식 승인에 적용되고, 표준은 개발 과정에서 요구사항을 만족하는 방법으로 쓰인다.

용어와 API의 표준화도 진행 중이다. 2026년 8월 과학기술정보통신부와 ETRI는 SDV 관련 권고안이 ITU-T에서 제정됐다고 발표했다.

## 정리

- SDV는 소프트웨어로 기능을 더하고 바꾸는 차량, AIDV는 그 동작을 학습 모델이 정하는 비중이 커진 차량이다.
- Neukirchner의 단계에서는 OTA로 새 기능을 추가할 수 있는 3단계부터 SDV다.
- Domain 구조는 기능으로, zonal 구조는 위치로 제어기를 묶는다. Zonal 구조는 배선이 짧아지지만 zone 제어기 하나의 고장이 여러 기능에 영향을 준다.
- 현대차그룹은 HPVC와 zone 제어기로 구성한 CODA를 공개했고, 2028년 초부터 SDV를 출시할 계획이다.
- 현대모비스는 ADAS 통합제어기, 차량용 소프트웨어 플랫폼, 자동 시험 체계를 개발한다.

## 참고 자료

- Renault Group, All about Software Defined Vehicle, 2023: <https://www.renaultgroup.com/en/news-on-air/news/all-about-software-defined-vehicle/>
- Bosch Mobility, Software-defined mobility: <https://www.bosch-mobility.com/en/mobility-topics/software-defined-mobility/>
- Arm, What are AI-Defined Vehicles, 2025: <https://newsroom.arm.com/blog/what-are-ai-defined-vehicles>
- TomTom, Defining the AI-defined car, 2026: <https://www.tomtom.com/newsroom/explainers-and-insights/defining-the-ai-defined-car>
- Automotive World, Software-defined vehicles need a common terminology, 2024: <https://www.automotiveworld.com/articles/software-defined-vehicles-need-a-common-terminology/>
- Eclipse SDV-LVL: <https://projects.eclipse.org/projects/automotive.sdv-lvl>
- Texas Instruments, Zone architecture 백서(SPRY345), 2024: <https://ti.com/lit/spry345>
- Texas Instruments, 10BASE-T1S 자료(SSZTD02): <https://ti.com/lit/pdf/ssztd02>
- Aptiv, Zone controller 백서, 2021: <https://www.aptiv.com/docs/default-source/white-papers/2021_aptiv_whitepaper_zonecontroller.pdf>
- BMW Group, Four Superbrains for the Neue Klasse, 2025: <https://newsroom.bmwgroup.com/global/four-superbrains-for-the-neue-klasse-more-intelligent-more-efficient-more-powerful>
- Popular Science, How Rivian reduced electrical wiring by 1.6 miles and 44 pounds, 2024: <https://www.popsci.com/technology/rivian-zonal-electrical-architecture>
- AUTOSAR R24-11, Explanation of Adaptive Platform Design: <https://www.autosar.org/fileadmin/standards/R24-11/AP/AUTOSAR_AP_EXP_PlatformDesign.pdf>
- 현대자동차그룹, Pleos 25 현장, 2025-04-09: <https://www.hyundaimotorgroup.com/ko/story/CONT0000000000173173>
- Hyundai Motor Group, Pleos 공개, 2025-03-28: <https://www.hyundaimotorgroup.com/en/news/hyundai-motor-group-launches-pleos-software-brand-unveiling-new-sdv-technologies-and-collaborations>
- 현대자동차그룹, Pleos Connect 공개, 2026-04-30: <https://www.hyundaimotorgroup.com/ko/news/hyundai-motor-group-redefines-in-vehicle-experience-with-pleos-connect-next-generation-infotainment-system>
- Hyundai Motor Group, SDV 로드맵, 2022-10-12: <https://www.hyundai.com/worldwide/en/newsroom/detail/0000000125>
- 현대자동차, CES 2024 SDV: <https://www.hyundai.com/kr/ko/brand/brandstory/campaigns/ces-2024-sdv>
- 서울경제, 2028년 SDV 양산 계획, 2025-03-30: <https://www.sedaily.com/article/14046438>
- 뉴스핌, SDV 양산 일정, 2026-08-26: <https://www.newspim.com/news/view/20260826001023>
- Hyundai Motor Company, 2026 CEO Investor Day, 2026-08-26: <https://www.hyundaimotorgroup.com/en/news/hyundai-motor-company-charts-profit-driven-growth-roadmap-at-2026-ceo-investor-day>
- 현대자동차그룹, Atria AI와 data flywheel, 2026-09-13: <https://www.hyundaimotorgroup.com/ko/news/hyundai-motor-group-atria-ai-data-flywheel-seoul>
- 쿠키뉴스, 현대모비스 2026 R&D 테크데이, 2026-09-10: <https://www.kukinews.com/article/view/kuk202609100185>
- 로봇신문, 현대모비스와 Qualcomm의 MOU, 2026-01-09: <https://www.irobotnews.com/news/articleView.html?idxno=44288>
- 스마트비즈, 현대모비스의 S-Core 참여, 2026-05-28: <https://www.smartbizn.com/news/articleView.html?idxno=144947>
- 전자신문, 현대모비스와 Wind River의 개발 플랫폼, 2025-09-17: <https://www.etnews.com/20250917000378>
- dSPACE, Hyundai Mobis의 continuous testing: <https://www.dspace.com/en/inc/home/applicationfields/stories/hyundai-rethinkingverification.cfm>
- 전자신문, SDV 국제표준 제정, 2026-08-06: <https://m.etnews.com/20260806000053>

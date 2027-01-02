---
title: "성능 측정 방법과 benchmark 작성"
description: "실행 시간이 달라지는 원인, 중앙값과 p99, 신뢰구간, 측정이 틀리는 원인을 실측으로 확인하고, Google Benchmark, nanobench, pyperf, hyperfine 등 대표적인 오픈소스 도구를 비교한다."
date: 2027-01-02 09:00:00 +0900
categories: [SW 최적화, 성능 측정과 이론]
tags: [benchmark, google-benchmark, nanobench, pyperf, hyperfine, latency, p99]
math: true
mermaid: true
---

> **이 글의 내용**
>
> - **목적**: 함수의 실행 시간을 측정하고, 수정한 코드가 실제로 빨라졌는지 판단하는 방법을 설명한다.
> - **대상**: C++이나 Python 프로그램의 처리 시간을 비교해야 하는 ADAS, 로봇 소프트웨어 엔지니어
> - **다루는 내용**
>   1. **성능 측정의 필요성과 도구 선택**: 한 번의 측정이 틀리는 이유, 구하는 값, 도구의 비교
>   2. **실행 시간이 달라지는 원인**: 실행 시간의 분포, process마다 다른 결과
>   3. **대표값과 반복 횟수**: 중앙값, 최솟값, p99의 선택과 신뢰구간
>   4. **측정이 틀리는 원인**: 생략된 계산, 실제와 다른 입력, 빠진 대기 시간
>   5. **측정 절차와 조건 기록**: 단계별 작업, 기록할 항목
>   6. **측정 코드**: C++과 Python 코드, Google Benchmark 코드
>   7. **대표적인 오픈소스 도구**: 함수, 실제 프로그램, 하드웨어의 측정 도구와 자동 비교
> - **기준 환경**: Core Ultra 5 125H, Ubuntu 22.04(WSL2, 메모리 16 GB 할당), GCC 11.4.0 `-O2`, Python 3.10, NumPy 1.21, Google Benchmark 1.9.4, nanobench 4.7.0, pyperf 2.10.0, hyperfine 2.0.0
{: .prompt-summary }

## 1. 성능 측정의 필요성과 도구 선택

### 1.1 한 번의 측정으로 비교할 수 없는 이유

코드를 고쳐 빨라졌는지 확인하려면 고치기 전과 후의 실행 시간을 비교해야 한다. 그러나 같은 프로그램도 실행할 때마다 시간이 다르다. CPU는 온도와 부하에 따라 속도를 바꾸고, 운영체제는 다른 프로그램에도 CPU를 나누어 주기 때문이다.

이 변동은 고친 효과보다 클 수 있다. 이 글에서는 점 100,000개를 처리하는 같은 함수를 1001번씩 측정하는 프로그램을 30번 실행했다. 프로그램마다 구한 중앙값은 가장 작을 때 144 µs, 가장 클 때 435 µs였다(2.2절). 고치기 전과 후를 한 번씩만 측정하면 느려진 코드를 빨라졌다고 판단할 수 있다.

측정 코드가 틀리는 경우도 있다. 컴파일러가 측정할 계산을 없애거나, 시험 입력이 실제 입력보다 처리하기 쉬우면 실제보다 짧은 시간이 나온다. 이런 오류는 반복 횟수를 늘려도 없어지지 않는다.

### 1.2 측정으로 구하는 값

측정의 목적에 따라 구하는 값이 다르다.

- **두 구현의 속도 비교**: 같은 입력을 처리한 두 실행 시간의 비율을 구한다. 이 글에서는 기존 구현의 시간을 새 구현의 시간으로 나누며, 1보다 크면 새 구현이 빠르다. 이처럼 정해진 입력과 조건에서 성능을 비교하는 시험을 benchmark라고 한다.
- **처리 주기의 확인**: 센서의 입력은 일정한 주기로 도착하므로, 처리가 주기보다 늦어지지 않는지 확인한다. 이를 위해 입력이 도착한 때부터 결과가 나올 때까지의 시간인 latency를 구한다. 늦은 경우가 문제이므로 p99를 함께 확인한다. p99는 전체의 99%가 그 안에 끝나는 시간이다.

### 1.3 측정 도구의 비교

측정할 범위에 따라 도구를 선택한다. Google Benchmark는 C++ 함수의 실행 시간을 측정하는 library이고, hyperfine은 명령줄에서 실행하는 프로그램의 전체 시간을 측정하고 비교하는 도구다. pyperf는 Python 함수의 실행 시간을 측정하는 library다.

| 도구 | 측정 범위 | 장점 | 단점 | 적합한 경우 |
| :---: | :---: | --- | --- | :---: |
| Google Benchmark | 함수 | 반복 횟수의 자동 결정, 통계 출력 | Library 설치 필요 | C++ 함수의 비교 |
| pyperf | 함수 | 프로그램을 새로 시작하며 자동 반복, 통계 출력 | Library 설치 필요 | Python 함수의 비교 |
| 직접 작성한 코드 | 함수 | 설치 불필요, 측정값을 모두 저장 가능 | 반복과 통계의 직접 구현 | 분포 확인, Python 함수의 작은 차이 비교 |
| hyperfine | 프로그램 전체 | 코드 수정 불필요 | 시작과 종료 시간 포함 | 명령줄 도구의 비교 |
| 프로그램 안의 시각 기록 | 처리 단계 | 실제 입력과 부하 반영 | 조건을 같게 유지하기 어려움 | 처리 주기의 확인 |

_표 1. 실행 시간을 측정하는 도구의 비교. 다른 오픈소스 도구는 7장에서 비교한다._

### 1.4 권장하는 도구

**두 구현을 비교할 때는 함수만 측정하고, 처리 주기를 확인할 때는 실제 프로그램에서 입력마다 도착한 시각과 결과가 나온 시각을 기록할 것을 권장한다.** C++ 함수는 Google Benchmark로, Python 함수는 pyperf로 측정한다(7.1절). 측정값을 모두 저장하여 분포를 확인하거나 두 Python 함수의 작은 차이를 비교하려면 코드를 직접 작성한다(6.1절).

함수만 측정하면 프로그램의 다른 처리에 걸린 시간이 섞이지 않아 두 구현의 차이가 더 분명하게 나타난다. 그러나 컴퓨터의 상태에 따른 변동은 남으므로, 두 구현을 번갈아 측정하고 프로그램을 여러 번 새로 시작한다(3.3절). 실제 프로그램에서는 함수가 다른 thread(한 프로그램 안에서 동시에 실행되는 작업)와 메모리를 나누어 쓰고 입력을 기다린다. 따라서 함수만 측정한 시간으로는 latency를 알 수 없다.

## 2. 실행 시간이 달라지는 원인

### 2.1 한 process 안의 변동

이 글에서는 라이다 점 100,000개 가운데 원점에서 50 m 안에 있는 점을 세는 함수를 측정한다. 점의 좌표는 계산식으로 만들었다. 비교할 구현은 두 가지다.

- **제곱근으로 비교**: $$\sqrt{x^2+y^2+z^2} < r$$인지 확인한다.
- **제곱한 값으로 비교**: $$x^2+y^2+z^2 < r^2$$인지 확인한다. 결과는 같고 제곱근을 계산하지 않는다.

다음 그림은 제곱근으로 비교하는 함수를 한 process에서 10,000번 이어서 실행한 시간이다. Process는 실행 중인 프로그램 하나를 뜻한다.

![같은 함수를 이어서 실행한 시간의 분포](/assets/img/opt-01-benchmark/distribution.svg){: width="860" }
_그림 1. 같은 함수를 10,000번 이어서 실행한 시간의 실측값. 왼쪽은 실행 순서, 오른쪽은 분포다. 700 µs를 넘은 9회는 그림에 나타내지 않았다._

시간은 중앙값 근처에 모이고, 일부만 오른쪽으로 길게 늘어진다. 중앙값은 143 µs, p99는 430 µs, 최댓값은 4632 µs다. 계산량은 매번 같으므로 늘어난 시간은 함수 밖의 원인에서 생긴다. 평균은 느린 실행의 영향을 받아 중앙값보다 큰 154 µs다.

실행 시간이 달라지는 주요 원인은 다음과 같다.

- **CPU의 동작 속도**: 부하와 온도에 따라 clock이 바뀐다.
- **코어의 종류**: 성능이 다른 코어를 함께 쓰는 CPU에서는 어느 코어에서 실행했는지에 따라 시간이 다르다.
- **다른 프로그램**: 운영체제가 측정 중인 프로그램을 멈추고 다른 프로그램을 실행한다. 같은 cache와 메모리를 쓰는 프로그램도 영향을 준다.
- **첫 실행**: Cache가 비어 있고, 운영체제가 처음 접근하는 메모리를 그때 할당하므로 느릴 수 있다.

직접 관리하는 Linux 컴퓨터에서는 변동을 줄일 수 있다. Google Benchmark의 문서는 CPU의 속도를 고정하고 `taskset`으로 실행할 코어를 지정하도록 안내한다. 속도를 고정하려면 속도 조절 정책인 governor를 `performance`로 설정하고, 순간적으로 속도를 높이는 boost 기능을 끈다. 이 글의 기준 환경은 가상 머신이어서 CPU의 속도를 고정할 수 없었다. `taskset`도 가상 CPU만 지정하므로 실제 코어는 고정되지 않는다.

### 2.2 Process마다 다른 결과

한 process 안에서 많이 반복해도 충분하지 않다. 다음 그림은 두 구현을 1001번씩 번갈아 실행하는 프로그램을 30번 새로 시작하고, 이 측정을 세 번 되풀이한 결과다. 점 하나는 process 하나에서 구한 중앙값이다. 비율은 제곱근으로 비교한 중앙값을 제곱한 값으로 비교한 중앙값으로 나눈 값이며, 1보다 크면 제곱한 값으로 비교하는 구현이 빠르다.

![Process마다 다른 중앙값과 두 중앙값의 비율](/assets/img/opt-01-benchmark/process-variation.svg){: width="800" }
_그림 2. Process마다 구한 중앙값(위)과 두 중앙값의 비율(아래)의 실측값. 점선은 30개씩 나눈 측정의 경계다._

| 측정 | 제곱근의 중앙값 | 제곱한 값의 중앙값 | 비율의 범위 | 비율의 중앙값 |
| :---: | :---: | :---: | :---: | :---: |
| 1 | 144~435 µs | 65~204 µs | 1.67~2.23 | 2.17 |
| 2 | 145~200 µs | 66~92 µs | 1.85~2.24 | 2.20 |
| 3 | 145~197 µs | 65~88 µs | 1.96~2.24 | 2.17 |

_표 2. 30개의 process에서 구한 중앙값과 비율의 범위. 실측값이다._

이 결과에서 두 가지를 알 수 있다.

- **중앙값은 process마다 크게 다르다.** 첫 번째 측정에서는 가장 느린 process가 가장 빠른 process의 3.0배다. 느린 process가 이어서 나타나므로, 그동안 컴퓨터의 상태가 달랐던 것으로 볼 수 있다. 정확한 원인은 확인하지 않았다.
- **번갈아 측정한 비율은 중앙값보다 변동이 작다.** 컴퓨터가 느려지면 두 구현이 함께 느려지기 때문이다. 첫 번째 측정에서 제곱근의 중앙값은 3.0배까지 차이가 났지만, 비율은 1.3배까지 차이가 났다. 그러나 두 구현이 같은 정도로 느려지지는 않아 일부 process에서는 비율이 1.67까지 낮아졌다. 따라서 비율도 process 하나의 값으로 판단하지 않는다.

두 구현을 서로 다른 때에 측정하면 이 장점이 없어진다. 첫 번째 측정의 중앙값을 process와 관계없이 짝지으면 900개 조합의 비율은 0.71배에서 6.72배까지다. 이 가운데 51개는 1보다 작아, 빠른 구현이 더 느리다는 반대 결과가 된다. 컴퓨터의 상태가 더 안정적이었던 두 번째와 세 번째 측정에는 1보다 작은 조합이 없었다.

실행 파일의 구성도 결과를 바꾼다. Object 파일은 소스 파일 하나를 컴파일한 결과이며, 이를 연결하여 실행 파일을 만든다. Mytkowicz 등은 연결하는 순서만 바꾸면서 컴파일러의 최적화 단계인 `-O2`와 `-O3`의 속도를 비교했다. Core 2 CPU에서 perlbench라는 프로그램을 시험하자, `-O3`의 속도는 연결 순서에 따라 `-O2`의 0.92배에서 1.10배까지 달라졌다. 연결 순서가 바뀌면 명령이 메모리에 놓이는 위치도 바뀌며, 저자들은 이를 원인의 하나로 추정했다. 따라서 몇 % 정도의 차이는 한 실행 파일의 결과만으로 판단하지 않는다.

## 3. 대표값과 반복 횟수

### 3.1 중앙값, 최솟값, p99의 선택

여러 번 측정한 시간은 목적에 맞는 값 하나로 나타낸다.

| 대표값 | 나타내는 것 | 주의할 점 | 적합한 경우 |
| :---: | :---: | --- | :---: |
| 중앙값 | 일반적인 실행 시간 | 가끔 생기는 지연을 나타내지 못함 | 두 구현의 비교 |
| 최솟값 | 방해를 가장 적게 받은 시간 | 입력에 따라 달라지는 시간을 나타내지 못함 | 짧은 계산의 성능 저하 확인 |
| p99 | 느린 1%가 시작되는 시간 | 많은 측정값 필요 | 처리 주기의 확인 |
| 평균 | 전체 시간을 횟수로 나눈 값 | 드문 지연의 영향이 큼 | 전체 처리량의 계산 |

_표 3. 실행 시간의 대표값._

최솟값을 권장하는 문헌도 있다. Python에 포함된 측정 module인 `timeit`의 문서는 느린 측정값이 보통 다른 process의 방해로 생긴다는 이유로 최솟값을 보도록 안내한다. Chen과 Revels도 짧은 함수의 성능 저하를 자동으로 검사할 때 최솟값을 사용했다. 입력이 고정된 짧은 계산에서는 최솟값도 적합하다. 이 글에서는 실제 운용에서 보통 걸리는 시간을 비교하려고 중앙값을 사용한다. 여러 프레임을 입력으로 쓸 때도 최솟값은 가장 쉬운 프레임의 시간만 나타내므로 중앙값이 적합하다.

느린 측정값은 이상해 보여도 지우지 않는다. 실제 운용에서도 생기는 지연일 수 있다. 중앙값은 느린 값 몇 개에 거의 영향을 받지 않으므로 지울 필요도 없다.

### 3.2 신뢰구간과 반복 횟수

중앙값도 측정할 때마다 조금씩 달라진다. 이 불확실성은 95% 신뢰구간으로 나타낸다. 같은 방법으로 측정과 계산을 되풀이하면, 구한 구간의 약 95%가 실제 값을 포함한다는 뜻이다.

신뢰구간은 측정값을 크기 순서로 놓고 두 순위를 선택하여 구한다. 측정값이 $$n$$개이고 전체의 비율 $$q$$가 그 안에 끝나는 시간을 구할 때, 두 순위 $$j$$와 $$k$$는 다음과 같다. 중앙값은 $$q=0.5$$, p99는 $$q=0.99$$다.

$$
\begin{aligned}
j &= \left\lfloor nq - 1.96\sqrt{nq(1-q)} \right\rfloor \\
k &= \left\lceil nq + 1.96\sqrt{nq(1-q)} + 1 \right\rceil
\end{aligned}
$$

$$\lfloor\ \rfloor$$는 내림, $$\lceil\ \rceil$$는 올림이다. $$j$$번째로 작은 값과 $$k$$번째로 작은 값이 구간의 양 끝이다. 이 식은 실행 시간이 정규분포를 따르지 않아도 쓸 수 있다. 시간의 크기가 아니라, 구하려는 시간보다 빠른 측정값의 개수만 사용하기 때문이다. 이 개수의 분포는 $$n$$이 크면 정규분포에 가까워지며, 1.96은 정규분포의 가운데 95%를 정하는 값이다.

다음 표는 그림 1의 측정값을 앞에서부터 $$n$$개만 사용하여 계산한 결과다. 중앙값과 p99는 $$nq$$를 올림한 순위의 값이다.

| 측정 횟수 | 중앙값 | 중앙값의 신뢰구간 | p99 | p99의 신뢰구간 |
| :---: | :---: | :---: | :---: | :---: |
| 100 | 135 µs | 134~136 µs | 418 µs | – |
| 1,000 | 142 µs | 142~143 µs | 331 µs | 301~418 µs |
| 10,000 | 143 µs | 143~144 µs | 430 µs | 396~434 µs |

_표 4. 측정 횟수에 따른 중앙값과 p99의 95% 신뢰구간. 그림 1의 실측값으로 계산했다._

- **p99에는 많은 측정이 필요하다.** 측정값이 100개이면 p99보다 느린 값은 평균 1개뿐이다. 이때 식의 $$k$$는 측정 횟수보다 큰 102가 되어 구간을 구할 수 없다. 이 식으로 p99의 95% 신뢰구간을 구하려면 측정값이 563개 이상 필요하다.
- **신뢰구간은 실제 변동보다 좁을 수 있다.** 100개로 구한 중앙값의 구간은 134~136 µs이지만, 10,000개의 중앙값은 143 µs다. 위의 식은 측정값이 서로 영향을 주지 않는다고 가정한다. 실제로는 컴퓨터가 느려지면 이어진 측정값이 함께 느려진다. 그림 1을 1,000개씩 나누어 구한 p99도 241~554 µs로 달랐다.

### 3.3 Process의 반복

한 process 안에서 횟수를 늘리면 구간은 좁아지지만, 2.2절의 process마다 다른 변동은 줄지 않는다. 그림 2의 첫 번째 측정에서 process 하나로 구한 신뢰구간의 폭은 30개 process의 중앙값으로 제곱근이 0.9%, 제곱한 값이 1.6%였다. 그러나 process 사이의 중앙값은 3.0배까지 차이가 났다.

**측정은 process를 새로 시작하여 반복하고, process마다 구한 비율을 측정값 하나로 사용한다.** Kalibera와 Jones는 실험을 빌드, 프로그램의 실행, 실행 안의 반복으로 나누고, 무작위 변동이 있는 가장 앞 단계에서 반드시 반복해야 한다고 설명한다. 그림 2의 첫 번째 측정에서 비율 30개로 구한 95% 신뢰구간은 2.13~2.20이다. 구간 전체가 1보다 크므로 제곱한 값으로 비교하는 구현이 빠르다고 판단한다.

이 구간도 process 사이의 결과가 서로 영향을 주지 않는다고 가정한다. 느린 process가 이어서 나타나면 실제 불확실성은 이보다 크므로, 시간을 두고 측정을 되풀이하여 확인한다.

## 4. 측정이 틀리는 원인

### 4.1 컴파일러가 생략한 계산

컴파일러는 결과를 사용하지 않는 계산을 없앤다. 측정 코드는 결과를 버리는 경우가 많으므로 이 최적화의 대상이 되기 쉽다. 다음 표는 제곱한 값으로 비교하는 함수의 결과를 버린 경우와 저장한 경우다.

| 점의 수 | 결과를 버림 | 결과를 저장 |
| :---: | :---: | :---: |
| 100,000 | 0.016 µs | 66.4 µs |
| 1,000,000 | 0.016 µs | 1848.4 µs |

_표 5. 계산 결과의 사용 여부에 따른 측정 시간. 101회 실측의 중앙값이다._

결과를 버리면 점이 10배로 늘어도 시간이 같다. 계산이 없어지고 시각을 두 번 읽는 시간만 남았기 때문이다. 이처럼 **입력을 늘려도 시간이 늘지 않으면 계산이 생략된 것으로 의심한다.** 결과를 저장한 경우에는 시간이 약 28배로 늘었다. 점 1,000,000개는 24 MB로 L3 cache(18 MB)보다 커서 메모리를 기다리는 시간이 더해지기 때문으로 볼 수 있다.

계산을 남기는 방법은 두 가지다.

- **직접 작성한 코드**: 모든 결과를 더하여 마지막에 출력한다.
- **Google Benchmark**: 결과를 변수에 저장하고 `benchmark::DoNotOptimize`에 전달한다. 이 함수는 결과를 메모리나 register에 남기게 한다. 그러나 입력이 상수이면 컴파일러가 답을 미리 계산할 수 있으므로, 입력은 실행 중에 만든다.

짧은 함수는 시각을 읽는 시간도 확인한다. 기준 환경에서 `steady_clock`을 두 번 이어서 읽은 간격은 중앙값 16 ns였다. 이 시간이 측정값의 1%를 넘지 않으려면 측정 구간이 1.6 µs 이상이어야 한다. 더 짧은 함수는 여러 번 실행한 시간을 횟수로 나눈다.

### 4.2 실제와 다른 입력

작은 입력을 반복하여 사용하면 실제보다 빠르게 측정될 수 있다. CPU는 조건문의 결과를 미리 예측하여 다음 명령을 실행한다. 이 기능을 branch prediction(분기 예측)이라고 한다. 예측이 틀리면 실행한 명령을 버리고 다시 시작하므로 느려진다.

다음 그림은 조건을 만족하는 점만 복사하는 함수의 시간이다. 입력은 2.1절과 다르며, 절반이 조건을 만족하도록 난수로 만든 점이다. 같은 입력을 반복하여 처리했다.

![입력의 크기와 순서에 따른 점 하나의 처리 시간](/assets/img/opt-01-benchmark/input-pattern.svg){: width="700" }
_그림 3. 반복하여 사용한 입력의 크기와 순서에 따른 점 하나의 시간. 31회 실측의 중앙값이다._

- **무작위 순서**: 점 1,000개를 반복하면 점 하나에 1.1 ns가 걸리지만, 100,000개에서는 5.3 ns가 걸린다.
- **정렬된 순서**: 조건의 결과가 한 번만 바뀌므로 예측하기 쉽다. 크기와 관계없이 0.7~1.1 ns다.

점의 수가 같으면 무작위 순서와 정렬된 순서는 읽는 메모리의 크기와 복사하는 점의 수가 같다. 따라서 두 선의 차이는 cache가 아니라 예측에서 생긴다. 작은 무작위 입력이 빠른 것은 CPU가 반복되는 순서를 학습했기 때문으로 볼 수 있다. 이 시험에서는 점 1,000개를 반복한 결과로 100,000개의 시간을 예상하면 4.6배 짧게 나온다. 실제 센서 데이터의 차이는 점의 순서에 따라 다르다.

**시험 입력은 크기, 값의 분포, 순서를 실제 데이터와 같게 만든다.** 녹화한 데이터를 여러 프레임 사용하는 것이 좋다. 난수로 만들 때는 시작값을 고정하여 다시 측정할 때도 같은 입력을 사용한다.

### 4.3 측정에서 빠진 대기 시간

센서처럼 일정한 주기로 도착하는 입력은 처리 시간만 측정하면 latency가 실제보다 작게 나온다. 한 입력의 처리가 늦어지면 다음 입력들은 기다려야 하는데, 처리를 시작한 시각부터 측정하면 이 대기 시간이 빠진다. 이 문제를 coordinated omission이라고 한다.

다음은 10 ms 주기의 입력을 모의한 프로그램을 30초 동안 실행한 결과다. 처리는 4 ms 동안 반복문을 실행하는 것으로 대신했고, 500개마다 한 번은 200 ms로 늘렸다. 밀린 입력은 버리지 않고 순서대로 처리한다.

![긴 지연 뒤에 기다린 입력의 시간](/assets/img/opt-01-benchmark/periodic-latency.svg){: width="740" }
_그림 4. 200 ms의 지연이 생긴 뒤의 입력별 시간. 입력과 처리를 모의한 프로그램의 실측값이다._

| 측정의 시작 시각 | 중앙값 | p99 | 최댓값 | 10 ms를 넘은 입력 |
| :---: | :---: | :---: | :---: | :---: |
| 처리를 시작한 시각 | 4.0 ms | 4.0 ms | 200.0 ms | 6개 |
| 입력이 도착할 시각 | 4.1 ms | 170.2 ms | 200.2 ms | 192개 |

_표 6. 측정의 시작 시각에 따른 결과. 입력과 처리를 모의한 프로그램에서 입력 3,000개를 실측한 값이다._

지연이 한 번 생기면 밀린 입력을 모두 처리할 때까지 32개의 입력이 10 ms를 넘었다. 지연은 모두 6번 생겼으므로 10 ms를 넘은 입력은 192개, 전체의 6.4%다. 처리를 시작한 시각부터 측정하면 6개, 0.2%만 나타난다. 1%보다 적으므로 p99는 4.0 ms로 나와 문제가 드러나지 않는다.

**주기적인 입력의 latency는 입력이 도착할 시각부터 측정한다.** 실제 센서에서는 데이터를 받은 시각을 처리 대기열에 넣기 전에 기록하여 시작 시각으로 사용한다. 데이터에 기록된 취득 timestamp부터 측정하면 센서 내부의 처리와 전송 시간까지 포함한 값이 된다. 이때는 센서와 컴퓨터의 시계가 맞아야 한다.

## 5. 측정 절차와 조건 기록

### 5.1 측정 절차

두 구현을 비교하는 순서는 다음과 같다. Process를 반복하고 두 구현의 비율을 신뢰구간으로 나타내는 것은 Kalibera와 Jones의 권장을 따랐다. 다만 이 글은 평균의 비율 대신 process마다 구한 비율의 중앙값을 사용하고, 구간은 3.2절의 식으로 구한다.

```mermaid
flowchart TD
    A["1. 필요한 비율과 최대 process 수 결정"] --> B["2~3. 입력 준비, 빌드"]
    B --> D{"4. 두 구현의 계산 결과가 같은가?"}
    D -->|아니요| E["구현 수정"]
    E --> B
    D -->|예| F{"5. 입력을 늘리면 시간도 늘어나는가?"}
    F -->|아니요| G["측정 코드 수정"]
    G --> B
    F -->|예| H{"6. 같은 구현끼리 비교한 오차가 충분히 작은가?"}
    H -->|아니요| J["실행 환경 정리 또는 필요한 비율 변경"]
    J --> A
    H -->|예| K["7. 두 구현을 번갈아 측정"]
    K --> L{"8. 비율의 신뢰구간과 필요한 비율의 비교"}
    L -->|"필요한 비율이 구간 안에 있음"| M{"최대 process 수에 도달했는가?"}
    M -->|아니요| K
    M -->|예| O["기존 구현 유지"]
    L -->|"구간 전체가 작음"| O
    L -->|"구간 전체가 큼"| P{"9. 실제 프로그램의 p99가 목표를 만족하는가?"}
    P -->|아니요| Q["구현 수정 또는 다른 처리 단계 확인"]
    Q --> A
    P -->|예| N["10. 결과와 측정 조건 기록"]
    O --> N
```

_그림 5. 두 구현의 실행 시간을 비교하는 순서. 번호는 표 7의 단계다._

| 단계 | 작업 | 확인 사항 |
| :---: | :---: | --- |
| 1 | 필요한 비율 결정 | 코드를 바꿀 가치가 있는 최소 비율, 최대 process 수 |
| 2 | 입력 준비 | 실제와 같은 크기, 분포, 순서(4.2절) |
| 3 | 빌드 | 배포와 같은 최적화 옵션 |
| 4 | 계산 결과 비교 | 두 구현의 결과 일치 또는 허용 오차 |
| 5 | 측정 코드 확인 | 입력을 늘릴 때 시간의 증가(4.1절) |
| 6 | 같은 구현끼리 비교 | 비율의 신뢰구간과 1의 차이 |
| 7 | 두 구현을 번갈아 측정 | Process 30개 정도에서 시작, process마다 비율 계산 |
| 8 | 신뢰구간으로 판단 | 구간 전체가 필요한 비율보다 큰지 여부 |
| 9 | 실제 프로그램에서 확인 | 입력이 도착한 시각부터 측정한 p99(4.3절) |
| 10 | 결과와 조건 기록 | 5.2절의 항목 |

_표 7. 두 구현을 비교하는 절차._

- **1단계**: 10% 이상 빨라져야 코드를 바꿀 가치가 있다면 필요한 비율은 1.10이다. 이 값을 측정하기 전에 정해야 결과에 맞추어 기준을 바꾸지 않는다.
- **6단계**: 측정 방법 자체의 오차를 확인한다. 6.1절의 코드에서 두 함수를 같은 함수로 바꾸어 실행하면 비율은 1이어야 한다. 기준 환경에서 process 30개로 두 번 측정한 비율은 0.995~1.004였고, 95% 신뢰구간은 0.999~1.001이었다. 컴퓨터가 느려진 때에는 오차가 커질 수 있으므로 비교할 때마다 다시 확인한다.
- **8단계**: 신뢰구간 전체가 1.10보다 크면 새 구현을 선택한다. 전체가 1.10보다 작으면 기존 구현을 유지한다. 1.10이 구간 안에 있으면 process를 추가하고, 최대 수까지 늘려도 같으면 기존 구현을 유지한다. 구간의 폭은 process 수의 제곱근에 대략 반비례하므로, 폭을 절반으로 줄이려면 process가 약 4배 필요하다.

차이가 10% 안팎이거나 그보다 작으면 실행 파일의 영향도 확인한다(2.2절). Object 파일의 연결 순서를 바꾼 실행 파일을 몇 개 더 만들고, 7단계를 되풀이하여 같은 판단이 나오는지 확인한다.

### 5.2 측정 조건의 기록

실행 시간은 조건이 달라지면 비교할 수 없다. 결과와 함께 다음 항목을 기록한다.

- **하드웨어**: CPU 이름, 메모리 크기, 전원과 CPU 속도의 설정
- **소프트웨어**: 운영체제와 kernel, 가상 머신 사용 여부, 컴파일러와 library의 버전, 빌드 옵션
- **입력**: 크기, 만든 방법 또는 파일 이름, 난수의 시작값
- **측정 방법**: Process의 수, process 안의 반복 횟수, 번갈아 측정했는지 여부
- **결과**: 중앙값, 신뢰구간, p99, 코드의 commit 번호

Linux에서는 다음 명령으로 조건을 확인한다.

```bash
lscpu | grep "Model name"
free -h
uname -r
g++ --version | head -1
git rev-parse HEAD
```

## 6. 측정 코드

### 6.1 C++과 Python으로 작성한 코드

다음 코드는 2장의 두 구현을 번갈아 1001번씩 측정하고, 중앙값과 95% 신뢰구간, p99, 비율을 출력한다.

- 두 구현이 센 점의 수를 먼저 출력하여 결과가 같은지 확인한다. 이 실행은 측정에 넣지 않으므로 첫 실행의 영향도 줄어든다.
- 모든 결과의 합(`total`)을 출력하여 컴파일러가 계산을 없애지 못하게 한다.
- 시각은 `steady_clock`과 `perf_counter`로 읽는다. 시스템 시각을 바꾸어도 뒤로 가지 않는 시계다.
- C++ 코드는 점의 수가 많아 `std::vector`를 쓰며, MISRA C++:2023의 동적 메모리 권고(21.6.1)는 지키지 않는다.

```python
from __future__ import annotations

from collections.abc import Callable
from math import ceil, floor, sqrt
from time import perf_counter

import numpy as np

POINTS = 100_000
REPEAT = 1001
RADIUS = 50.0
Work = Callable[[np.ndarray, float], int]


def make_points(count: int) -> np.ndarray:
    """실행할 때마다 같은 x, y, z 좌표(m)를 만든다."""
    i = np.arange(count, dtype=np.int64)
    x = ((i * 7919) % 20001 - 10000) * 0.01
    y = ((i * 6101) % 20011 - 10005) * 0.01
    z = ((i * 4099) % 503 - 200) * 0.01
    return np.stack((x, y, z))


def count_sqrt(p: np.ndarray, radius: float) -> int:
    return int(np.count_nonzero(np.sqrt(p[0] * p[0] + p[1] * p[1] + p[2] * p[2]) < radius))


def count_squared(p: np.ndarray, radius: float) -> int:
    return int(np.count_nonzero(p[0] * p[0] + p[1] * p[1] + p[2] * p[2] < radius * radius))


def interval_ranks(n: int, q: float) -> tuple[int, int]:
    """분위수 q의 95% 신뢰구간이 되는 두 순위(1부터 시작). p99는 n이 563 이상일 때만 쓴다."""
    half = 1.96 * sqrt(n * q * (1.0 - q))
    return max(1, floor(n * q - half)), min(n, ceil(n * q + half + 1.0))


def time_us(work: Work, points: np.ndarray) -> tuple[float, int]:
    start = perf_counter()
    result = work(points, RADIUS)
    return (perf_counter() - start) * 1e6, result


def report(name: str, times: list[float]) -> float:
    ordered = sorted(times)
    low, high = interval_ranks(len(ordered), 0.5)
    median = ordered[ceil(len(ordered) * 0.5) - 1]
    p99 = ordered[ceil(len(ordered) * 0.99) - 1]
    print(f"{name}: median {median:.1f} us [{ordered[low - 1]:.1f}, {ordered[high - 1]:.1f}], "
          f"p99 {p99:.1f} us")
    return median


if __name__ == "__main__":
    points = make_points(POINTS)
    print(f"count: {count_sqrt(points, RADIUS)}, {count_squared(points, RADIUS)}")
    print(f"ranks: median {interval_ranks(REPEAT, 0.5)}, p99 {interval_ranks(REPEAT, 0.99)}")
    sqrt_times, squared_times, total = [], [], 0
    for _ in range(REPEAT):
        for work, times in ((count_sqrt, sqrt_times), (count_squared, squared_times)):
            elapsed, result = time_us(work, points)
            times.append(elapsed)
            total += result
    print(f"total: {total}")
    ratio = report("sqrt", sqrt_times) / report("squared", squared_times)
    print(f"ratio: {ratio:.2f}")
```

```cpp
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <string_view>
#include <vector>

namespace {

using float64_t = double;
static_assert(sizeof(float64_t) == 8U, "float64_t must be 64 bits");

constexpr std::int64_t kPoints{100000};
constexpr std::size_t kRepeat{1001U};
constexpr float64_t kRadius{50.0};

struct Point {
  float64_t x;
  float64_t y;
  float64_t z;
};
using Points = std::vector<Point>;
using Times = std::vector<float64_t>;

struct Ranks {
  std::size_t low;
  std::size_t high;
};

// 실행할 때마다 같은 x, y, z 좌표(m)를 만든다.
Points make_points() {
  Points points{};
  points.reserve(static_cast<std::size_t>(kPoints));
  for (std::int64_t i{0}; i < kPoints; ++i) {
    points.push_back(Point{static_cast<float64_t>(((i * 7919) % 20001) - 10000) * 0.01,
                           static_cast<float64_t>(((i * 6101) % 20011) - 10005) * 0.01,
                           static_cast<float64_t>(((i * 4099) % 503) - 200) * 0.01});
  }
  return points;
}

float64_t squared_range(const Point& p) { return (p.x * p.x) + (p.y * p.y) + (p.z * p.z); }

std::int64_t count_sqrt(const Points& points, const float64_t radius) {
  std::int64_t count{0};
  for (const Point& p : points) {
    count += (std::sqrt(squared_range(p)) < radius) ? 1 : 0;
  }
  return count;
}

std::int64_t count_squared(const Points& points, const float64_t radius) {
  const float64_t limit{radius * radius};
  std::int64_t count{0};
  for (const Point& p : points) {
    count += (squared_range(p) < limit) ? 1 : 0;
  }
  return count;
}

// 분위수 q의 95% 신뢰구간이 되는 두 순위(1부터 시작)를 구한다. p99는 n이 563 이상일 때만 쓴다.
Ranks interval_ranks(const std::size_t n, const float64_t q) {
  const float64_t center{static_cast<float64_t>(n) * q};
  const float64_t half{1.96 * std::sqrt(center * (1.0 - q))};
  const float64_t low{std::max(1.0, std::floor(center - half))};
  const float64_t high{std::min(static_cast<float64_t>(n), std::ceil(center + half + 1.0))};
  return Ranks{static_cast<std::size_t>(low), static_cast<std::size_t>(high)};
}

// 실행 시간(µs)을 times에 추가하고 계산 결과를 반환한다.
template <typename Work>
std::int64_t run(const Work& work, const Points& points, Times& times) {
  const auto start = std::chrono::steady_clock::now();
  const std::int64_t result{work(points, kRadius)};
  const auto stop = std::chrono::steady_clock::now();
  times.push_back(std::chrono::duration<float64_t, std::micro>(stop - start).count());
  return result;
}

float64_t quantile(const Times& ordered, const float64_t q) {
  const float64_t rank{std::ceil(static_cast<float64_t>(ordered.size()) * q)};
  return ordered[static_cast<std::size_t>(rank) - 1U];
}

float64_t report(const std::string_view name, Times times) {
  std::sort(times.begin(), times.end());
  const Ranks ranks{interval_ranks(times.size(), 0.5)};
  const float64_t median{quantile(times, 0.5)};
  std::cout << name << ": median " << median << " us [" << times[ranks.low - 1U] << ", "
            << times[ranks.high - 1U] << "], p99 " << quantile(times, 0.99) << " us\n";
  return median;
}

}  // namespace

int main() {
  std::int32_t status{0};
  try {
    const Points points{make_points()};
    std::cout << "count: " << count_sqrt(points, kRadius) << ", "
              << count_squared(points, kRadius) << '\n';
    const Ranks mid{interval_ranks(kRepeat, 0.5)};
    const Ranks tail{interval_ranks(kRepeat, 0.99)};
    std::cout << "ranks: median (" << mid.low << ", " << mid.high << "), p99 (" << tail.low
              << ", " << tail.high << ")\n";
    Times sqrt_times{};
    Times squared_times{};
    sqrt_times.reserve(kRepeat);
    squared_times.reserve(kRepeat);
    std::int64_t total{0};
    for (std::size_t i{0U}; i < kRepeat; ++i) {
      total += run(count_sqrt, points, sqrt_times);
      total += run(count_squared, points, squared_times);
    }
    std::cout << "total: " << total << '\n' << std::fixed << std::setprecision(1);
    const float64_t sqrt_median{report("sqrt", sqrt_times)};
    const float64_t squared_median{report("squared", squared_times)};
    std::cout << std::setprecision(2) << "ratio: " << (sqrt_median / squared_median) << '\n';
  } catch (...) {
    status = 1;
  }
  return status;
}
```

C++ 코드를 `range_filter.cpp`로 저장하고 다음과 같이 빌드하여 실행한다.

```bash
g++ -std=c++17 -O2 range_filter.cpp -o range_filter
./range_filter
```

출력은 다음과 같다. 대괄호 안의 값은 중앙값의 95% 신뢰구간이다.

```text
count: 19581, 19581
ranks: median (469, 533), p99 (984, 999)
total: 39201162
sqrt: median 144.0 us [143.9, 144.2], p99 339.1 us
squared: median 64.7 us [64.5, 64.9], p99 140.2 us
ratio: 2.23
```

Python에서도 `count`, `ranks`, `total`의 값은 같다. 시간은 중앙값 501.9 µs와 417.3 µs이며 비율은 1.20이다. NumPy는 연산마다 배열 전체를 따로 처리하고, 곱셈의 결과를 담을 배열도 만든다. 이 시간이 두 구현에 모두 더해져 제곱근의 비중이 작아진 것으로 볼 수 있다. 따라서 한 언어에서 구한 비율을 다른 언어에 적용하지 않는다.

프로그램을 여러 번 새로 시작하여 비율을 모으는 명령은 다음과 같다.

```bash
for i in $(seq 30); do ./range_filter | grep ratio; done | sort -k2 -n
```

정렬된 30개의 비율에서 9번째와 22번째 값이 95% 신뢰구간의 양 끝이다. 3.2절의 식에 $$n=30$$, $$q=0.5$$를 넣은 순위다. $$n$$이 작아 실제로는 95%보다 조금 넓은 구간이다.

### 6.2 Google Benchmark로 작성한 코드

다음은 같은 비교를 Google Benchmark로 작성한 코드다. `for (auto _ : state)` 안의 코드만 측정하며, 이 반복문의 횟수는 library가 정한다. 입력은 반복문 앞에서 만들어 측정에 넣지 않는다.

MISRA C++:2023의 일부 규칙은 지키지 않는다. `BENCHMARK` 매크로가 측정할 함수를 전역 변수로 등록하고(6.7.2), 반복문의 변수 `_`는 이름만 있고 읽지 않기 때문이다(5.10.1, 0.1.1). 6.1절의 코드와 같이 `std::vector`도 사용한다(21.6.1). 차량에 탑재하지 않는 시험 코드에만 사용한다.

```cpp
#include <benchmark/benchmark.h>

#include <cmath>
#include <cstddef>
#include <cstdint>
#include <vector>

namespace {

using float64_t = double;
static_assert(sizeof(float64_t) == 8U, "float64_t must be 64 bits");

struct Point {
  float64_t x;
  float64_t y;
  float64_t z;
};

std::vector<Point> make_points(const std::int64_t size) {
  std::vector<Point> points{};
  points.reserve(static_cast<std::size_t>(size));
  for (std::int64_t i{0}; i < size; ++i) {
    points.push_back(Point{static_cast<float64_t>(((i * 7919) % 20001) - 10000) * 0.01,
                           static_cast<float64_t>(((i * 6101) % 20011) - 10005) * 0.01,
                           static_cast<float64_t>(((i * 4099) % 503) - 200) * 0.01});
  }
  return points;
}

float64_t squared_range(const Point& p) { return (p.x * p.x) + (p.y * p.y) + (p.z * p.z); }

void BM_Sqrt(benchmark::State& state) {
  const std::vector<Point> points{make_points(state.range(0))};
  for (auto _ : state) {
    std::int64_t count{0};
    for (const Point& p : points) {
      count += (std::sqrt(squared_range(p)) < 50.0) ? 1 : 0;
    }
    benchmark::DoNotOptimize(count);
  }
}

void BM_Squared(benchmark::State& state) {
  const std::vector<Point> points{make_points(state.range(0))};
  for (auto _ : state) {
    std::int64_t count{0};
    for (const Point& p : points) {
      count += (squared_range(p) < 2500.0) ? 1 : 0;
    }
    benchmark::DoNotOptimize(count);
  }
}

}  // namespace

BENCHMARK(BM_Sqrt)->Arg(100000)->Unit(benchmark::kMicrosecond);
BENCHMARK(BM_Squared)->Arg(100000)->Unit(benchmark::kMicrosecond);

BENCHMARK_MAIN();
```

Ubuntu 22.04의 패키지는 1.6.1이며 아래의 `0.2s` 형식을 지원하지 않는다. 다음과 같이 1.9.4를 설치한다.

```bash
git clone --branch v1.9.4 --depth 1 https://github.com/google/benchmark.git
cmake -S benchmark -B benchmark/build -DCMAKE_BUILD_TYPE=Release \
  -DBENCHMARK_ENABLE_TESTING=OFF -DCMAKE_INSTALL_PREFIX=$HOME/benchmark-install
cmake --build benchmark/build --target install
```

코드를 `range_benchmark.cpp`로 저장하고 다음과 같이 실행한다. 두 함수의 측정을 9번씩 무작위 순서로 섞고 통계만 출력하는 명령이다. 측정 한 번이 0.2초 이상이 되도록 library가 반복문의 횟수를 정하고, 그 평균 시간을 구한다.

```bash
g++ -std=c++17 -O2 range_benchmark.cpp -o range_benchmark \
  -I$HOME/benchmark-install/include -L$HOME/benchmark-install/lib -lbenchmark -pthread
./range_benchmark --benchmark_repetitions=9 --benchmark_min_time=0.2s \
  --benchmark_enable_random_interleaving=true --benchmark_report_aggregates_only=true
```

```text
Benchmark                         Time             CPU   Iterations
-------------------------------------------------------------------
BM_Squared/100000_mean         69.6 us         69.6 us            9
BM_Squared/100000_median       68.2 us         68.2 us            9
BM_Squared/100000_stddev       5.60 us         5.60 us            9
BM_Squared/100000_cv           8.04 %          8.04 %             9
BM_Sqrt/100000_mean             158 us          158 us            9
BM_Sqrt/100000_median           151 us          151 us            9
BM_Sqrt/100000_stddev          20.4 us         20.4 us            9
BM_Sqrt/100000_cv             12.94 %         12.94 %             9
```

`Time`은 실제로 지난 시간, `CPU`는 CPU를 사용한 시간이다. 통계를 나타내는 행의 `Iterations`는 반복문의 횟수가 아니라 측정을 되풀이한 횟수다.

`median`의 비율은 2.21배로 6.1절의 결과와 비슷하다. `cv`는 표준편차를 평균으로 나눈 값이며 측정이 얼마나 흔들렸는지 나타낸다. 이 값이 확인하려는 차이보다 크면 실행 환경을 먼저 정리한다. 반복을 늘려도 `cv` 자체는 줄지 않는다.

Google Benchmark의 반복은 한 process 안에서 이루어진다. 작은 차이를 판단할 때는 6.1절처럼 프로그램을 여러 번 새로 시작한다. 출력하는 시간은 여러 번 실행한 평균이므로, 입력 하나의 p99는 6.1절의 방법으로 구한다.

## 7. 대표적인 오픈소스 도구

### 7.1 함수와 프로그램의 비교

두 구현을 비교하는 도구는 언어와 이미 사용하는 test 도구에 맞추어 선택한다. C++ 도구는 측정할 코드와 함께 빌드하므로 라이선스도 확인한다.

| 도구 | 측정 대상 | 특징 | 적합한 경우 | 라이선스 |
| :---: | :---: | --- | :---: | :---: |
| Google Benchmark | C++ 함수 | 입력 크기별 측정, 무작위 순서, 결과 비교 스크립트 | 여러 함수의 지속적인 관리 | Apache-2.0 |
| nanobench | C++ 함수 | Header 파일 하나, 번갈아 측정한 비율의 신뢰구간 출력 | 두 구현의 비교 | MIT |
| Catch2 | C++ 함수 | Test 코드 안에서 `BENCHMARK`로 측정 | Catch2를 사용하는 프로젝트 | BSL-1.0 |
| pyperf | Python 함수 | 여러 process의 자동 반복, 불안정한 결과의 경고 | Python 함수의 비교 | MIT |
| pytest-benchmark | Python 함수 | pytest로 실행, 이전 결과보다 느리면 실패 처리 | pytest를 사용하는 프로젝트 | BSD-2-Clause |
| hyperfine | 프로그램 | 언어와 관계없이 측정, 준비 명령 지정 | 명령줄 도구의 비교 | MIT 또는 Apache-2.0 |

_표 8. 함수와 프로그램을 비교하는 오픈소스 도구._

**C++ 함수는 Google Benchmark, Python 함수는 pyperf로 시작할 것을 권장한다.** Google Benchmark는 두 함수의 측정을 무작위 순서로 섞을 수 있고, pyperf는 process를 자동으로 반복한다. 두 기능은 2장에서 확인한 변동의 영향을 줄인다. C++ 구현 두 개만 비교할 때는 nanobench의 `compare()`가 더 간단하다. 이 함수는 두 구현을 번갈아 측정하고 비율의 95% 신뢰구간을 출력한다. 같은 library의 `relative()`는 한 구현의 측정을 끝낸 뒤 다음 구현을 측정하므로 비교에 사용하지 않는다. 이미 Catch2나 pytest로 test를 작성하고 있으면 같은 파일에 측정을 추가하는 쪽이 관리하기 쉽다.

pyperf와 hyperfine은 다음과 같이 사용한다. Ubuntu 22.04의 패키지로 설치한 hyperfine은 1.12다. 2.0은 프로그램을 직접 실행하지만, 1.12는 shell을 거쳐 실행한 뒤 shell의 시작 시간을 뺀다. 따라서 몇 ms 안에 끝나는 프로그램은 1.12의 결과가 더 크게 변할 수 있다.

```bash
python3 -m pip install pyperf
python3 -m pyperf timeit -s 'import numpy as np; x = np.ones(100000)' 'np.sqrt(x)'
hyperfine --warmup 3 --runs 30 './range_filter'
```

### 7.2 도구에 따른 측정 결과의 차이

같은 계산도 도구가 측정하는 범위에 따라 결과가 다르다. 다음 표는 2.1절의 두 구현을 도구별로 측정한 결과다. nanobench는 `compare()`를 3번 실행했다. hyperfine은 입력을 만든 뒤 함수를 2번 또는 302번 실행하고 끝나는 프로그램을 측정했으며, 두 프로그램의 순서를 바꾸며 4번 되풀이했다.

| 언어 | 도구 | 제곱근으로 비교 | 제곱한 값으로 비교 | 비율 |
| :---: | :---: | :---: | :---: | :---: |
| C++ | 6.1절의 코드 | 144.0 µs | 64.7 µs | 2.23 |
|  | Google Benchmark | 151 µs | 68.2 µs | 2.21 |
|  | nanobench | 147.6~150.7 µs | 64.4~67.0 µs | 2.29~2.33 |
|  | hyperfine(함수 302번) | 47.9~52.8 ms | 22.6~25.2 ms | 1.91~2.21 |
|  | hyperfine(함수 2번) | 2.7~5.4 ms | 2.5~5.4 ms | 0.89~1.37 |
| Python | 6.1절의 코드 | 501.9 µs | 417.3 µs | 1.20 |
|  | pyperf | 534 µs | 475 µs | 1.12 |

_표 9. 같은 두 구현을 도구별로 측정한 결과. 실측한 중앙값이며, 범위는 되풀이한 측정의 최솟값과 최댓값이다._

- **함수만 측정한 C++ 도구**: 비율이 2.21~2.33이다. 어느 도구로 측정해도 제곱한 값으로 비교하는 구현이 2배 이상 빠르다.
- **hyperfine**: 프로그램의 시작과 입력을 만드는 시간이 포함된다. 함수를 2번만 실행하면 이 시간이 대부분이어서 어느 구현이 빠른지 판단할 수 없다. 302번 실행해도 비율이 되풀이할 때마다 1.91~2.21로 달라졌다. 따라서 함수의 비교에는 사용하지 않는다.
- **pyperf**: 6.1절의 코드보다 비율이 작다. pyperf는 두 함수를 차례로 측정하므로 그사이에 컴퓨터의 상태가 달라졌을 수 있으나, 차이의 원인은 확인하지 않았다. 두 함수의 차이가 이 정도로 작으면 6.1절의 코드로 번갈아 측정한다.

nanobench는 실행한 명령 수와 분기 예측 실패율도 출력하지만, 여기에는 CPU의 측정 장치가 필요하다. 가상 머신인 기준 환경에서는 이 값이 출력되지 않았다.

### 7.3 실제 프로그램의 분석

처리 주기를 확인할 때는 실행 중인 프로그램에서 어느 단계가 늦는지 찾아야 한다. 함수를 비교하는 도구로는 알 수 없으며, 다음 도구를 사용한다.

| 도구 | 확인하는 것 | 코드 수정 | 적합한 경우 |
| :---: | :---: | :---: | :---: |
| perf | 함수별 CPU 사용 시간, cache miss | 불필요 | 계산이 많은 함수 찾기 |
| Tracy | 구간별 시간, lock, 메모리 할당, GPU | 필요 | C++ 프로그램의 단계별 분석 |
| Perfetto | 여러 process의 실행 순서와 CPU 배정 | 선택 | 시스템 전체의 지연 분석 |
| ros2_tracing | ROS 2의 callback과 message 전달 | 불필요 | ROS 2 node 사이의 지연 분석 |
| HdrHistogram_c | 기록한 latency의 p99와 최댓값 | 필요 | 오래 실행하는 프로그램의 latency 기록 |

_표 10. 실행 중인 프로그램을 분석하는 오픈소스 도구._

ros2_tracing은 LTTng라는 Linux의 기록 도구를 사용하므로 Linux에서만 동작한다. ROS 2 Iron부터는 설치한 그대로 기록할 수 있다. Ubuntu 22.04에서 사용하는 Humble은 LTTng를 설치하고 `tracetools` package를 다시 빌드해야 한다. HdrHistogram_c는 측정값을 모두 저장하는 대신 구간별 횟수로 저장한다. 따라서 오래 기록해도 메모리 사용량이 계속 늘지 않는다. 이 도구들로 latency를 기록할 때도 시작 시각은 4.3절의 기준을 따른다.

### 7.4 하드웨어와 시스템의 성능 측정

프로그램이 느린 원인이 하드웨어의 한계인지 확인하려면 그 컴퓨터가 낼 수 있는 성능을 먼저 측정한다. 예를 들어 저장장치의 쓰기 속도보다 센서의 데이터가 많으면 코드를 고쳐도 해결되지 않는다.

| 도구 | 측정하는 것 | 적합한 경우 |
| :---: | --- | :---: |
| STREAM | 메모리 bandwidth(1초에 전송하는 양) | 큰 배열과 영상의 처리 |
| fio | 저장장치의 읽기와 쓰기 속도, 지연 | 센서 데이터의 녹화 |
| iperf3 | 네트워크 bandwidth와 손실 | Ethernet 센서의 연결 |
| cyclictest | 정해진 시각과 thread가 실제로 깨어난 시각의 차이 | 주기적인 실시간 처리 |
| MLPerf Inference | 신경망 모델의 추론 속도 | 추론용 하드웨어의 비교 |

_표 11. 하드웨어와 시스템의 성능을 측정하는 오픈소스 도구._

fio로 쓰기를 시험할 때 저장장치 자체(`/dev/sda` 등)를 대상으로 지정하면 저장된 데이터가 손상된다. fio는 mount된 장치에 쓰는 시험을 기본으로 중단하지만, mount하지 않은 장치는 보호되지 않는다. 시험용 파일을 만들어 지정한다.

### 7.5 성능 저하의 자동 확인

코드를 바꿀 때마다 측정하면 느려진 변경을 일찍 찾을 수 있다.

- **Google Benchmark의 `compare.py`**: 실행 파일 두 개나 저장한 결과 두 개를 비교한다. 각각 9회 이상 반복한 결과가 있으면 통계 검정으로 차이가 우연인지 확인한다.
- **pytest-benchmark의 `--benchmark-compare-fail`**: 저장한 결과보다 정한 비율 이상 느리면 test를 실패로 처리한다.
- **github-action-benchmark**: GitHub Actions에서 Google Benchmark, Catch2, pytest-benchmark의 결과를 저장하고 이전 결과와 비교한다. 알림을 받으려면 `comment-on-alert`나 `fail-on-alert`를 켠다. 기준의 기본값은 이전 값의 200%이므로, 2배보다 적게 느려진 변경을 찾으려면 `alert-threshold`를 낮춘다.

여러 사용자가 함께 쓰는 CI 서버는 실행할 때마다 CPU와 부하가 다를 수 있다. 작은 차이를 자동으로 판단하려면 같은 컴퓨터를 계속 사용하고, 두 version을 한 번에 함께 측정한다.

## 정리

- 두 구현은 한 process 안에서 번갈아 측정하고, 프로그램을 여러 번 새로 시작하여 process마다 비율을 구한다. 컴퓨터가 느려지면 두 구현이 함께 느려지므로 비율의 변동이 중앙값의 변동보다 작다.
- 필요한 비율을 먼저 정하고, 비율의 신뢰구간 전체가 그 값보다 클 때만 코드를 바꾼다. 같은 구현끼리 비교하여 측정 방법의 오차도 확인한다.
- 두 구현의 비교에는 중앙값, 처리 주기의 확인에는 p99를 사용한다. 3.2절의 식으로 p99의 95% 신뢰구간을 구하려면 측정값이 563개 이상 필요하다.
- 입력을 늘려도 시간이 늘지 않으면 컴파일러가 계산을 없앤 것인지 확인한다. 시험 입력은 크기, 분포, 순서를 실제 데이터와 같게 만든다.
- 주기적인 입력의 latency는 처리를 시작한 시각이 아니라 입력이 도착할 시각부터 측정한다.
- C++ 함수는 Google Benchmark, Python 함수는 pyperf로 비교한다. C++ 구현 두 개만 비교할 때는 nanobench의 `compare()`도 적합하다. hyperfine은 프로그램의 시작 시간을 포함하므로 함수의 비교에는 사용하지 않는다.

## 참고 자료

- Google, "Benchmark User Guide," Google Benchmark. <https://github.com/google/benchmark/blob/main/docs/user_guide.md>
- Google, "Reducing Variance," Google Benchmark. <https://github.com/google/benchmark/blob/main/docs/reducing_variance.md>
- Google, "Random Interleaving," Google Benchmark. <https://github.com/google/benchmark/blob/main/docs/random_interleaving.md>
- Google, "Benchmark Tools," Google Benchmark. <https://github.com/google/benchmark/blob/main/docs/tools.md>
- D. Peter, "hyperfine," GitHub. <https://github.com/sharkdp/hyperfine>
- M. Leitner-Ankerl, "nanobench," GitHub. <https://github.com/martinus/nanobench>
- Catch2, "Authoring benchmarks," GitHub. <https://github.com/catchorg/Catch2/blob/devel/docs/benchmarks.md>
- Python Software Foundation, "pyperf," GitHub. <https://github.com/psf/pyperf>
- I. C. Mărieș, "pytest-benchmark," GitHub. <https://github.com/ionelmc/pytest-benchmark>
- "perf: Linux profiling with performance counters." <https://perfwiki.github.io/main/>
- B. Taudul, "Tracy Profiler," GitHub. <https://github.com/wolfpld/tracy>
- Google, "Perfetto," GitHub. <https://github.com/google/perfetto>
- C. Bédard, I. Lütkebohle, M. Dagenais, "ros2_tracing: Multipurpose Low-Overhead Framework for Real-Time Tracing of ROS 2," IEEE Robotics and Automation Letters, 2022. <https://github.com/ros2/ros2_tracing>
- HdrHistogram, "HdrHistogram_c," GitHub. <https://github.com/HdrHistogram/HdrHistogram_c>
- J. D. McCalpin, "STREAM Benchmark Reference Information," University of Virginia. <https://www.cs.virginia.edu/stream/ref.html>
- J. Axboe, "fio," GitHub. <https://github.com/axboe/fio>
- ESnet, "iperf3," GitHub. <https://github.com/esnet/iperf>
- Arch Linux manual pages, "cyclictest(8)." <https://man.archlinux.org/man/cyclictest.8>
- MLCommons, "MLPerf Inference Benchmark Suite," GitHub. <https://github.com/mlcommons/inference>
- "github-action-benchmark," GitHub. <https://github.com/benchmark-action/github-action-benchmark>
- T. Mytkowicz, A. Diwan, M. Hauswirth, P. F. Sweeney, "Producing Wrong Data Without Doing Anything Obviously Wrong!," ASPLOS, 2009. <https://users.cs.northwestern.edu/~robby/courses/322-2013-spring/mytkowicz-wrong-data.pdf>
- T. Kalibera, R. Jones, "Rigorous Benchmarking in Reasonable Time," ISMM, 2013. <https://kar.kent.ac.uk/33611/>
- T. Hoefler, R. Belli, "Scientific Benchmarking of Parallel Computing Systems," SC15, 2015. <https://htor.inf.ethz.ch/publications/img/hoefler-scientific-benchmarking.pdf>
- J. Chen, J. Revels, "Robust Benchmarking in Noisy Environments," arXiv:1608.04295, 2016. <https://arxiv.org/abs/1608.04295>
- J.-Y. Le Boudec, "Performance Evaluation of Computer and Communication Systems," EPFL Press. <https://leboudec.github.io/perfeval/>
- G. Tene, "wrk2," GitHub. <https://github.com/giltene/wrk2>
- Python, "timeit — Measure execution time of small code snippets." <https://docs.python.org/3/library/timeit.html>
- Linux man-pages, "clock_gettime(2)." <https://man7.org/linux/man-pages/man2/clock_gettime.2.html>

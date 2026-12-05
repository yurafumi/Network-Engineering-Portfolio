# Troubleshooting & Lessons Learned

구축하면서 겪은 문제는 발생 즉시 아래 형식으로 기록합니다.

## Issue 1 – L3 Routed Link 수정

### Problem
초기 계획에 Routed p2p Link를 /30 네트워크로 기획해서 ip 주소를 낭비

### Root Cause
관성적으로 L3 Router 간 연결을 /30 네트워크로 해버렸다.

### Solution
기획을 /31 대역으로 수정, ip주소 재설정

### Verification
P2P routed link이므로 RFC 3021 기반 /31 사용

### Lesson Learned
- /30 대역에서 /31 대역으로 수정 후 네트워크/브로드캐스트 주소를 절약해서 기존 라우팅만으로 .11까지 사용되었던 것을 .5 까지 절약할 수 있었다.



## Issue 2 – OSPF 기기간 MTU 불일치 문제

### Problem
OSPF 설정 중 라우터간 exSTART 상태가 발생. (neighbor관계는 되었으나 라우팅 광고 교환 전)

### Root Cause
Containerlab의 veth 인터페이스(FRR이 이것을 상속)와 Arista cEOS의 L3 인터페이스 간 기본 MTU 설정 차이로 인해 cEOS의 MTU 설정은 1500, FRRouting MTU 는 9500 이었다.

### Solution
랩재배포시 동일한 설정 유지를 위해 YAML 파일을 수정하였다.
```
links:
  - endpoints: ["edge:eth1", "core1:eth1"]
    mtu: 1500
  - endpoints: ["edge:eth2", "core2:eth1"]
    mtu: 1500
```

일반적 기업 캠퍼스 네트워크 구현하는 목적을 고려해서 MTU 값을 1500으로 통일하였다. 

### Verification
interface 설정에서 MTU 1500 을 확인
라우터간 FULL 상태 확인
랩 재배포 후 설정 유지 여부 확인

### Lesson Learned
- MTU값을 랩의 확장성을 위해 최대치로 하려했으나 배포 호환성을 위해서 기본값으로 통일하는 선택을 했다.
- 멀티벤더 환경에서는 동일한 표준 프로토콜을 사용하더라도 장비별 기본 설정값이 다를 수 있다.
- MTU는 단순한 인터페이스 설정값이 아니라 라우팅 프로토콜의 동작 및 데이터 전송 효율에 영향을 미치는 네트워크 설계 요소이다.



## Issue 3 - Service Network Failure

### Problem
```
DHCP Server 구축을 위해 svc1에 고정 IP와 Default Gateway(vlan20)를 설정했으나 ping 실패
From 10.1.20.10 icmp_seq=1 Destination Host Unreachable
원인 파악을 위해 계층별 네트워크 상태를 확인하였다.
access 스위치의 trunk 와 access 에서 vlan 20 확인과 mac-table의 학습이 잘 되어있는지 확인, VRRP Status와 VIP 확인을 했다.
```

### Root Cause
초기 YAML 작성 과정에서 IP 주소의 두 번째 Octet을 잘못 입력하여 svc1이 실제 VLAN 20과 다른 IP 서브넷으로 구성되었다.

### Solution
svc1의 IP 주소를 실제 VLAN 20 체계에 맞게 수정
```
sudo ip addr del 10.1.20.10/24 dev eth1
sudo ip addr add 10.10.20.10/24 dev eth1
sudo ip route replace default via 10.10.20.1 dev eth1
```

재배포를 위해서 YAML도 수정
```
exec:
  - sudo ip link set dev eth1 up
  - sudo ip addr replace 10.10.20.10/24 dev eth1
  - sudo ip route replace default via 10.10.20.1 dev eth1
```

### Verification
```
[*]─[svc1]─[~]
└──> ip -br add
lo               UNKNOWN        127.0.0.1/8 ::1/128 
eth0@if250       UP             172.30.30.21/24 fe80::42:acff:fe1e:1e15/64 
eth1@if257       UP             10.10.20.10/24 fe80::a8c1:abff:fec3:5e1/64 

[*]─[svc1]─[~]
└──> ip route
10.10.20.0/24 dev eth1 proto kernel scope link src 10.10.20.10 
172.30.30.0/24 dev eth0 proto kernel scope link src 172.30.30.21 

[*]─[svc1]─[~]
└──> ping -c 3 10.10.20.1
PING 10.10.20.1 (10.10.20.1) 56(84) bytes of data.
64 bytes from 10.10.20.1: icmp_seq=1 ttl=64 time=8.12 ms
64 bytes from 10.10.20.1: icmp_seq=2 ttl=64 time=1.55 ms
64 bytes from 10.10.20.1: icmp_seq=3 ttl=64 time=1.35 ms
```

### Lesson Learned
- DHCP 서버를 위해 서버의 IP를 고정하는 과정에서 미리 입력 실수를 찾아낸것이 다행이었다.
나중에 자동화 배포를 위해서도 YAML 파일을 작성하는데 있어서는 충분한 사전 검증이 필요하다.


## Issue 4 DHCP Default Route Conflict

#### Problem

DHCP Server 및 DHCP Relay 구성 이후 Client가 정상적으로 IP 주소와 Default Gateway를 할당받았으나, Campus Network가 아닌 Containerlab Management Network의 Default Route가 우선 선택되는 문제를 발견하였다.

```text
default via 172.30.30.1 dev eth0
default via 10.10.10.1 dev eth1 metric 526
10.10.10.0/24 dev eth1 proto kernel scope link src 10.10.10.147
172.30.30.0/24 dev eth0 proto kernel scope link src 172.30.30.22
```

#### Troubleshooting

`ip -br addr` 및 `ip route` 명령어를 통해 Client의 IP 주소와 Routing Table을 확인하였다.

| 확인 항목 | 분석 결과 |
|---|---|
| DHCP IP Allocation | 정상 |
| DHCP Default Gateway | 정상 |
| Management Interface | eth0 |
| Data Plane Interface | eth1 |
| Default Route | 중복 존재 |
| Route Metric | Management Route 우선 |

DHCP Server 및 Relay의 문제가 아닌 Linux Routing Table의 경로 선택 문제임을 확인하였다.

#### Root Cause 

Containerlab은 컨테이너 배포 시 Management Network 연결을 위한 Default Route를 자동으로 구성한다.

DHCP Client가 새로운 Default Route를 추가하더라도 기존 Management Default Route의 Metric이 더 낮으므로 Management Network가 우선 선택된다.

이로 인해 실제 Campus Network의 L3 Gateway를 경유하지 않고 Management Network로 트래픽이 전달될 수 있다.

#### Solution 

Management Interface의 Default Route만 제거하고, DHCP를 통해 할당받은 Default Route를 사용하도록 구성한다.

```bash
sudo ip route flush default dev eth0
```

Management Gateway의 IP 주소를 직접 지정하지 않아 Management Network 주소 변경 시에도 동일한 명령어를 사용할 수 있도록 구성하였다.

#### Deployment Improvement 

Containerlab 재배포 시 동일한 문제가 발생하지 않도록 YAML의 `exec` 설정에 반영한다.

```yaml
exec:
  - sudo ip link set dev eth1 up
  - sudo ip route flush default dev eth0
  - sudo busybox udhcpc -i eth1 -b -t 3 -T 3 -A 10
```

또한 네트워크 장비의 부팅 시간, STP 및 VRRP 수렴 시간, DHCP Server 실행 시점의 차이를 고려하여 DHCP Client가 초기 주소 할당 실패 이후에도 백그라운드에서 재시도하도록 구성한다.

고정된 Startup Delay에 의존하지 않고 DHCP 프로토콜의 재시도 메커니즘을 활용하여 배포 안정성을 확보하는 것을 목표로 한다.

#### Verification 

```bash
[*]─[pc-user]─[~]
└──> ip -br addr
lo               UNKNOWN        127.0.0.1/8 ::1/128 
eth1@if327       UP             10.10.10.147/24 fe80::a8c1:abff:fea5:ea1/64 
eth0@if333       UP             172.30.30.22/24 fe80::42:acff:fe1e:1e16/64 

[*]─[pc-user]─[~]
└──> ip route
default via 10.10.10.1 dev eth1
10.10.10.0/24 dev eth1 proto kernel scope link src 10.10.10.147 
172.30.30.0/24 dev eth0 proto kernel scope link src 172.30.30.22 

[*]─[pc-user]─[~]
└──> ip route get 10.10.20.10
10.10.20.10 via 10.10.10.1 dev eth1 src 10.10.10.147 uid 1000 
    cache 

[*]─[pc-user]─[~]
└──> ip route get 8.8.8.8
8.8.8.8 via 10.10.10.1 dev eth1 src 10.10.10.147 uid 1000 
    cache 
```

- DHCP IP 주소 및 Default Gateway 할당 확인
- Management Default Route 제거 확인
- Management Network Connected Route 유지 확인
- 재배포 이후 DHCP 자동 할당 및 재시도 동작 확인

#### Lessons Learned 

- DHCP 주소 할당 성공이 올바른 Routing Path를 보장하는 것은 아니다.
- 동일한 Prefix의 경로가 존재할 경우 Route Metric에 따라 우선순위가 결정된다.
- Management Plane과 Data Plane의 경로를 명확히 분리해야 한다.
- 가상 네트워크 실습 환경에서는 플랫폼이 자동으로 생성하는 네트워크 설정도 고려해야 한다.
- 자동화된 인프라 배포에서는 서비스 간 실행 시점의 차이와 재시도 메커니즘을 고려해야 한다.
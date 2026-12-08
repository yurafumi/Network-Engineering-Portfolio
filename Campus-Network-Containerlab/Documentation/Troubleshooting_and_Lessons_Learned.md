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

## Issue 2 — MSTP Root 선출과 포트 역할별 보호 정책
### Problem
코어와 액세스 스위치 사이에 이중 링크를 구성한 뒤 show spanning-tree를 확인했을 때, Access2가 MST0의 Root Bridge로 선출되어 있었다. 설계상 Root 역할은 Core 1이 맡고, Core 2는 Core 1 장애 시 Root 역할을 이어받도록 의도했다.  Verification show spanning tree 1.png

### Root Cause
초기 구성에서 스위치들의 MST0 우선순위가 모두 32768로 같았다. 우선순위가 같으면 Bridge ID의 MAC 주소가 선출을 결정하므로 Access2가 Root가 됐다.

### Solution
- Core 1에 root primary, Core 2에 root secondary를 적용했다. priority 값을 직접 지정할 수 도 있었지만 설정을 읽을 때 각 코어의 의도된 역할을 바로 파악할 수 있도록 역할이 드러나는 명령을 선택했다.
- 단말 포트 보호. PC와 서버가 연결된 포트에 PortFast를 적용하고 BPDU Guard는 전역 기본값으로 설정했다. 전역 설정은 PortFast 상태인 포트에 적용되므로 단말 포트에 스위치가 연결되어 BPDU가 들어오면 해당 포트를 차단할 수 있다. 
- Root 보호. 코어에서 액세스 스위치로 향하는 포트에는 Root Guard를 개별 적용했다. 해당 포트가 superior BPDU를 받으면 root-inconsistent 상태로 전환되어 그 포트를 통해 Root 역할이 액세스 계층으로 넘어가는 것을 막는다.
- 미사용 포트 처리. 이번 토폴로지에서 확인한 포트는 모두 링크에 사용 중이어서 별도로 shutdown할 포트가 없다. 물리 장비에서 같은 구성을 적용할 때는 토폴로지와 실제 포트 목록을 대조해 미사용 포트를 식별한다.

### Verification
show spanning-tree에서 MST0 Root ID가 Core 1의 Bridge ID와 일치하는지 확인한다. Core 1 장애를 일으켜 Core 2의 Root 전환을 확인했다.

### Lesson Learned
VLAN은 브로드캐스트 도메인을 나누고, MSTP는 이중 링크에서 L2 루프를 막는다. 이중화 구성을 검증할 때는 링크 상태와 함께 어떤 장비가 Root인지 확인해야 한다. PortFast, BPDU Guard, Root Guard도 포트가 단말을 연결하는지 하위 스위치를 연결하는지에 따라 적용 위치를 정한다.

## Issue 3 – OSPF 기기간 MTU 불일치 문제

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



## Issue 4 - Service Network Failure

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


## Issue 5 - DHCP Default Route Conflict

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


## Issue 6 - Edge -> ISP Default Route Conflict

### Problem
Edge 라우터에서 containerlab의 기본 경로가 WAN 경로보다 우선되어 ping 8.8.8.8 은 정상 작동 했지만 실제 라우팅 경로는 설계한 경로가 아닌 다른 경로로 라우팅 되고 있었음.

### Root Cause
FRR에서 show ip route를 확인한 결과, eth3의 정적 기본 경로가 있었지만 eth0의 관리망 기본 경로에 K>*가 표시됐다. Linux의 ip route get 192.0.2.1에서도 via 172.30.30.1 dev eth0가 확인됐다. 두 기본 경로가 같은 라우팅 테이블에 있었다.

### Solution
FRR Edge에서 ip -4 route flush default dev eth0를 직접 실행하자 192.0.2.1의 조회 결과가 
```via 203.0.113.0 dev eth3 src 203.0.113.1```로 바뀌었다. 같은 명령을 YAML의 exec에 넣었을 때는 재배포 후에도 관리망 기본 경로가 남아 있었다.

MikroTik CHR로 교체한 뒤에는 관리 포트 ether1과 관리망 기본 경로가 mgmt VRF에, ISP 방향 기본 경로가 main VRF에 있는 것을 확인했다.

### Verification
```
[admin@edge] > ip route print                
Flags: D - DYNAMIC; A - ACTIVE; c - CONNECT, s - STATIC, o - OSPF; + - ECMP
Columns: DST-ADDRESS, GATEWAY, ROUTING-TABLE, DISTANCE
#      DST-ADDRESS     GATEWAY             ROUTING-TABLE  DISTANCE
0  As  0.0.0.0/0       203.0.113.0         main                  1
  DAo+ 10.10.10.0/24   10.10.255.0%ether2  main                110
  DAo+ 10.10.10.0/24   10.10.255.2%ether3  main                110
  DAo+ 10.10.20.0/24   10.10.255.0%ether2  main                110
  DAo+ 10.10.20.0/24   10.10.255.2%ether3  main                110
  DAo+ 10.10.30.0/24   10.10.255.0%ether2  main                110
  DAo+ 10.10.30.0/24   10.10.255.2%ether3  main                110
  DAo+ 10.10.99.0/24   10.10.255.0%ether2  main                110
  DAo+ 10.10.99.0/24   10.10.255.2%ether3  main                110
  DAc  10.10.255.0/31  ether2              main                  0
  DAc  10.10.255.2/31  ether3              main                  0
  DAo  10.255.10.1/32  10.10.255.0%ether2  main                110
  DAo  10.255.10.2/32  10.10.255.2%ether3  main                110
  DAc  10.255.10.3/32  lo                  main                  0
  DAc  203.0.113.0/31  ether4              main                  0
;;; clab-mgmt
1  As  0.0.0.0/0       172.30.30.1@mgmt    mgmt                  1
  DAc  172.30.30.0/24  ether1@mgmt         mgmt                  0
  ```


### Lesson Learned
- VRF의 개념을 실제 예시로 경험 할 수 있었다.
관리망과 실습 트래픽을 VRF로 분리하면 두 기본 경로를 독립적으로 사용할 수 있다.
기본 경로가 설정돼 있어도 목적지 조회와 실제 송신 인터페이스를 확인해야 한다. 


## Issue 7 - PAT설정을 위해 Edge를 FRR에서 MikroTik CHR로 교체

### Problem
PAT를 설정하는 과정에서 기존 cEOS-lab 4.37.0F의 L3 포트에서는 ip nat 명령이 인식되지 않았다. 

### Root Cause
cEOS 내부의 지원 제한 원인까지는 확인하지 못했다. 아마도 cEOS-lab 버전의 제한과 물리적 NAT 동작을 하는 arista 장비의 특성때문이라 생각된다.

### Solution
기존 버전을 campus-frr-baseline 태그로 보존하고 Containerlab에서 MikroTik CHR로 교체했다. ISP는 FRR로 유지했다. 
교체 후에는 기존 주소 체계와 OSPF Area 0을 복원하고, VLAN 10·30에서 ISP lo까지의 통신과 NAT 변환을 검증했다.

### Verification
```
[admin@edge] > ip firewall connection/print detail where srcnat=yes
Flags: S - SEEN-REPLY; C - CONFIRMED; s - SRCNAT
0 SCs protocol=icmp src-address=10.10.10.156 dst-address=192.0.2.1
      reply-src-address=192.0.2.1 reply-dst-address=203.0.113.1 icmp-type=8
      icmp-code=0 icmp-id=3 timeout=0s orig-packets=81 orig-bytes=6 804
      orig-fasttrack-packets=0 orig-fasttrack-bytes=0 repl-packets=81
      repl-bytes=6 804 repl-fasttrack-packets=0 repl-fasttrack-bytes=0
      orig-rate=0bps repl-rate=0bps
 
1 SCs protocol=icmp src-address=10.10.30.171 dst-address=192.0.2.1
      reply-src-address=192.0.2.1 reply-dst-address=203.0.113.1 icmp-type=8
      icmp-code=0 icmp-id=4 timeout=0s orig-packets=76 orig-bytes=6 384
      orig-fasttrack-packets=0 orig-fasttrack-bytes=0 repl-packets=76
      repl-bytes=6 384 repl-fasttrack-packets=0 repl-fasttrack-bytes=0
      orig-rate=0bps repl-rate=0bps


[admin@edge] > ip firewall nat print stats
Columns: CHAIN, ACTION, BYTES, PACKETS
# CHAIN   ACTION   BYTES  PACKETS
;;; Campus USERS PAT
0 srcnat  src-nat     84        1
;;; Campus GUEST PAT
1 srcnat  src-nat     84        1
```

### Lesson Learned
- 이번 단계의 목표는 장비 CLI에서 PAT를 구성하고 변환 결과를 확인하는 것이었다. 기존 FRR의 vtysh에서는 PAT를 구성할 수 없었고, cEOS-lab의 L3 포트에서도 ip nat 명령이 인식되지 않았다. 따라서 코어·액세스와 ISP는 유지하고 PAT를 담당하는 Edge 한 대를 교체하기로 했다.

- 후보의 필수 조건은 장비 CLI에서 OSPF와 PAT를 모두 구성할 수 있고, Containerlab에 배포할 수 있을 것이었다. 여기에 이미지 준비 과정, 비용, 현재 VM의 메모리 여유를 비교했다.

- 그 중 조건에 부합하는 건 VyOS 와 MikroTik RouterOS 였는데 배포 용이성과 메모리 자원을 고려하여 MikroTik을 선택했다. 실제로 RAM 할당량이 cEOS 2GB 에 비해 대폭 줄어든 400mb 정도이다.
하지만 무료 라이센스 기능의 한계로 속도 제한 1mbps가 걸려있다.

- 이런 문제를 사전 예방 하기 위해선 처음 설계가 중요할 것이다. 앞으로 이런 것들을 경험을 통해 더알아가고 싶다.


## cEOS-lab SVI ACL 제한으로 인한 ACL Alternative

### Problem

GUEST VLAN의 내부 네트워크 접근을 제한하기 위해 Core 스위치의 SVI에 ACL을 적용하려 했으나, cEOS 가상 플랫폼에서 다음 오류가 발생하였다.

`access-group not supported on this hardware platform`

### Root Cause

현재 사용 중인 cEOS 4.37.0F 환경에서는 SVI에 대한 IP ACL 적용이 지원되지 않았다.

### Solution

ACL 적용 위치를 Core 스위치의 SVI에서 Access1의 Ethernet4 인터페이스로 변경하였다. Inbound ACL을 적용하여 GUEST 단말의 트래픽을 네트워크 진입 단계에서 필터링하도록 구성하였다.

### Verification

- USERS, SERVERS, MGMT VLAN 접근 차단 확인
- DHCP 주소 할당 정상 동작 확인
- VRRP VIP 및 외부망 통신 정상 확인
- VRRP Failover 이후에도 동일한 보안 정책 유지 확인

### Lessons Learned

- ACL 적용 위치는 장비의 기능 지원 범위와 네트워크 구조를 함께 고려하여 결정해야 한다.
- 앞단에 ACL을 사용하면 코어 스위치 전환과 관계없이 보안 정책을 유지할 수 있다. 또한 GUEST 연결 포트가 추가될 경우 해당 포트에도 ACL을 적용해야 한다. (유지보수의 용이함 저하)
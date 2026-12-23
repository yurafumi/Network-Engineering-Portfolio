# IP 주소 설계

기존 Containerlab의 IPv4 주소 체계를 사용하되, CML v2의 VLAN 및 실제 인터페이스 매핑을 기준으로 정리하였다.

## 장비 목록

| 장비 | 플랫폼 | 역할 |
| --- | --- | --- |
| core1 | Cisco IOL-L2 | 주 Core, STP Root, HSRP Active |
| core2 | Cisco IOL-L2 | 보조 Core, HSRP Standby |
| access1 | Cisco IOL-L2 | Access (사용자 / 게스트) |
| access2 | Cisco IOL-L2 | Access (서버 / 관리) |
| edge | Cisco IOL | 경계 라우팅, PAT |
| isp | Alpine Linux | 모의 ISP |
| svc1 | Alpine Linux | DHCP 서버 |
| pc-user | Alpine Linux | 사용자 단말 |
| pc-guest | Alpine Linux | 게스트 단말 |
| pc-admin | Alpine Linux | 관리 단말 |

## 네트워크 주소 할당

### VLAN별 네트워크

| VLAN | 이름 | 네트워크 | 기본 게이트웨이 |
| ---: | --- | --- | --- |
| 10 | USERS | 10.10.10.0/24 | 10.10.10.1 |
| 20 | SERVERS | 10.10.20.0/24 | 10.10.20.1 |
| 30 | GUEST | 10.10.30.0/24 | 10.10.30.1 |
| 99 | MGMT | 10.10.99.0/24 | 10.10.99.1 |
| 100 | CORE-TRANSIT | 10.10.255.4/31 | — |
| 998 | NATIVE | — | — |
| 999 | UNUSED | — | — |

VLAN 1에는 단말 포트를 할당하지 않으며 트렁크 허용 목록에서도 제외하였다. VLAN 998과 999에는 L3 주소를 할당하지 않는다. VLAN 100은 Core 간 OSPF 전용 Transit이다.

### 라우팅 전용 네트워크

| 네트워크 | 용도 |
| --- | --- |
| 10.10.255.0/31 | core1 ↔ edge |
| 10.10.255.2/31 | core2 ↔ edge |
| 203.0.113.0/31 | edge ↔ isp |

## 인터페이스별 IP 주소

### Core SVI 및 HSRP

| 인터페이스 | 가상 IP | Core1 | Core2 |
| --- | --- | --- | --- |
| Vlan10 | 10.10.10.1 | 10.10.10.2/24 | 10.10.10.3/24 |
| Vlan20 | 10.10.20.1 | 10.10.20.2/24 | 10.10.20.3/24 |
| Vlan30 | 10.10.30.1 | 10.10.30.2/24 | 10.10.30.3/24 |
| Vlan99 | 10.10.99.1 | 10.10.99.2/24 | 10.10.99.3/24 |
| Vlan100 | — | 10.10.255.4/31 | 10.10.255.5/31 |

### 라우팅 인터페이스

| 장비 | 인터페이스 | IPv4 주소 |
| --- | --- | --- |
| core1 | Et0/3 | 10.10.255.0/31 |
| edge | Et0/0 | 10.10.255.1/31 |
| core2 | Et0/3 | 10.10.255.2/31 |
| edge | Et0/1 | 10.10.255.3/31 |
| isp | eth0 | 203.0.113.0/31 |
| edge | Et0/2 | 203.0.113.1/31 |

### Loopback 인터페이스

| 장비 | 인터페이스 | IPv4 주소 | 용도 |
| --- | --- | --- | --- |
| core1 | Lo0 | 10.255.10.1/32 | OSPF Router ID |
| core2 | Lo0 | 10.255.10.2/32 | OSPF Router ID |
| edge | Lo0 | 10.255.10.3/32 | OSPF Router ID / 관리 |
| isp | lo | 192.0.2.1/32 | 외부 통신 시험 목적지 |

### 관리망 및 단말

| 장비 | 인터페이스 | VLAN | IPv4 주소 | 게이트웨이 |
| --- | --- | ---: | --- | --- |
| access1 | Vlan99 | 99 | 10.10.99.4/24 | 10.10.99.1 |
| access2 | Vlan99 | 99 | 10.10.99.5/24 | 10.10.99.1 |
| pc-admin | eth0 | 99 | 10.10.99.10/24 | 10.10.99.1 |
| svc1 | eth0 | 20 | 10.10.20.10/24 | 10.10.20.1 |
| pc-user | eth0 | 10 | DHCP | 10.10.10.1 |
| pc-guest | eth0 | 30 | DHCP | 10.10.30.1 |

관리 트래픽은 VLAN 99의 In-Band 관리망을 사용한다. 별도의 OOB 주소는 할당하지 않았다.

## DHCP 주소 할당 범위

| VLAN | 시작 주소 | 마지막 주소 | 임대 시간 |
| ---: | --- | --- | --- |
| 10 | 10.10.10.100 | 10.10.10.199 | 24시간 |
| 30 | 10.10.30.100 | 10.10.30.199 | 4시간 |

- DHCP 서버: 10.10.20.10 (svc1, dnsmasq).
- DHCP Relay: 양쪽 Core의 Vlan10 및 Vlan30에 설정하였다.
- 기본 게이트웨이: 각 VLAN의 HSRP VIP를 배포한다.
- DNS: 별도 DNS 옵션을 배포하지 않는다.

## 물리 인터페이스 연결

### Core 간 및 Access 업링크

| 장비 | 포트 | 상대 장비 | 상대 포트 |
| --- | --- | --- | --- |
| core1 | Et0/0 | access1 | Et0/0 |
| core1 | Et0/1 | access2 | Et0/0 |
| core2 | Et0/0 | access1 | Et0/1 |
| core2 | Et0/1 | access2 | Et0/1 |
| core1 | Et0/2 | core2 | Et0/2 |
| core1 | Et1/0 | core2 | Et1/0 |

| 구분 | Core–Access 업링크 | Core 간 링크 |
| --- | --- | --- |
| 연결 방식 | 802.1Q Trunk | 802.1Q Trunk |
| Native VLAN | 998 | 998 |
| 허용 VLAN | 10, 20, 30, 99 | 10, 20, 30, 99, 100 |
| 링크 결합 | — | Po1 / LACP Active |

### 단말 연결

| 스위치 | 포트 | 연결 단말 | VLAN |
| --- | --- | --- | ---: |
| access1 | Et0/2 | pc-user eth0 | 10 |
| access1 | Et0/3 | pc-guest eth0 | 30 |
| access2 | Et0/2 | svc1 eth0 | 20 |
| access2 | Et0/3 | pc-admin eth0 | 99 |

### 라우팅 링크

| 장비 | 포트 | 상대 장비 | 상대 포트 |
| --- | --- | --- | --- |
| core1 | Et0/3 | edge | Et0/0 |
| core2 | Et0/3 | edge | Et0/1 |
| edge | Et0/2 | isp | eth0 |

양쪽 Core의 Et1/1~Et1/3은 VLAN 999에 할당하고 비활성화하였다. ISP의 추가 외부 연결은 현재 사용하지 않는다.

라우팅 및 보안 정책의 설계 근거는 [구축 가이드](../Documentation/Implementation_Guide.md)를 참조한다.

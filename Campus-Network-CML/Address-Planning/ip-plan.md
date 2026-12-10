# Address Plan (Draft)

기존 Containerlab 프로젝트의 IPv4 주소 체계를 재사용합니다. 실제 CML 노드의 인터페이스 번호와 OOB 관리망은 토폴로지 및 연결 상태 확인 후 확정합니다.

## Devices

| Hostname | Type (planned) | Role | Loopback |
|---|---|---|---|
| isp | Alpine Linux | 외부망 시뮬레이션 | 192.0.2.1/32 |
| edge | Cisco IOL | 경계 라우팅, NAT/PAT | 10.255.10.3/32 |
| core1 | Cisco IOL-L2 | L3 Core, HSRP Active, STP Root | 10.255.10.1/32 |
| core2 | Cisco IOL-L2 | L3 Core, HSRP Standby | 10.255.10.2/32 |
| access1 | Cisco IOL-L2 | L2 Access | - |
| access2 | Cisco IOL-L2 | L2 Access | - |
| svc1 | Alpine Linux | DHCP Server | - |
| pc-user | Alpine Linux | VLAN 10 | - |
| pc-guest | Alpine Linux | VLAN 30 | - |
| pc-admin | Alpine Linux | VLAN 99 | - |

## Logical Links

| A | B | Purpose |
|---|---|---|
| access1 | core1 / core2 | 802.1Q trunk |
| access2 | core1 / core2 | 802.1Q trunk |
| core1 | core2 | LACP EtherChannel (Po1), 802.1Q trunk |
| core1 | edge | L3 point-to-point |
| core2 | edge | L3 point-to-point |
| edge | isp | WAN |
| access1 | pc-user / pc-guest | VLAN 10 / 30 |
| access2 | svc1 / pc-admin | VLAN 20 / 99 |

실제 인터페이스 매핑 및 별도 관리망: TBD.

## VLAN / HSRP

| VLAN | Name | Network | VIP | core1 (110) | core2 (100) |
|---|---|---|---|---|---|
| 10 | USERS | 10.10.10.0/24 | .1 | .2 | .3 |
| 20 | SERVERS | 10.10.20.0/24 | .1 | .2 | .3 |
| 30 | GUEST | 10.10.30.0/24 | .1 | .2 | .3 |
| 99 | MGMT | 10.10.99.0/24 | .1 | .2 | .3 |

| Host | Address |
|---|---|
| svc1 | 10.10.20.10/24 |
| pc-admin | 10.10.99.10/24 |
| access1 / access2 관리 SVI | 10.10.99.4/24 / 10.10.99.5/24 |
| pc-user / pc-guest | DHCP (.100–.199) |

## Link Addressing

| Link | Address |
|---|---|
| core1 ↔ edge | core1 10.10.255.0/31, edge 10.10.255.1/31 |
| core2 ↔ edge | core2 10.10.255.2/31, edge 10.10.255.3/31 |
| core1 ↔ core2 | L2 trunk, 별도 L3 주소 없음 |
| edge ↔ isp | isp 203.0.113.0/31, edge 203.0.113.1/31 |

## Core EtherChannel

| Parameter | Value |
|---|---|
| Logical Interface | Port-channel1 |
| Protocol | LACP (IEEE 802.1AX) |
| Layer | Layer 2 |
| Switchport Mode | Trunk |
| Member Interfaces | Ethernet0/2, Ethernet1/0 |

| core1 | core2 |
|---|---|
| Ethernet0/2 | Ethernet0/2 |
| Ethernet1/0 | Ethernet1/0 |
| Port-channel1 | Port-channel1 |

## Routing & Security 

- OSPF Area 0: core1, core2, edge; VLAN SVI는 passive-interface
- Edge에서 static default route를 OSPF로 전파
- Rapid PVST+ Root Primary / Secondary와 HSRP Active / Standby 정렬
- DHCP relay: VLAN 10, 30 → 10.10.20.10
- PAT: USERS / GUEST → ISP
- SSH-MGMT: VLAN 99 및 승인된 OOB 관리 호스트만 허용 (OOB 주소 TBD)
- GUEST-ISOLATION: VLAN 10, 20, 99 접근 차단, DHCP 및 외부망 통신 허용

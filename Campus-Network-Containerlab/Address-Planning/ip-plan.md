# Address Plan (Draft)

구현하면서 값이 바뀌면 이 문서를 먼저 고칩니다.

## Devices

| Hostname | Type | Role | mgmt IP | Loopback |
|---|---|---|---|---|
| isp | FRR | 인터넷 역할 | 172.30.30.11 | 192.0.2.1/32 |
| edge | FRR | 경계 라우터, NAT/PAT | 172.30.30.12 | 10.255.10.3/32 |
| core1 | cEOS | L3 Core, VRRP Master, STP root | 172.30.30.13 | 10.255.10.1/32 |
| core2 | cEOS | L3 Core, VRRP Backup | 172.30.30.14 | 10.255.10.2/32 |
| access1 | cEOS | L2 Access | 172.30.30.15 | - |
| access2 | cEOS | L2 Access | 172.30.30.16 | - |
| svc1 | Linux | DHCP 서버 | 172.30.30.21 | - |
| pc-user | Linux | VLAN 10 단말 | 172.30.30.22 | - |
| pc-guest | Linux | VLAN 30 단말 | 172.30.30.23 | - |
| pc-admin | Linux | VLAN 99 관리 단말 | 172.30.30.24 | - |

관리망(containerlab mgmt): `172.30.30.0/24`

## Links

| # | A | B | Purpose | Network |
|---|---|---|---|---|
| 1 | access1:eth1 | core1:eth1 | trunk | vlan 10,20,30,99 |
| 2 | access1:eth2 | core2:eth1 | trunk | vlan 10,20,30,99 |
| 3 | access2:eth1 | core1:eth2 | trunk | vlan 10,20,30,99 |
| 4 | access2:eth2 | core2:eth2 | trunk | vlan 10,20,30,99 |
| 5 | core1:eth3 | core2:eth3 | trunk | vlan 10,20,30,99 |
| 6 | core1:eth4 | edge:eth1 | L3 point-to-point | 10.10.255.0/31 |
| 7 | core2:eth4 | edge:eth2 | L3 point-to-point | 10.10.255.2/31 |
| 8 | edge:eth3 | isp:eth1 | WAN | 203.0.113.0/31 |
| 9 | access1:eth3 | pc-user:eth1 | access | vlan 10 |
| 10 | access1:eth4 | pc-guest:eth1 | access | vlan 30 |
| 11 | access2:eth3 | svc1:eth1 | access | vlan 20 |
| 12 | access2:eth4 | pc-admin:eth1 | access | vlan 99 |

코어-액세스를 이중 연결하므로 **L2 루프 방지를 위해 STP가 필요합니다.**

## VLAN / VRRP

| VLAN | Name | Network | VIP | core1 (prio 110) | core2 (prio 100) |
|---|---|---|---|---|---|
| 10 | USERS | 10.10.10.0/24 | .1 | .2 | .3 |
| 20 | SERVERS | 10.10.20.0/24 | .1 | .2 | .3 |
| 30 | GUEST | 10.10.30.0/24 | .1 | .2 | .3 |
| 99 | MGMT | 10.10.99.0/24 | .1 | .2 | .3 |

| Host | Address |
|---|---|
| svc1 | 10.10.20.10 (고정) |
| pc-admin | 10.10.99.10 (고정) |
| access1 / access2 관리 SVI | 10.10.99.4 / 10.10.99.5 |
| pc-user, pc-guest | DHCP (.100~.199) |

## Link Addressing

| Link | Address |
|---|---|
| core1 ↔ edge | core1 10.10.255.0/31, edge 10.10.255.1/31 |
| core2 ↔ edge | core2 10.10.255.2/31, edge 10.10.255.3/31 |
| core1 ↔ core2 | core1 10.10.255.4/31, core2 10.10.255.5/31 |
| edge ↔ isp | isp 203.0.113.0/31, edge 203.0.113.1/31 |

## Routing

- OSPF Area 0: core1, core2, edge (사용자 VLAN SVI는 passive-interface)
- edge → isp: static default route, edge가 default를 OSPF로 전파
- STP root: core1 (primary), core2 (secondary) — VRRP Master와 일치

## Services & Security

- DHCP relay: core SVI의 `ip helper-address 10.10.20.10` (VLAN 10, 30)
- NAT/PAT: edge의 WAN 인터페이스, 내부 → isp 방향만 변환
- `SSH-MGMT`: 장비 SSH 접속은 VLAN 99에서만 허용
- `GUEST-ISOLATION`: VLAN 30은 내부 VLAN(10, 20, 99) 접근 차단, 인터넷만 허용

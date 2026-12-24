# Multi-Site Network with Containerlab

containerlab으로 구축한 본사(HQ)–지사(Branch) 기업망입니다. HQ에서는 코어 스위치 두 대로 게이트웨이를 이중화합니다.
ISP를 경유하는 사이트 간 IPsec VPN으로 지사를 연결합니다. 서비스와 보안 설정도 포함했습니다.
YAML과 config만으로 같은 랩을 재현할 수 있습니다.

> 진행 상황은 [Implementation](Documentation/Implementation.md)의 섹션별 `Status`를 참고하세요.

## Overview

**Sites:** HQ, Branch1, ISP

**Technologies:** VLAN · VRRP · OSPF · eBGP · GRE over IPsec · NAT/PAT · DHCP relay · 중앙 DNS/NTP/Syslog/TFTP · ACL · SSH 관리 · 관리 VLAN

## Lab Environment

| 항목 | 내용 |
|---|---|
| Host | RHEL (VS Code Remote SSH) |
| Tools | containerlab, Docker |
| Nodes | Arista cEOS 4.37.0F, FRRouting, 자체 서비스 이미지 |

cEOS 이미지는 라이선스 문제로 저장소에 포함하지 않습니다. 준비 방법은 [How to Run](#how-to-run)을 참고하세요.

## IP Addressing

| Site | VLAN | Network | Gateway (VRRP VIP) |
|---|--:|---|---|
| HQ | 10 (USERS) | 10.1.10.0/24 | 10.1.10.1 |
| HQ | 20 (SERVERS) | 10.1.20.0/24 | 10.1.20.1 |
| HQ | 99 (MGMT) | 10.1.99.0/24 | 10.1.99.1 |
| Branch1 | - | 10.2.10.0/24 | 10.2.10.1 |

**Infrastructure links**

| Purpose | Network |
|---|---|
| Core ↔ Edge, Core ↔ Core | 10.1.255.0/24 (/30 단위) |
| HQ – ISP | 203.0.113.0/30 |
| Branch – ISP | 198.51.100.0/30 |
| VPN Tunnel | 10.254.1.0/30 |
| Loopback | 10.255.0.0/24 |

상세 설계는 [Address-Planning/ip-plan.md](Address-Planning/ip-plan.md)를 참고하세요.

## Routing & Redundancy

- **OSPF Area 0**이 HQ 코어와 Edge 사이를 동적으로 라우팅합니다.
- **eBGP**로 각 Edge가 ISP와 연결되고, 내부 사설 대역은 ISP로 광고하지 않습니다.
- **GRE over IPsec** 터널이 ISP 구간 위에서 HQ와 Branch를 사설로 연결합니다.
- 터널 위 라우팅은 **OSPF로 먼저 구성한 뒤 BGP로 교체**합니다.
- **VRRP**가 HQ 사용자·서버·관리 VLAN의 게이트웨이를 이중화합니다.

## Services

`hq-svc1`(VLAN 20)이 DHCP, DNS, NTP, Syslog, TFTP를 중앙에서 제공합니다.
HQ와 Branch의 DHCP 요청은 relay를 통해 이 서버로 전달됩니다.

## Security

`SSH-MGMT` ACL로 장비 관리 접속을 관리 VLAN에서만 허용하고, `SERVER-PROTECTION` ACL로 서버 VLAN에서 필요한 서비스만 허용합니다.
관리 VLAN은 일반 사용자 VLAN과 분리하고, 미사용 포트는 비활성화합니다.

## NAT

각 Edge의 WAN 인터페이스에서 내부 → 인터넷 방향 트래픽만 PAT 처리합니다.
사이트 간 내부 트래픽과 VPN 트래픽은 NAT 대상에서 제외합니다.

## How to Run

```bash
# 1. cEOS 이미지 준비 (Arista 계정에서 직접 다운로드)
docker import cEOS64-lab-4.37.0F.tar.xz ceos:4.37.0F

# 2. 단계별 배포
cd Lab
sudo containerlab deploy  -t 01-lan.clab.yml
sudo containerlab destroy -t 01-lan.clab.yml
```

## Verification

```text
show ip route
show ip ospf neighbor
show vrrp brief
show ip bgp summary
show access-lists
```

검증 결과는 [Verification/](Verification/)에 텍스트로 기록합니다.

## Topology

![Topology](Topology/topology.drawio.png)

## Documentation

- [Implementation](Documentation/Implementation.md)
- [Troubleshooting & Lessons Learned](Documentation/Troubleshooting_and_Lessons_Learned.md)

## Skills Demonstrated

Arista EOS · FRRouting · containerlab · VLANs · Inter-VLAN Routing · VRRP · OSPF · eBGP · GRE · IPsec (IKEv2) ·
NAT/PAT · DHCP Relay · ACLs · SSH · DNS · NTP · Syslog · TFTP

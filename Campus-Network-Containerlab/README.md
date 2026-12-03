# Redundant Enterprise Campus Network

## Project Overview

containerlab으로 구축한 이중화 기업 캠퍼스 네트워크입니다.

collapsed core 구조를 기반으로 다음을 중점으로 설계했습니다.

- High availability
- Network segmentation
- Secure management
- Dynamic routing
- Centralized services
- Troubleshooting methodology

YAML과 config만으로 같은 랩을 재현할 수 있습니다.

> 진행 상황은 [Implementation Guide](Documentation/Implementation_Guide.md)의 `Status`를 참고하세요.

---

# Lab Environment

| 항목 | 내용 |
|---|---|
| Host | RHEL (VS Code Remote SSH) |
| Tools | containerlab, Docker |
| Nodes | Arista cEOS 4.37.0F, FRRouting, Linux 컨테이너 |

---

# Network Topology

![Topology](Topology/topology.drawio.png)

## Architecture

구성 요소는 다음과 같습니다.

- ISP 라우터 (FRR): 인터넷 역할
- Edge 라우터 (FRR): 인터넷 경계 라우팅, NAT/PAT
- Layer 3 Core 스위치 2대 (cEOS): 라우팅과 게이트웨이 이중화
- Layer 2 Access 스위치 2대 (cEOS): 사용자 연결
- 중앙 DHCP 서버 (Linux 컨테이너)

Design Features:

- Collapsed core 구조
- 코어-액세스 이중 연결
- VRRP 게이트웨이 이중화
- OSPF 동적 라우팅
- VLAN 분리

---

# Technologies Implemented

## Switching

- VLAN segmentation
- Access / Trunk ports (802.1Q)
- Spanning Tree
- 미사용 포트 비활성화

## Layer 3 Routing

- SVI 기반 Inter-VLAN routing
- Static / Default routing
- OSPF Area 0, point-to-point 링크
- VRRP first-hop redundancy

## Network Services

- DHCP server
- DHCP relay (`ip helper-address`)
- NAT/PAT

## Security

- ACL filtering
- SSH remote management
- 관리 VLAN 분리

---

# VLAN Design

| VLAN | Name | Network | Gateway (VRRP VIP) |
|---|---|---|---|
| 10 | USERS | 10.10.10.0/24 | 10.10.10.1 |
| 20 | SERVERS | 10.10.20.0/24 | 10.10.20.1 |
| 30 | GUEST | 10.10.30.0/24 | 10.10.30.1 |
| 99 | MGMT | 10.10.99.0/24 | 10.10.99.1 |

상세 설계는 [Address-Planning/ip-plan.md](Address-Planning/ip-plan.md)를 참고하세요.

---

# How to Run

```bash
# cEOS 이미지는 Arista 계정에서 직접 받아 준비합니다 (레포에 포함하지 않음)
docker import cEOS64-lab-4.37.0F.tar.xz ceos:4.37.0F

cd Lab
sudo containerlab deploy  -t campus.clab.yml
sudo containerlab destroy -t campus.clab.yml
```

---

# Verification & Testing

Layer 1~3 순서로 검증합니다. 결과는 [Verification/](Verification/)에 텍스트로 기록합니다.

Verified:

### Layer 1
- Interface status

### Layer 2
- VLAN configuration
- Trunks
- STP operation

### Layer 3
- SVI gateways
- Routing tables
- OSPF neighbors
- VRRP status

### Services
- DHCP address assignment
- NAT translations
- ACL operation
- End-to-end connectivity

Example verification commands:

```text
show vlan
show interfaces trunk
show spanning-tree
show vrrp brief
show ip ospf neighbor
show ip route
```

---

# Troubleshooting & Lessons Learned

구축 중 겪은 문제는 아래 문서에 기록합니다.

`Documentation/Troubleshooting_and_Lessons_Learned.md`

---

# Project Skills Demonstrated

- Enterprise network design
- Arista EOS / FRRouting configuration
- VLAN implementation
- Layer 2/Layer 3 switching
- Routing protocols
- High availability design
- Network security
- Infrastructure services
- Network verification and troubleshooting

---

# Future Improvements

- 방화벽 구성
- AAA 인증
- 네트워크 모니터링
- Syslog / NTP
- DHCP failover

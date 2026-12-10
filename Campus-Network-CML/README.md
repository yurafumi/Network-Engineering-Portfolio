# Enterprise Campus Network — Cisco CML

## Project Overview

Cisco Modeling Labs(CML-Free)를 이용하여 구축하는 이중화 기업 캠퍼스 네트워크입니다.

기존 [Campus-Network-Containerlab](../Campus-Network-Containerlab/) 프로젝트와 동일한 요구사항을 Cisco 환경에서 재구현하여 벤더별 설정 방식 및 가상 플랫폼의 기능 차이를 비교합니다.

**Project Status: In Progress**

## Lab Environment

| 항목 | 내용 |
|---|---|
| Platform | Cisco Modeling Labs Free |
| Router (planned) | Cisco IOL |
| Switch (planned) | Cisco IOL-L2 |
| Linux nodes | Custom Alpine Linux 3.24.4 |
| DHCP Server | dnsmasq |
| Analysis | Wireshark, tcpdump |

### Alpine Image Optimization

- 기본 RAM 할당량: 512 MiB → 128 MiB (75% 감소)
- 1 vCPU
- 추가 패키지: iproute2, curl, bind-tools, dnsmasq
- 커스텀 이미지 저장 및 부팅 확인
- 최종 역할별 부하 및 메모리 사용량은 추후 검증

OS 이미지 자체는 레포지토리에 포함하지 않습니다.

## Network Topology

Collapsed Core 구조를 기반으로 Core 및 Access 계층을 이중 연결합니다. 실제 토폴로지와 인터페이스 매핑은 [Topology/](Topology/)에 추가할 예정입니다.

## Technologies

| Technology | Containerlab | Cisco CML |
|---|---|---|
| Edge | MikroTik CHR | Cisco IOL |
| Core / Access | Arista cEOS | Cisco IOL-L2 |
| STP | MSTP | Rapid PVST+ |
| Link Aggregation | LACP EtherChannel |
| STP Protection | BPDU / Root Guard | BPDU / Root / Loop Guard |
| FHRP | VRRP | HSRP |
| Routing | OSPF | OSPF |
| DHCP | dnsmasq / relay | dnsmasq / relay |
| PAT | RouterOS src-nat | IOS NAT Overload |
| SSH access | Management ACL | VTY Access-class |
| Guest isolation | PACL | RACL 우선 검토 |

추가 검토 항목: DHCP Snooping, Dynamic ARP Inspection, uplink tracking. 세부 기능은 IOL/IOL-L2의 지원 범위와 실제 검증 결과에 따라 확정합니다.

## VLAN Design

| VLAN | Name | Network | HSRP VIP (planned) |
|---|---|---|---|
| 10 | USERS | 10.10.10.0/24 | 10.10.10.1 |
| 20 | SERVERS | 10.10.20.0/24 | 10.10.20.1 |
| 30 | GUEST | 10.10.30.0/24 | 10.10.30.1 |
| 99 | MGMT | 10.10.99.0/24 | 10.10.99.1 |

## Documentation

- [Address Plan](Address-Planning/ip-plan.md)
- [Implementation Guide](Documentation/Implementation_Guide.md)
- [Troubleshooting & Lessons Learned](Documentation/Troubleshooting_and_Lessons_Learned.md)
- [Configuration Files](Configuration_Files/)
- [Lab](Lab/)
- [Verification](Verification/)

## Project Skills

- Enterprise network design
- Cisco IOS configuration
- Multi-vendor implementation
- High availability and network security
- Linux image optimization
- Verification and troubleshooting

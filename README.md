# Network Engineering Portfolio

Cisco CML과 Containerlab에서 기업 캠퍼스 네트워크를 구축했습니다. 업링크를 끊거나 코어 스위치를 정지한 뒤 라우팅 경로와 게이트웨이 역할이 어떻게 바뀌는지 확인했습니다. 장비 설정과 패킷 캡처, 장애 분석 과정을 프로젝트별로 정리했습니다.

## Projects

| Project | Description | Status |
| --- | --- | --- |
| [Campus Network (Cisco CML)](./Campus-Network-CML/) | HSRP·OSPF 장애 전환 시험, DHCP 장애 분석, 게스트망 접근 제어 검증 | In progress |
| [Campus Network (Containerlab)](./Campus-Network-Containerlab/) | Arista cEOS, FRRouting, MikroTik CHR 연동과 관리망·실습망 경로 분리 | In progress |
| [Multi-Site Network (Containerlab)](./Multi-Site-Network-Containerlab/) | ISP를 경유하는 본사·지사 간 GRE over IPsec VPN | Planned |

## Cisco CML 캠퍼스 네트워크 구성도

![Cisco CML 구성도 — Edge 라우터와 코어 스위치 2대, 액세스 스위치 2대의 이중 연결 및 VLAN별 게이트웨이](./Campus-Network-CML/Topology/Topology.png)

core1의 업링크만 끊었을 때는 core1이 HSRP Active를 유지하고 기본 경로가 core2를 경유하도록 바뀌었습니다. core1을 정지했을 때는 core2가 HSRP Active와 STP Root 역할을 넘겨받았습니다.

[장애 전환 및 접근 제어 검증 기록](./Campus-Network-CML/Verification/CML-Verification-Results.md) · [NetBox 장비 및 IP 주소 관리](./Campus-Network-CML/NetBox/README.md)

## Technical Skills

| 분야 | 적용 기술 및 도구 |
| --- | --- |
| Switching | VLAN, 802.1Q Trunk, Inter-VLAN Routing (SVI), Rapid PVST+, MSTP, LACP |
| Routing & Redundancy | OSPF, BFD, HSRPv2, VRRP |
| Network Services | DHCP, DHCP Relay, NAT/PAT |
| Security | 게스트망 격리 ACL, 관리 VLAN, SSH 접근 제한, BPDU Guard, Root Guard, Loop Guard |
| Troubleshooting | Wireshark, tcpdump, 장비 CLI 및 로그 분석 |
| Infrastructure Management | NetBox (IPAM, DCIM) |
| Lab Environment | Cisco CML-Free 2.11, Containerlab, Docker, RHEL 9 |
| Network OS & Software | Cisco IOS, Arista cEOS, MikroTik RouterOS (CHR), FRRouting |

## 향후 구현 계획 — 본사·지사 간 VPN

기본 장비 설정을 진행 중입니다. 이후 다음 순서로 본사와 지사를 연결하고 장애 복구를 시험할 계획입니다.

1. 본사와 지사의 Edge 라우터를 ISP와 eBGP로 연결하고 경로 필터링을 적용합니다.
2. IKEv2로 IPsec을 구성하고 GRE 터널을 통해 본사와 지사 간 통신을 확인합니다.
3. 터널에서 OSPF와 eBGP를 차례로 구성해 장애 복구 시간을 비교합니다.

DNS, NTP, Syslog, TFTP 등 중앙 서비스 구성 계획은 [단계별 구현 및 검증 목록](./Multi-Site-Network-Containerlab/Documentation/Implementation.md)에 정리했습니다.

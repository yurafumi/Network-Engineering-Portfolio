# 기업 캠퍼스 네트워크 구축 — Cisco CML

## 프로젝트 개요

Cisco Modeling Labs(CML)에서 기업 캠퍼스 네트워크를 구축하고 게이트웨이와 업링크를 이중화했다. VLAN으로 네트워크를 분리하고 동적 라우팅, DHCP, PAT, 접근 제어를 구현했다. 장비 CLI와 Wireshark로 주요 기능을 검증했다.

기존 [Containerlab 프로젝트](../Campus-Network-Containerlab/)와 같은 요구사항을 Cisco 환경에서 구현했다. 두 프로젝트에서 벤더별 설정과 가상 실습 환경이 어떻게 다른지 비교했다.

- 구축 상태: 주요 기능 구축 및 검증 완료
- 검증 기간: 2026-12-22 ~ 2026-12-23
- 일부 보안 기능 및 정량적 장애 전환 검증은 미완료

## 네트워크 구성도

![캠퍼스 네트워크 구성도](Topology/Topology.png)

Collapsed Core 구조에서 Core와 Access 계층을 이중으로 연결했다.

## 실습 환경

| 구분 | 구성 |
| --- | --- |
| 실습 플랫폼 | Cisco Modeling Labs Free |
| 경계 라우터 | Cisco IOL |
| Core / Access 스위치 | Cisco IOL-L2 |
| 서버 및 단말 | Alpine Linux 3.24.4 |
| DHCP 서버 | dnsmasq |
| 패킷 분석 | Wireshark, tcpdump |

## 주요 구축 내용

| 구분 | 적용 기술 |
| --- | --- |
| 네트워크 분리 | VLAN, 802.1Q Trunk |
| L2 이중화 | Rapid PVST+, LACP EtherChannel |
| L2 보호 | PortFast, BPDU Guard, Root Guard, Loop Guard |
| 게이트웨이 이중화 | HSRPv2 |
| 동적 라우팅 | OSPF, BFD |
| 네트워크 서비스 | DHCP, DHCP Relay, PAT |
| 접근 제어 | Guest Isolation ACL, 관리 단말 SSH 제한 |

## 설계 판단

- **계층 구조:** 소규모 캠퍼스 환경에 적합한 Collapsed Core를 선택하여 라우팅과 게이트웨이 이중화 기능을 Core 계층에서 수행하도록 구성하였다.
- **L2/L3 이중화:** 정상 상태에서 STP Root Bridge와 HSRP Active를 Core1으로 일치시켜 불필요한 코어 간 우회 경로를 줄였다.
- **업링크 장애 대응:** Object Tracking의 실습 환경 제약으로 Core1의 Edge 방향 업링크 장애 시 OSPF와 BFD를 이용해 Core2 경유 경로로 전환하도록 설계하였다.
- **망 분리:** 사용자, 서버, 게스트, 관리 네트워크를 VLAN으로 분리하고 접근 정책을 적용하였다.

## 벤더별 구현 비교

| 기술 | Containerlab | Cisco CML |
| --- | --- | --- |
| 경계 라우터 | MikroTik CHR | Cisco IOL |
| 스위치 | Arista cEOS | Cisco IOL-L2 |
| STP | MSTP | Rapid PVST+ |
| 게이트웨이 이중화 | VRRP | HSRP |
| 라우팅 | OSPF | OSPF / BFD |
| PAT | RouterOS src-nat | IOS NAT Overload |
| Guest 접근 제어 | 포트 ACL | SVI ACL |

동일한 요구사항의 구현 방식 비교이며, 동일 조건에서의 정량적 성능 비교는 수행하지 않았다.

## 검증 결과 요약

| 검증 항목 | 결과 |
| --- | --- |
| VLAN, Trunk, STP, LACP | 통과 |
| HSRP 및 OSPF/BFD의 역할·경로 전환과 복귀 | 통과 |
| DHCP 주소 할당 및 Relay | 통과 |
| VLAN 간 통신, PAT, Guest 접근 제어 | 주요 기능 통과 |
| 관리 단말 SSH | Core1 허용·거부 대조 통과 |
| 설정 유지 | Core1 재기동 확인, 전체 랩 미검증 |
| DHCP Snooping | 동적 바인딩 생성 실패 |
| DAI, IP Source Guard | 적용 보류 |

DHCP 패킷 반복 현상의 원인은 확정하지 않았다. 장애 전환 시간과 단말의 연속 통신 손실은 측정하지 않았으며, 전체 랩 재기동 시험은 수행하지 않았다. 외부망 시험은 실제 인터넷이 아닌 랩 내부의 ISP Loopback을 대상으로 진행하였다.

## 프로젝트 문서

| 문서 | 내용 |
| --- | --- |
| [IP 주소 설계](Address-Planning/ip-plan.md) | VLAN, IP 주소, DHCP 범위 및 인터페이스 연결 |
| [NetBox 자산 및 IP 주소 관리](NetBox/README.md) | 장비와 포트 연결, VLAN, IP 주소, HSRP 그룹 등록 내역 |
| [구축 가이드](Documentation/Implementation_Guide.md) | 구축 절차 및 설계 판단 |
| [검증 결과](Verification/CML-Verification-Results.md) | 기능 시험, CLI 출력 및 패킷 캡처 |
| [장애 분석 및 배운 점](Documentation/Troubleshooting_and_Lessons_Learned.md) | 장애 현상, 조치와 결과 |
| [설정 파일](Configuration_Files/) | 장비 및 서버 설정 |
| [CML 실습 파일](Lab/) | 실습 환경 재현 |

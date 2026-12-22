# Implementation Guide

기존 Containerlab 기반 Enterprise Campus Network를 Cisco CML 환경에서 재구현합니다. 단계별로 구성과 검증을 진행하며, 플랫폼 제약은 별도로 기록합니다.

## 0. Lab Environment Preparation

- [x] CML-Free 환경 준비
- [x] Alpine 기본 이미지 분석
- [x] RAM 128 MiB 최적화
- [x] 필수 네트워크 패키지 설치
- [x] 불필요한 서비스 정리
- [x] Custom Alpine Image 저장 및 부팅 확인
- [x] 노드 배치 및 링크 연결
- [x] 전체 노드 동시 구동 및 라이선스 분류 확인
- [x] 실제 인터페이스 매핑 및 관리망 문서화

## 1. Basic Device Configuration

- [x] 호스트네임 지정
- [x] 관리 계정 설정
- [x] SSH 원격 관리 설정
- [x] 로그인 배너 설정
- [x] 설정 저장

## 2. Layer 2 Configuration

- [x] VLAN 생성 (10 USERS, 20 SERVERS, 30 GUEST, 99 MGMT)
- [x] Access 포트 지정
- [x] 802.1Q Trunk 구성
- [x] Core Interconnect LACP EtherChannel 구성
- [x] Rapid PVST+ 및 Root Primary / Secondary 설정
- [x] PortFast / BPDU Guard
- [x] Root Guard / Loop Guard
- [x] DTP 비활성화
- [x] Native VLAN 998
- [x] Parking VLAN 999
- [x] 미사용 포트 비활성화

## 3. Layer 3 Configuration

- [x] Core SVI 및 Inter-VLAN Routing
- [x] Core ↔ Edge L3 링크
- [x] Loopback 구성
- [x] Access Switch 관리 SVI

## 4. Gateway Redundancy

- [x] VLAN별 HSRP 그룹 (VIP .1)
- [x] Active / Standby Priority (110 / 100)
- [x] Preemption
- [ ] Uplink Tracking 지원 확인 및 구성 -> IOL object track 미지원으로 uplink 장애 대응은 ospf cost와 bfd 로 대응하기로 변경
- [ ] HSRP Failover 검증

## 5. Dynamic Routing

- [x] OSPF Area 0
- [x] Point-to-point 링크
- [x] Passive Interface
- [x] Edge Default Route 전파
- [x] BFD Support Verification
- [x] BFD and OSPF Integration on Routed Interfaces
- [x] BFD and OSPF Integration on Transit SVI
- [ ] BFD Failure Detection Test
- [ ] OSPF Reconvergence Time Measurement
- [ ] OSPF Neighbor 및 Routing Table 검증

## 6. Network Services

- [x] dnsmasq DHCP Server
- [x] VLAN 10, 30 DHCP Pool
- [x] DHCP Relay
- [x] DHCP 주소 할당 검증

## 7. Internet Connectivity

- [x] Edge ↔ ISP WAN 링크
- [x] ISP Loopback 및 Edge Default Route
- [x] NAT Inside / Outside
- [x] NAT Overload
- [x] PAT 변환 검증

## 8. Security Configuration

- [x] SSH-MGMT VTY ACL
- [x] GUEST-ISOLATION ACL (RACL 지원 우선 확인)
- [x] 관리 VLAN 분리
- [x] 불필요한 서비스 비활성화
- [x] DHCP Snooping 지원 확인 및 구성
- [ ] Dynamic ARP Inspection 지원 확인 및 구성
- [ ] IP Source Guard 지원 확인 및 구성

## 9. Verification

- [ ] Interface Status
- [ ] VLAN / Trunk
- [ ] Rapid PVST+ Operation
- [ ] Inter-VLAN Routing
- [ ] HSRP Failover
- [ ] OSPF Adjacency / Route Recovery
- [ ] DHCP Assignment
- [ ] NAT Translation
- [ ] ACL Operation
- [ ] End-to-End Connectivity
- [ ] Configuration Persistence
- [ ] Multi-Vendor Implementation Comparison

## Implementation Strategy

각 단계의 실제 동작을 확인한 후 완료 처리합니다. 기능 미지원 시 대안 및 근거를 [Troubleshooting & Lessons Learned](Troubleshooting_and_Lessons_Learned.md)에 기록합니다. 검증 결과는 [Verification/](../Verification/)에 정리합니다.

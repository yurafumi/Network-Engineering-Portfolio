# Implementation Guide

## Overview

이 문서는 Redundant Enterprise Campus Network를 구축한 과정을 정리합니다.
기본 설정에서 시작해 스위칭, 라우팅, 네트워크 서비스, 보안, 검증 순서로 계층적으로 진행합니다.

---

# Implementation Order

1. Basic device configuration
2. Layer 2 switching
3. Layer 3 switching
4. Gateway redundancy (VRRP)
5. Dynamic routing (OSPF)
6. Network services (DHCP)
7. Internet connectivity
8. Network security
9. Verification and failover testing

---

# Implementation Strategy

한 번에 한 계층씩 구성하고, 각 단계를 검증한 뒤 다음 단계로 넘어갑니다.
문제가 생기면 [Troubleshooting & Lessons Learned](Troubleshooting_and_Lessons_Learned.md)에 바로 기록합니다.

# 1. Basic Device Configuration

- [x] 호스트네임 지정
- [x] 관리 계정 설정
- [x] SSH 원격 관리 설정
- [x] 로그인 배너 설정
- [x] 설정 저장

---

# 2. Layer 2 Configuration

- [x] VLAN 생성 (10 USERS, 20 SERVERS, 30 GUEST, 99 MGMT)
- [x] Access 포트 지정
- [x] 802.1Q Trunk 구성 (Access ↔ Core)
- [x] Spanning Tree 구성
- [x] 미사용 포트 비활성화
- [x] L2 보호 기능

---

# 3. Layer 3 Configuration

- [x] 코어 SVI 구성
- [x] 코어 ↔ Edge, 코어 ↔ 코어 라우티드 링크 구성
- [x] Loopback 구성
- [x] 관리 SVI 구성 (Access 스위치)


---

# 4. Gateway Redundancy

- [x] VLAN별 VRRP 그룹 구성 (VIP .1)
- [x] Master/Backup priority 지정 (110 / 100)
- [x] Preemption 설정
- [x] 코어 장애 시 Master 전환 확인 (간단한 failover 테스트 확인)

한쪽 코어가 장애여도 게이트웨이가 유지됩니다.

---

# 5. Dynamic Routing

- [x] OSPF Area 0 구성
- [x] point-to-point 링크 지정
- [x] 사용자 VLAN SVI를 passive-interface로 지정
- [x] Edge에서 default route 전파

---

# 6. Network Services

- [x] DHCP 서버 구성 (dnsmasq)
- [x] VLAN 10, 30 DHCP 풀 구성
- [x] 코어 SVI에 DHCP relay 구성


---

# 7. Internet Connectivity

- [x] Edge ↔ ISP WAN 링크 구성
- [x] Edge default route 구성
- [x] Edge PAT 구성
- [x] ISP loopback(192.0.2.1)으로 변환 확인

---

# 8. Security Configuration

- [x] `SSH-MGMT` ACL로 관리 VLAN에서만 장비 접속 허용
- [x] `GUEST-ISOLATION` ACL로 게스트 VLAN의 내부 접근 차단 - cEOS-lab의 기능 제한으로 port단위 ACL 적용
- [x] 관리 VLAN 분리 
- [x] 불필요한 서비스 비활성화 - cEOS 서비스는 향후 확장을 위해 유지



---

# 9. Verification

각 기술을 구현할 때마다 개별 검증을 하고, 마지막에 종단 간 테스트와 장애 테스트를 진행합니다.
출력은 [Verification/](../Verification/)에 기록합니다.

- [x] 인터페이스 상태
- [x] VLAN / Trunk
- [x] STP 동작
- [x] Inter-VLAN routing
- [x] VRRP failover
- [x] OSPF 인접 관계와 경로
- [x] DHCP 주소 할당
- [x] NAT 변환
- [x] ACL 동작
- [x] End-to-end 연결

---


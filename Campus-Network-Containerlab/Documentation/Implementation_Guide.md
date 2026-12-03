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

# 1. Basic Device Configuration

모든 장비에 일관된 기본 설정을 먼저 적용합니다.

Tasks completed:

- [x] 호스트네임 지정
- [x] 관리 계정 설정
- [x] SSH 원격 관리 설정
- [x] 로그인 배너 설정
- [x] 설정 저장

Purpose:

일관된 기준 설정은 관리를 단순하게 하고, 서비스 구성 전에 관리 접근을 보호합니다.

---

# 2. Layer 2 Configuration
액세스 계층에서 VLAN을 분리하고 단말을 연결합니다.

Tasks completed:

- [x] VLAN 생성 (10 USERS, 20 SERVERS, 30 GUEST, 99 MGMT)
- [x] Access 포트 지정
- [x] 802.1Q Trunk 구성 (Access ↔ Core)
- [x] Spanning Tree 구성
- [x] 미사용 포트 비활성화
- [x] L2 보호 기능

Purpose:

#### Design Decision – Root Bridge Priority
MSTP Root Bridge는 priority 값을 직접 지정하는 대신 `root primary / secondary` 명령을 사용했다.직접 priority 값(4096*)을 설정할 수도 있지만, `root primary / secondary`를 사용하면 설정만 보고도 각 코어의 역할을 바로 파악할 수 있어 유지보수성과 설정 가독성이 더 좋다고 판단했다.

#### Unused Port Handling
실제 물리 스위치에서는 사용하지 않는 액세스 포트를 administratively shutdown 하는 것이 일반적인 보안 설정이다. containerlab 환경에서는 topology에 정의된 링크에 필요한 cEOS 인터페이스만 생성되므로 별도의 미사용 포트가 존재하지 않았다. 따라서 해당 항목은 환경 특성상 별도 설정 없이 처리하였다.

#### PortFast는 단말 포트 / BPDU Guard는 global default
#### Core->Access 방향 Root Guard 개별 지정
#### VLAN 분리는 트래픽을 구분하고, STP는 L2 루프를 막는다.

---

# 3. Layer 3 Configuration

코어에서 VLAN 간 라우팅을 처리합니다.

Tasks completed:

- [x] 코어 SVI 구성
- [x] 코어 ↔ Edge, 코어 ↔ 코어 라우티드 링크 구성
- [x] Loopback 구성
- [x] 관리 SVI 구성 (Access 스위치)

Purpose:
Inter-VLAN routing

---

# 4. Gateway Redundancy

Status: Planned

코어 스위치 두 대로 VLAN 게이트웨이를 이중화합니다.

Tasks completed:

- [ ] VLAN별 VRRP 그룹 구성 (VIP .1)
- [ ] Master/Backup priority 지정 (110 / 100)
- [ ] Preemption 설정
- [ ] 코어 장애 시 Master 전환 확인

Purpose:

한쪽 코어가 장애여도 단말의 게이트웨이가 유지됩니다.

---

# 5. Dynamic Routing

Status: Planned

코어와 Edge 사이를 OSPF로 연결합니다.

Tasks completed:

- [ ] OSPF Area 0 구성
- [ ] point-to-point 링크 지정
- [ ] 사용자 VLAN SVI를 passive-interface로 지정
- [ ] Edge에서 default route 전파

Purpose:

경로를 자동으로 학습하고 링크 장애 시 우회 경로로 전환합니다.

---

# 6. Network Services

Status: Planned

중앙 서버에서 주소를 배포합니다.

Tasks completed:

- [ ] DHCP 서버 구성 (dnsmasq)
- [ ] VLAN 10, 30 DHCP 풀 구성
- [ ] 코어 SVI에 DHCP relay 구성

Purpose:

서버를 한 곳에 두고 relay로 여러 VLAN에 서비스합니다.

---

# 7. Internet Connectivity

Status: Planned

Edge에서 인터넷 방향 통신을 제공합니다.

Tasks completed:

- [ ] Edge ↔ ISP WAN 링크 구성
- [ ] Edge default route 구성
- [ ] Edge PAT 구성
- [ ] ISP 시험 대상(192.0.2.1)으로 변환 확인

Purpose:

사설 주소를 WAN 주소로 변환해 내부 단말이 외부와 통신할 수 있게 합니다.

---

# 8. Security Configuration

Status: Planned

관리 접근과 VLAN 간 접근을 제한합니다.

Tasks completed:

- [ ] `SSH-MGMT` ACL로 관리 VLAN에서만 장비 접속 허용
- [ ] `GUEST-ISOLATION` ACL로 게스트 VLAN의 내부 접근 차단
- [ ] 관리 VLAN 분리
- [ ] 불필요한 서비스 비활성화

Purpose:

관리 접근을 최소화하고 게스트 트래픽을 내부망과 분리합니다.

---

# 9. Verification

Status: Planned

각 기술을 구현할 때마다 개별 검증을 하고, 마지막에 종단 간 테스트와 장애 테스트를 진행합니다.
출력은 [Verification/](../Verification/)에 기록합니다.

Verified:

- [ ] 인터페이스 상태
- [ ] VLAN / Trunk
- [ ] STP 동작
- [ ] Inter-VLAN routing
- [ ] VRRP failover
- [ ] OSPF 인접 관계와 경로
- [ ] DHCP 주소 할당
- [ ] NAT 변환
- [ ] ACL 동작
- [ ] End-to-end 연결

---

# Implementation Strategy

한 번에 한 계층씩 구성하고, 각 단계를 검증한 뒤 다음 단계로 넘어갑니다.
문제가 생기면 [Troubleshooting & Lessons Learned](Troubleshooting_and_Lessons_Learned.md)에 바로 기록합니다.

# Network Infrastructure Project

## Overview

HQ와 Branch를 ISP 경유 IPsec VPN으로 연결하는 기업망을 구축합니다. 기술을 하나씩 구성하고 검증한 뒤
종단 간 테스트와 장애 테스트를 진행합니다.

구현 상태는 섹션별 `Status`로 표시하고, 완료한 항목은 체크합니다.

---

## 1. Basic Device Configuration

Status: In progress

모든 장비에 일관된 기본 설정을 먼저 적용합니다.

### Tasks Completed

- [ ] 호스트네임 지정
- [ ] 관리 계정과 SSH 설정
- [ ] 로그인 배너 설정
- [ ] 설정 저장 (startup-config)

---

## 2. Layer 2 Configuration

Status: Planned

HQ 접근 계층에서 VLAN을 분리하고 단말을 연결합니다.

### Tasks Completed

- [ ] VLAN 생성 (10 USERS, 20 SERVERS, 99 MGMT)
- [ ] Access 포트 지정
- [ ] 802.1Q Trunk 구성 (Access SW ↔ Core 1, 2)
- [ ] 미사용 포트 비활성화
- [ ] cEOS에서 지원하는 L2 보호 기능 확인 및 적용 (미지원 항목은 사유 기록)

---

## 3. Layer 3 and HQ Routing

Status: Planned

HQ 코어에서 VLAN 간 라우팅을 처리하고 Edge까지 경로를 구성합니다.

### Tasks Completed

- [ ] 코어 스위치 SVI 구성
- [ ] 코어 ↔ Edge, 코어 ↔ 코어 라우티드 링크 구성
- [ ] Loopback 구성
- [ ] OSPF Area 0 구성
- [ ] 사용자 VLAN SVI를 passive-interface로 지정
- [ ] Branch LAN 구성

---

## 4. Gateway Redundancy

Status: Planned

HQ 코어 스위치 두 대로 VLAN 게이트웨이를 이중화합니다.

### Tasks Completed

- [ ] VLAN별 VRRP 그룹 구성 (VIP .1)
- [ ] Master/Backup priority 지정 (110 / 100)
- [ ] Preemption 설정
- [ ] 코어 장애 시 Master 전환 확인

---

## 5. WAN Connectivity

Status: Planned

각 사이트를 ISP에 연결하고 BGP로 경로를 교환합니다.

### Tasks Completed

- [ ] ISP와 WAN 링크 IP 구성
- [ ] Edge ↔ ISP eBGP 구성
- [ ] ISP에서 default route 광고
- [ ] prefix-list / route-map으로 내부 사설 대역 광고 차단
- [ ] VPN 구성 전 HQ ↔ Branch 통신 불가 확인 (기준선)

---

## 6. VPN Tunnel Overlay

Status: Planned

ISP 구간 위에 암호화된 사이트 간 터널을 구성합니다.

### Tasks Completed

- [ ] strongSwan 포함 Edge 이미지 빌드 (Dockerfile)
- [ ] IKEv2 / IPsec 구성
- [ ] GRE 터널 구성 (10.254.1.0/30)
- [ ] 터널 MTU, MSS 조정
- [ ] IPsec SA와 터널 도달성 확인
- [ ] ISP 구간에서 ESP 패킷 캡처

---

## 7. Dynamic Routing over the Tunnel

Status: Planned

터널 위에서 HQ와 Branch의 내부 경로를 교환합니다.

### Tasks Completed

- [ ] Phase A: OSPF 구성 (터널과 Branch를 area 1, hq-edge를 ABR로)
- [ ] OSPF 인접 관계와 경로 확인
- [ ] Phase B: OSPF를 eBGP로 교체
- [ ] BGP 경로 필터링과 OSPF 재배포
- [ ] 장애 시 복구 시간 비교 (OSPF vs BGP)

---

## 8. Network Services

Status: Planned

중앙 서버에서 기본 네트워크 서비스를 제공합니다.

### Tasks Completed

- [ ] 서비스 서버 이미지 빌드 (Dockerfile)
- [ ] DHCP 구성 (HQ, Branch)
- [ ] DHCP relay 구성 (Branch는 터널 경유)
- [ ] DNS 구성
- [ ] NTP 구성
- [ ] Syslog 수집 구성
- [ ] TFTP로 장비 config 백업

---

## 9. NAT/PAT

Status: Planned

내부 사설 주소를 Edge의 WAN 주소로 변환해 인터넷 방향 통신을 제공합니다.

### Tasks Completed

- [ ] 각 Edge에서 PAT 구성
- [ ] 사이트 간 / VPN 트래픽 NAT 제외
- [ ] ISP 시험 대상(192.0.2.1)으로 변환 확인

---

## 10. Security Configuration

Status: Planned

관리 접근과 서버 접근을 제한합니다.

### Tasks Completed

- [ ] `SSH-MGMT` ACL로 관리 VLAN에서만 장비 접속 허용
- [ ] `SERVER-PROTECTION` ACL로 서버 접근 제한
- [ ] 관리 VLAN 분리
- [ ] 불필요한 서비스 비활성화

---

## 11. Verification and Testing

각 기술을 구현할 때마다 개별 검증을 하고, 마지막에 종단 간 테스트와 장애 테스트를 진행합니다.
출력은 [Verification/](../Verification/)에 기록합니다.

### Verified

- [ ] 인터페이스 상태
- [ ] VLAN / Trunk
- [ ] Inter-VLAN Routing
- [ ] VRRP failover
- [ ] OSPF 인접 관계
- [ ] eBGP 세션과 경로 필터링
- [ ] IPsec SA, 터널 도달성
- [ ] DHCP, DNS, NTP, Syslog, TFTP
- [ ] NAT 변환
- [ ] ACL 동작
- [ ] HQ ↔ Branch 종단 간 연결

---

## Network Technologies

| Area | Technologies |
| ---- | ------------ |
| Device Management | SSH |
| Layer 2 | VLANs, 802.1Q |
| Redundancy | VRRP |
| Layer 3 | SVIs, Routed Links |
| WAN | eBGP |
| Overlay | GRE over IPsec |
| Dynamic Routing | OSPF, BGP |
| Network Services | DHCP, DNS, NTP, Syslog, TFTP |
| Internet Access | NAT/PAT |
| Security | ACLs, SSH, 관리 VLAN |
| Testing | Connectivity, Routing, Failover, Services |

## Project Outcome

(프로젝트 완료 후 작성)

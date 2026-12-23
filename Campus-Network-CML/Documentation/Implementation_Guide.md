# 구축 가이드

Cisco CML 환경에서 네트워크를 구축한 순서와 구성 이유를 정리하였다. 장비별 전체 명령어는 [설정 파일](../Configuration_Files/)에, 주소 및 포트 정보는 [IP 주소 설계](../Address-Planning/ip-plan.md)에 기록하였다. 실제 동작 여부는 [검증 결과](../Verification/CML-Verification-Results.md)에서 관리한다.

## 01. 실습 환경 구성

- [x] CML-Free 환경 준비 및 노드 배치
- [x] Alpine 기본 이미지 확인, RAM 할당량 512 MiB → 128 MiB 조정
- [x] 필수 패키지(iproute2, curl, bind-tools, dnsmasq) 설치 및 불필요한 서비스 정리
- [x] 커스텀 이미지 저장 및 부팅 확인
- [x] 전체 노드 동시 구동 및 라이선스 분류 확인
- [x] 토폴로지 및 인터페이스 연결 문서화

여러 Linux 단말을 함께 구동하기 위해 메모리 할당량을 줄였다. 최적화 과정은 [장애 분석 및 배운 점](Troubleshooting_and_Lessons_Learned.md)을 참조한다.

## 02. 장비 기본 설정 및 관리 접속

- [x] 호스트 이름과 관리 계정 설정
- [x] SSH 전용 원격 관리, 로그인 배너 설정
- [x] 장비 설정 저장

관리 접속에는 별도 관리 VLAN을 사용하며, 허용된 관리 단말에서만 SSH에 접근하도록 제한하였다.

## 03. VLAN 및 Trunk 구성

- [x] VLAN 10, 20, 30, 99 및 코어 간 Transit VLAN 100 생성
- [x] 단말 연결 포트의 Access VLAN 지정
- [x] 업링크의 802.1Q Trunk 및 허용 VLAN 설정
- [x] DTP 비활성화
- [x] Native VLAN 998 설정
- [x] 미사용 포트 VLAN 999 할당 및 Shutdown

사용자, 서버, 게스트, 관리 트래픽을 분리하였다. VLAN 100은 두 Core 사이의 라우팅 전용으로 사용하므로 Access 업링크에는 전달하지 않는다. Native VLAN과 미사용 포트용 VLAN을 서로 분리하여 운영한다.

## 04. STP 및 EtherChannel 구성

- [x] Core 간 두 물리 링크를 LACP EtherChannel(Po1)로 구성
- [x] Rapid PVST+ 및 주요 VLAN의 Root Primary / Secondary 설정
- [x] PortFast, BPDU Guard, Root Guard, Loop Guard 적용

LACP EtherChannel은 복수의 물리 링크를 하나의 논리 링크로 구성하여 대역폭을 활용하고 링크 이중화를 제공한다. STP는 Po1을 하나의 링크로 취급한다.

| 보호 기능 | 적용 목적 |
| --- | --- |
| PortFast | 단말 연결 포트가 빠르게 전달 상태로 전환되도록 설정 |
| BPDU Guard | 단말 포트에서 BPDU 수신 시 비정상적인 스위치 연결 차단 |
| Root Guard | Access 방향 포트에서 Superior BPDU 수신 시 Root Bridge 변경 방지 |
| Loop Guard | BPDU 수신이 끊겼을 때 Root/Alternate 포트가 잘못 전달 상태로 전환되는 것을 방지 |

## 05. SVI 및 HSRP 구성

- [x] Core SVI 및 VLAN 간 라우팅 구성
- [x] Access 스위치 관리 SVI 구성
- [x] HSRPv2 그룹 및 각 VLAN의 가상 IP 설정
- [x] Core1 Priority 110, Core2 Priority 100 설정
- [x] 양단 Preempt 활성화

Core1을 정상 상태의 HSRP Active 및 STP Root로 사용한다. Core1 장애 시 Core2가 게이트웨이 역할을 인수하도록 구성하였다. Core 간 라우팅용 VLAN 100에는 HSRP를 사용하지 않는다.

Object Tracking은 실습 환경의 지원 제약으로 적용하지 않았다. Core1–Edge 링크 장애는 OSPF/BFD를 이용한 경로 전환으로 대응하도록 설계하였다.

## 06. OSPF 및 BFD 구성

- [x] Core–Edge 라우팅 포트와 Loopback 구성
- [x] Core 간 Transit SVI(VLAN 100) 구성
- [x] OSPF Area 0 및 Point-to-Point 설정
- [x] 서비스 VLAN SVI와 Loopback의 Passive Interface 설정
- [x] Edge 정적 기본 경로의 OSPF 전파
- [x] Core–Edge 및 Core 간 OSPF/BFD 연동

라우터 간 Point-to-Point 링크에는 /31 주소를 사용하여 두 장비에 필요한 주소만 할당하였다. 직접 연결된 라우팅 링크에서 OSPF 이웃을 형성하며, 단말망은 Passive Interface로 설정하여 불필요한 OSPF Hello 송신을 방지하였다.

두 Core는 정상 상태에서 각자 Edge로 직접 연결된 경로를 사용한다. 직결 업링크의 장애를 BFD로 감지하면 OSPF 경로를 다시 계산해 상대 Core를 경유하도록 구성하였다. 실제 장애 감지 시간은 측정하지 않았다.

## 07. DHCP 서비스 구성

- [x] SVC1에 dnsmasq DHCP 서버 구성
- [x] VLAN 10 및 30의 주소 할당 범위 설정
- [x] 두 Core의 해당 SVI에 DHCP Relay 설정

DHCP 서버를 서버 VLAN에 배치하여 주소 할당을 중앙 관리하였다. 두 Core에서 DHCP Relay를 수행하도록 설정해 한쪽 Core의 장애 상황도 고려하였다. 각 DHCP 범위에 해당 VLAN의 HSRP 가상 IP를 기본 게이트웨이로 전달하도록 설정하였다.

## 08. 외부망 통신 및 PAT 구성

- [x] Edge–ISP 링크 및 ISP Loopback 구성
- [x] Edge의 정적 기본 경로 설정
- [x] NAT Inside / Outside 인터페이스 지정
- [x] NAT-INSIDE ACL 및 NAT Overload 구성

Users와 Guest VLAN만 PAT 대상으로 지정하여 하나의 외부 IP 주소를 공유하도록 구성하였다. 서버 VLAN과 관리 VLAN은 PAT 대상에 포함하지 않았다. NAT 대상 선택 ACL과 트래픽 접근 제어 ACL은 역할이 다른 설정이다.

외부 통신 시험의 목적지는 랩 내부 ISP Loopback이다.

## 09. 네트워크 보안 구성

- [x] 관리 단말 SSH 제한 및 불필요한 서비스 비활성화
- [x] Core의 Guest VLAN SVI에 GUEST-ISOLATION ACL 적용
- [x] DHCP Snooping 설정

Guest VLAN은 필요한 DHCP 통신을 예외로 허용한 후 내부망 접근을 차단하고 외부망 통신을 허용하도록 구성하였다. SSH는 승인된 관리 단말만 허용한다.

DHCP Snooping은 Access1의 클라이언트 VLAN에서 활성화하고 Core 방향 업링크는 Trusted, 단말 포트는 Untrusted로 설정하였다. 그러나 실제 동적 바인딩이 생성되지 않아 기능 검증에 실패하였다.

- [ ] DAI 적용 — 보류
- [ ] IP Source Guard 적용 — 보류

바인딩 테이블의 정상 동작을 확인하지 못했으므로 이를 사용하는 보안 기능은 적용을 보류하였다. 장애 분석은 [장애 분석 및 배운 점](Troubleshooting_and_Lessons_Learned.md)을 참조한다.

## 검증 및 완료 범위

체크박스는 구성 작업의 수행 여부를 나타낸다. 설정을 적용한 것과 실제 기능이 검증된 것은 구분한다. 기능별 판정과 미완료 시험은 [검증 결과](../Verification/CML-Verification-Results.md)에 기록하였다.

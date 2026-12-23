# 검증 결과 — Cisco CML v2

- 검증 기간: 2026-12-22 ~ 2026-12-23
- 검증 방법: 장비 CLI 조회, 단말 통신 시험, Wireshark 패킷 캡처
- 검증 환경: [실습 구성](../README.md), [IP 주소 설계](../Address-Planning/ip-plan.md)

## 검증 현황

| 시험 | 검증 내용 | 결과 |
| --- | --- | --- |
| 01 | VLAN, Trunk, STP, LACP, HSRP, OSPF/BFD 정상 상태 | 통과 |
| 02 | DHCP 주소 할당 및 Relay | 통과 |
| 03 | VLAN 간 통신 및 PAT | 주요 기능 통과 |
| 04 | 게스트 격리 및 SSH 접근 정책 | 주요 기능 통과 |
| 05 | OSPF/BFD 장애 전환 및 복구 | 경로 전환·복귀 통과 |
| 06 | Core1 정지 시 Core2 역할 인수 | 역할 전환·복귀 통과 |
| 07 | DHCP Snooping 및 후속 보안 기능 | 바인딩 실패 / 적용 보류 |
| 08 | 설정 유지 | Core1 재기동 확인, 전체 랩 미검증 |

통과는 아래에 명시한 실제 시험 범위를 의미한다. DHCP 패킷 반복의 원인, 장애 전환 시간과 단말 통신 손실 등은 별도로 확인하지 못하였다.

## 01. 정상 상태 검증

### 01-A ~ 01-C. OSPF 및 BFD 이웃 확인

**확인 방법:** 두 Core와 Edge에서 show ip ospf neighbor, show bfd neighbors, show ip route 0.0.0.0을 조회하였다.

| 장비 | 연결 대상 | OSPF 이웃 주소 | OSPF | BFD |
| --- | --- | --- | --- | --- |
| Core1 | Edge | 10.10.255.1 | FULL | Up |
| Core1 | Core2 | 10.10.255.5 | FULL | Up |
| Core2 | Edge | 10.10.255.3 | FULL | Up |
| Core2 | Core1 | 10.10.255.4 | FULL | Up |
| Edge | Core1 | 10.10.255.0 | FULL | Up |
| Edge | Core2 | 10.10.255.2 | FULL | Up |

| 장비 | 기본 경로의 다음 홉 | 인터페이스 |
| --- | --- | --- |
| Core1 | 10.10.255.1 | Et0/3 |
| Core2 | 10.10.255.3 | Et0/3 |
| Edge | 203.0.113.0 | Et0/2 |

두 Core는 각각 Edge 직결 경로를 사용하였으며, Edge는 내부 VLAN 경로를 OSPF로 학습하였다. Edge의 외부망 기본 경로는 정적 경로이다.

**결과:** 통과. OSPF 이웃과 BFD 세션의 정상 상태 및 기본 경로를 확인하였다.

**증빙:** [Transit OSPF 캡처](captures/01-b-ospf-transit.pcapng), [Transit BFD 캡처](captures/01-b-bfd-transit.pcapng)

### 01-D. VLAN 및 Trunk 확인

**확인 방법:** show interfaces status, show vlan brief, show interfaces trunk를 조회하여 주소 설계 및 포트 연결과 비교하였다.

| 연결 | Trunk 설정 | 허용 VLAN | Native VLAN |
| --- | --- | --- | --- |
| Core–Access | 802.1Q | 10, 20, 30, 99 | 998 |
| Core–Core (Po1) | 802.1Q | 10, 20, 30, 99, 100 | 998 |

Access1 및 Access2의 단말 연결 포트가 각각 지정된 VLAN에 속하는 것을 확인하였다. 두 Core의 미사용 포트(Et1/1~Et1/3)는 VLAN 999에 할당되어 Disabled 상태였다.

**결과:** 통과. VLAN 100은 Core 간 링크에서만 허용되었으며 물리 포트 및 VLAN 구성이 설계와 일치하였다.

### 01-E. STP Root Bridge 및 경로 선택

**확인 방법:** show spanning-tree root, show spanning-tree vlan 10, show spanning-tree summary, show spanning-tree inconsistentports를 조회하였다. Wireshark에서 Access1 양쪽 업링크의 VLAN 10 BPDU를 비교하였다.

정상 상태에서 Core1이 VLAN 10, 20, 30, 99, 100의 Root Bridge였다. 두 Access 장비는 Et0/0을 Root Port로 사용하고 Et0/1을 Alternate Port로 차단하였다.

| 장비 | Et0/0 | Et0/1 | Po1 |
| --- | --- | --- | --- |
| Core1 | Desg FWD | Desg FWD | Desg FWD |
| Core2 | Desg FWD | Desg FWD | Root FWD |
| Access1 | Root FWD | Altn BLK | — |
| Access2 | Root FWD | Altn BLK | — |

VLAN 10에서 확인한 Root Identifier는 우선순위 24586, MAC 주소 aabb.cc00.0100이었다.

| BPDU 항목 | Core1 → Access1 | Core2 → Access1 |
| --- | --- | --- |
| Root ID | 24586 / aabb.cc00.0100 | 24586 / aabb.cc00.0100 |
| Bridge ID | 24586 / aabb.cc00.0100 | 28682 / aabb.cc00.0300 |
| 광고 Root Path Cost | 0 | 56 |
| Access1 수신 포트 비용 | 100 | 100 |
| Access1 전체 경로 비용 | 100 | 156 |
| Access1 포트 상태 | Root FWD | Altn BLK |

Core1 직결 경로의 비용이 더 낮아 Root Port로 선정되었다. Core 간 Po1의 표시 대역폭은 20,000 Kbit/s, 개별 물리 포트는 10,000 Kbit/s였다. Short Path Cost 방식에서 Po1 비용은 56으로 확인하였다.

![Core1과 Core2의 Po1 및 물리 포트 대역폭](images/01-e-stp-bandwidth.png)

![Core1의 BPDU](images/01-e-stp-core1-bpdu-830.webp)

![Core2의 BPDU](images/01-e-stp-core2-bpdu.webp)

**결과:** 통과. 네 스위치 모두 Rapid PVST+ 상태였으며 정상 상태에서 Inconsistent Port는 0개였다.

**증빙:** [STP 포트 상태](images/01-e-stp-root-port-roles.png), [STP 모드](images/01-e-stp-summary.png), [Access1–Core1 캡처](captures/01-e-stp-access1-core1.pcapng), [Access1–Core2 캡처](captures/01-e-stp-access1-core2.pcapng)

### 01-F. LACP EtherChannel 확인

**확인 방법:** show etherchannel summary, show lacp neighbor, show lacp internal 및 Wireshark를 통해 구성과 통신 상태를 확인하였다.

| 장비 | 포트 채널 | 참여 포트 | 결과 |
| --- | --- | --- | --- |
| Core1 | Po1(SU) | Et0/2(P), Et1/0(P) | 두 멤버 정상 결합 |
| Core2 | Po1(SU) | Et0/2(P), Et1/0(P) | 두 멤버 정상 결합 |

![LACP 상태 확인](images/01-f-lacp-cli.png)

**결과:** 통과. 양단에서 두 물리 링크가 하나의 논리 링크에 결합되어 있음을 확인하였다. 단일 멤버 장애와 실제 처리량은 별도 검증하지 않았다.

**증빙:** [LACP 캡처](captures/01-f-lacp.pcapng)

### 01-G. HSRP 정상 상태 및 가상 MAC

**확인 방법:** show standby brief, show standby vlan 10, 단말 ping 및 ip neigh, Access 스위치의 MAC 주소 테이블을 대조하였다.

| VLAN | Core1 | Core2 | 가상 IP |
| --- | --- | --- | --- |
| 10 | Active | Standby | 10.10.10.1 |
| 20 | Active | Standby | 10.10.20.1 |
| 30 | Active | Standby | 10.10.30.1 |
| 99 | Active | Standby | 10.10.99.1 |

Core1 우선순위는 110, Core2는 100이며 양쪽 모두 Preempt가 활성화되었다.

VLAN 20 HSRPv2 Hello 캡처에서 Core1의 Active 상태, Core2의 Standby 상태 및 같은 가상 IP를 확인하였다.

![HSRP 상태](images/01-g-hsrp-state.png)

![VLAN 20 Active Hello](images/01-g-hsrp-v20-active-38.webp)

![VLAN 20 Standby Hello](images/01-g-hsrp-v20-standby-59.webp)

VLAN 10의 PC-User에서 가상 게이트웨이 10.10.10.1로 Ping을 3회 전송하여 모두 응답받았다.

~~~text
pc-user:~$ ip neigh show
10.10.10.1 dev eth0 lladdr 00:00:0c:9f:f0:0a REACHABLE

access1#show mac address-table address 0000.0c9f.f00a
Vlan    Mac Address       Type        Ports
  10    0000.0c9f.f00a    DYNAMIC     Et0/0
~~~

**결과:** 통과. 단말의 ARP 항목 및 Access1에서 학습한 MAC 주소가 HSRP 가상 MAC과 일치하였다.

**증빙:** [HSRP 캡처](captures/01-g-hsrp.pcapng)

### 01-H. Core–Edge 제어 패킷

**확인 방법:** Core1–Edge 링크에서 OSPF Hello와 BFD 패킷을 캡처하고 CLI의 이웃 상태와 비교하였다.

![OSPF Hello](images/01-h-ospf-edge-hello-71.webp)

**결과:** OSPF Hello에서 Area 0과 상대 Router ID를 확인하였으며 BFD의 Up 상태를 확인하였다.

**증빙:** [BFD 패킷](images/01-h-bfd-edge-control.webp)

## 02. DHCP 주소 할당 및 Relay

### 02-B. VLAN 10 주소 할당

**확인 방법:** PC-User의 주소 재할당 후 Wireshark에서 같은 Transaction ID의 Discover, Offer, Request, ACK를 확인하고 단말 주소와 경로를 비교하였다.

| DHCP 단계 | 확인한 메시지 |
| --- | --- |
| Discover | IP 주소 할당 요청 |
| Offer | 서버가 제안한 주소 |
| Request | 단말이 제안받은 주소를 요청 |
| ACK | 서버가 주소 할당을 확정 |

재캡처에서 Transaction ID 0x3e38ed0c에 대한 네 메시지를 확인하였다.

| 항목 | 확인값 |
| --- | --- |
| PC-User 주소 | 10.10.10.101/24 |
| 기본 게이트웨이 | 10.10.10.1 |
| DHCP 서버 식별자 | 10.10.20.10 |
| 임대 시간 | 24시간 |

![VLAN 10 DHCP DORA](images/02-b-dhcp-v10-dora.webp)

**결과:** 통과. VLAN 10 및 30에서 주소 할당에 성공하였다. VLAN 10의 DORA는 패킷 캡처로 확인하였다.

### 02-D. 두 Core의 DHCP Relay 확인

**확인 방법:** SVC1 연결 구간에서 DHCP 패킷의 giaddr 및 Server Identifier를 확인하였다.

| Relay 장비 | VLAN 10 giaddr | DHCP 서버 |
| --- | --- | --- |
| Core1 | 10.10.10.2 | 10.10.20.10 |
| Core2 | 10.10.10.3 | 10.10.20.10 |

같은 DHCP 서버가 두 Relay 주소를 통해 전달된 요청을 처리하며 각 Relay 방향으로 ACK를 송신하는 것을 서버 측에서 확인하였다.

**결과:** 통과. 두 Core에서 DHCP 요청을 중계하는 기능을 확인하였다. 반복 패킷 현상은 정상적인 DORA 검증과 별도로 [장애 분석 문서](../Documentation/Troubleshooting_and_Lessons_Learned.md#dhcp-패킷-대량-반복-및-제어-평면-변동)에 기록하였다.

**증빙:** [단말 측 DORA 캡처](captures/02-b-dhcp-dora.pcapng.gz), [서버 측 캡처](captures/02-d-dhcp-svc1-access2.pcap.gz), [서버 측 ACK 발췌](captures/02-d-dhcp-svc1-success-excerpt.pcap)

## 03. VLAN 간 통신 및 PAT

### 03-A. VLAN 간 라우팅

PC-User(VLAN 10)에서 SVC1(VLAN 20)의 10.10.20.10으로 Ping을 5회 전송하였다.

~~~text
5 packets transmitted, 5 packets received, 0% packet loss
round-trip min/avg/max = 2.072/2.277/2.497 ms
~~~

Core1의 각 VLAN Connected Route 및 SVI가 Up 상태임을 확인하였다.

**결과:** 통과.

**증빙:** [Connected Route 및 SVI 상태](images/03-a-connected-routes-svi.webp)

### 03-B/C. 사용자 및 게스트 PAT

PC-User와 PC-Guest에서 ISP Loopback 192.0.2.1로 통신하고 Edge의 show ip nat translations 및 show ip nat statistics를 확인하였다.

| 단말 | 내부 주소 | 변환 주소 |
| --- | --- | --- |
| PC-User | 10.10.10.101 | 203.0.113.1 |
| PC-Guest | 10.10.30.194 | 203.0.113.1 |

![PAT 변환 확인](images/03-b-pat-translations.png)

**결과:** 두 단말의 동적 NAT 변환이 동시에 생성되었다. PC-Guest는 10/10 Ping 응답을 받았다. PC-User는 이전 v2 실습에서 외부 응답을 확인했으나 이번 변환표와 동시에 수행한 Ping 결과의 수신 횟수는 기록하지 않았다.

### 03-D. 서버 및 관리망 PAT 제외

Edge의 NAT-INSIDE ACL이 VLAN 10 및 30만 포함하고 있음을 확인하였다. SVC1과 PC-Admin에서 ISP Loopback으로의 통신에 실패하였다.

**결과:** 서버 및 관리망은 PAT 선택 대상에서 제외되었다. 이 시험만으로 방화벽에 의한 외부 송신 차단을 검증했다고 판단하지 않는다.

**증빙:** [NAT-INSIDE ACL](images/03-d-nat-inside-acl.png)

## 04. 접근 제어

### 04-A. Guest VLAN 내부망 격리

**확인 방법:** PC-Guest에서 내부 사용자, 서버, 관리 단말 및 ISP Loopback으로 Ping을 전송하고 양쪽 Core의 ACL 카운터를 확인하였다.

| 목적지 | 주소 | 응답 |
| --- | --- | --- |
| PC-User | 10.10.10.101 | 0/3 |
| SVC1 | 10.10.20.10 | 0/3 |
| PC-Admin | 10.10.99.10 | 0/3 |
| ISP Loopback | 192.0.2.1 | 3/3 |

Core1의 GUEST-ISOLATION에서 내부망 차단 카운터가 9건 증가하였다. Core2에서는 이번 시험의 차단 카운터 증가를 확인하지 못하였다.

![Guest 통신 시험](images/04-a-guest-ping.png)

**결과:** 정상 상태의 Guest 격리 통과. Core2가 Active인 장애 상황에서의 ACL 차단은 별도로 확인하지 않았다.

**증빙:** [Core1 ACL](images/04-a-core1-guest-acl.png), [Core2 ACL](images/04-a-core2-guest-acl.png)

### 04-B/C. SSH 관리 접속

관리 단말과 일반 사용자 단말에서 동일한 관리 주소 10.10.99.2로 SSH 접속을 시험하였다.

| 출발 단말 | 결과 |
| --- | --- |
| PC-Admin (관리 단말) | 로그인 성공 |
| PC-User (일반 단말) | TCP 22 Connection refused |

**결과:** Core1의 관리 접속 허용·거부 통과. 이전 구축 기록에서 관리 단말의 5대 장비 SSH 접속에 성공하였으며, v2 재기동 이후 다른 4대 장비의 허용·거부를 동일 조건으로 재시험하지 않았다.

**증빙:** [관리 단말 로그인](images/04-c-admin-ssh-allowed.png), [일반 단말 접속 거부](images/04-c-user-ssh-denied.png)

## 05. OSPF/BFD 장애 전환 및 복구

### 05-A. Core1–Edge 업링크 장애

**확인 방법:** Core1의 Edge 방향 링크 장애 상태에서 show bfd neighbors, show ip ospf neighbor, show ip route 0.0.0.0 및 show standby brief를 조회하였다.

| 상태 | 정상 | 장애 중 |
| --- | --- | --- |
| Edge 방향 BFD | Up | Down |
| Edge 방향 OSPF 이웃 | FULL | 제거 |
| Core2 방향 OSPF 이웃 | FULL | FULL |
| 기본 경로 다음 홉 | 10.10.255.1 / Et0/3 | 10.10.255.5 / Vlan100 |
| HSRP | Core1 Active | Core1 Active 유지 |

장애 중 Core1에서 다음 로그를 확인하였다.

~~~text
%BFDFSM-6-BFD_SESS_DOWN: BFD-SYSLOG: BFD session ... is going Down Reason: ECHO FAILURE
%OSPF-5-ADJCHG: Process 1, Nbr 10.255.10.3 on Ethernet0/3 from FULL to DOWN, Neighbor Down: BFD node down
~~~

**결과:** BFD 장애 감지와 OSPF 이웃 제거 후 기본 경로가 Core2 경유로 변경되었음을 확인하였다.

### 05-B. 업링크 복구

장애 해제 후 Edge 방향 BFD 세션은 Up, OSPF 이웃은 FULL로 복귀하였다. Core1의 기본 경로도 10.10.255.1(Et0/3)로 복원되었다.

**결과:** 경로 전환 및 복귀 통과. 장애 감지 시간, 수렴 시간, 장애 중 단말 연속 통신 손실은 측정하지 않았다.

## 06. HSRP 장애 전환 및 복귀

### 06-A. Core1 정지

Core1을 정지한 상태에서 Core2의 HSRP 및 STP 상태를 조회하였다.

| 항목 | 관측 결과 |
| --- | --- |
| VLAN 10, 20, 30, 99 | Core2 HSRP Active |
| STP VLAN 10, 20, 30, 99, 100 | Core2 Root Bridge |
| Core2 Edge 방향 OSPF | FULL 유지 |
| Po1 | 일부 VLAN의 Loop Guard Inconsistent 상태 관측 |

**결과:** Core2의 HSRP Active 및 STP Root 역할 인수 확인.

### 06-B. Core1 재기동

| 항목 | Core1 | Core2 |
| --- | --- | --- |
| HSRP VLAN 10, 20, 30, 99 | Active | Standby |
| STP Root | Root Bridge | Core1을 Root로 인식 |
| Po1 | SU, 두 포트 P | SU, 두 포트 P |
| STP Inconsistent Port | 0 | 0 |

![Core1 재기동 후 정상 상태](images/06-b-core1-role-restoration.png)

![Core2 역할 복귀](images/06-b-core2-role-restoration.png)

**결과:** HSRP, STP 및 EtherChannel의 역할 복귀 통과. 장애 및 복구 시각과 단말 Ping 손실은 기록하지 않았다.

## 07. L2 보안 기능

| 기능 | 결과 |
| --- | --- |
| DHCP Snooping | 활성화 확인, 동적 바인딩 생성 및 통계 확인 실패 |
| Rogue DHCP Server 차단 | 미검증 |
| DAI / IP Source Guard | 적용 보류 |

설정 상태와 실제 보안 기능의 검증을 구분하였다. [장애 분석 및 배운 점](../Documentation/Troubleshooting_and_Lessons_Learned.md#dhcp-snooping-바인딩-생성-실패)에 장애 조사 내용을 기록하였다.

## 08. 설정 유지

Core1을 Stop/Start한 이후 HSRP, STP, LACP 역할 및 동작이 복구되었다(06-B). OSPF 이웃은 FULL, BFD 세션은 Up, SSH는 Enabled(Version 2.0) 상태를 확인하였다.

**결과:** Core1 재기동 범위 통과. 전체 랩의 재기동 및 모든 노드의 서비스 지속 여부는 미검증이다.

## 미완료 범위

- DHCP 패킷 반복 현상과 상태 변동의 근본 원인
- DHCP Snooping의 실제 차단 기능, DAI/IP Source Guard
- 정량적인 장애 감지 및 수렴 시간, 단말 연속 통신 손실
- Po1 단일 멤버와 Transit SVI 단독 장애
- 전체 랩 재기동, Core2 Active 상태의 Guest ACL, 나머지 장비의 v2 SSH 허용·거부
- 동일 조건의 Containerlab/CML 정량 성능 비교

## 원본 증빙 목록

기존 이미지와 PCAP은 파일명을 유지하여 보존하였다. 일부 캡처는 무손실 gzip 압축 파일이며 Wireshark에서 열거나 압축 해제하여 사용할 수 있다. 아래 02-D, 02-H, 02-I 등 장애 관련 자료의 설명은 [장애 분석 및 배운 점](../Documentation/Troubleshooting_and_Lessons_Learned.md)에 정리하였다.

### 패킷 캡처 원본

| 시험 | 캡처 파일 | 내용 | 원본 파일명 |
| --- | --- | --- | --- |
| 01-E | [01-e-rapid-pvst.pcapng.gz](captures/01-e-rapid-pvst.pcapng.gz) | Rapid PVST+ 및 HSRP 혼재 캡처 (4,855개 프레임) | 01-Rapid-PVST.pcapng |
| 01-F | [01-f-lacp.pcapng](captures/01-f-lacp.pcapng) | LACP 패킷 (24개 프레임) | 02-LACP.pcapng |
| 01-G | [01-g-hsrp-hello-interface-state.pcapng](captures/01-g-hsrp-hello-interface-state.pcapng) | HSRP 제어 패킷 (406개 프레임) | 03-HSRP hello.pcapng / 04-HSRP Interface State TLV.pcapng |
| 01-B | [01-b-ospf-transit.pcapng](captures/01-b-ospf-transit.pcapng) | VLAN 100 OSPF (26개 프레임) | 05-OSPF.pcapng |
| 01-B | [01-b-bfd-transit.pcapng](captures/01-b-bfd-transit.pcapng) | VLAN 100 BFD (1,080개 프레임) | 06. BFD.pcapng |
| 01-E | [01-e-stp-access1-core1.pcapng](captures/01-e-stp-access1-core1.pcapng) | Access1–Core1 BPDU (456개 프레임) | 07. STP-access1-core1.pcapng |
| 01-E | [01-e-stp-access1-core2.pcapng](captures/01-e-stp-access1-core2.pcapng) | Access1–Core2 BPDU (320개 프레임) | 07. STP-access1-core2.pcapng |
| 01-G | [01-g-hsrp.pcapng](captures/01-g-hsrp.pcapng) | 양쪽 Core HSRP (2,387개 프레임) | 08.HSRP.pcapng |
| 02-B | [02-b-dhcp-dora.pcapng.gz](captures/02-b-dhcp-dora.pcapng.gz) | 단말 측 DORA 캡처 (9,553개 프레임) | 09. DHCP DORA.pcapng / DHCP DORA.pcapng |
| 02-H | [02-h-dhcp-access1-core1.pcap.gz](captures/02-h-dhcp-access1-core1.pcap.gz) | Access1–Core1 원본 (70,645개 프레임) | 10. DHCP.pcap / Campus-Network-CML-access1-Ethernet0_0_-_core1-Ethernet0_0.pcap |
| 02-D | [02-d-dhcp-svc1-access2.pcap.gz](captures/02-d-dhcp-svc1-access2.pcap.gz) | 서버 측 원본 (88,153개 프레임) | Campus-Network-CML-svc1-eth0_-_access2-Ethernet0_2.pcap |
| 02-D | [02-d-dhcp-svc1-success-excerpt.pcap](captures/02-d-dhcp-svc1-success-excerpt.pcap) | 성공 거래 14프레임 발췌 (원본과 별도) | svc1-4f736e0b.pcap |

### 이미지 원본

| 시험 | 이미지 | 원본 파일명 |
| --- | --- | --- |
| 00 | [CML 랩 목록](images/00-cml-lab-list.webp) | image(20261222-072340).webp |
| 00 | [구축 중 서비스 및 포워딩 설정 스냅샷 (최종 검증 아님)](images/00-service-configuration-history.png) | image(20261222-044621).png |
| 01-B | [BFD 원본 프레임 43](images/01-b-bfd-echo-frame43.png) | image(20261222-123533).png |
| 01-B | [BFD 원본 프레임 44](images/01-b-bfd-echo-frame44.webp) | image(20261222-123538).webp |
| 01-B | [Transit VLAN 100 BFD 캡처 목록](images/01-b-bfd-echo-list.png) | image(20261222-123351).png |
| 01-B | [VLAN 100 BFD 패킷](images/01-b-bfd-transit-control.webp) | image(20261222-122800).webp |
| 01-B | [VLAN 100 OSPF Hello](images/01-b-ospf-transit-hello.webp) | image(20261222-113707).webp |
| 01-E | [Po1 및 멤버 인터페이스 대역폭](images/01-e-stp-bandwidth.png) | image(20261223-060815).png |
| 01-E | [Core1 VLAN 10 BPDU](images/01-e-stp-core1-bpdu-830.webp) | image(20261223-062201).webp |
| 01-E | [Core2 VLAN 10 BPDU](images/01-e-stp-core2-bpdu.webp) | image(20261223-063250).webp |
| 01-E | [네 스위치의 inconsistent 포트 0개](images/01-e-stp-inconsistent.png) | image(20261223-060743).png |
| 01-E | [네 스위치의 Root 및 VLAN 10 포트 역할](images/01-e-stp-root-port-roles.png) | image(20261223-054342).png |
| 01-E | [네 스위치의 Rapid PVST+ 및 포트 집계](images/01-e-stp-summary.png) | image(20261223-060728).png |
| 01-E | [VLAN 20 BPDU (이전 캡처)](images/01-e-stp-v20-bpdu-history.webp) | image(20261222-074057).webp |
| 01-F | [LACP 이전 캡처](images/01-f-lacp-actor-partner-history.webp) | image(20261222-094634).webp |
| 01-F | [LACP 상태 및 통계](images/01-f-lacp-cli.png) | image(20261223-064008).png |
| 01-F | [Core1 LACPDU (Frame 148)](images/01-f-lacp-frame148.webp) | image(20261223-064716).webp |
| 01-F | [Core2 LACPDU (Frame 49)](images/01-f-lacp-frame49.webp) | image(20261223-063706).webp |
| 01-G | [HSRP 이전 캡처 목록](images/01-g-hsrp-interface-state-tlv-list.webp) | image(20261222-110425).webp |
| 01-G | [HSRP 이전 캡처 상세](images/01-g-hsrp-interface-state-tlv.webp) | image(20261222-112815).webp |
| 01-G | [show standby redirect (설정 및 가상 주소)](images/01-g-hsrp-redirect-cli.png) | image(20261222-113413).png |
| 01-G | [양쪽 Core HSRP 그룹 상태](images/01-g-hsrp-state.png) | image(20261223-065743).png |
| 01-G | [VLAN 10 HSRP Hello 상세 (이전 캡처)](images/01-g-hsrp-v10-hello-history.webp) | image(20261222-110127).webp |
| 01-G | [VLAN 10 HSRP Hello (이전 캡처)](images/01-g-hsrp-v10-hello-standby-history.webp) | image(20261222-104906).webp |
| 01-G | [VLAN 10 Standby Hello (이전 캡처)](images/01-g-hsrp-v10-standby-history.webp) | image(20261222-110519).webp |
| 01-G | [VLAN 20 Active Hello](images/01-g-hsrp-v20-active-38.webp) | image(20261223-070324).webp |
| 01-G | [VLAN 20 Standby Hello](images/01-g-hsrp-v20-standby-59.webp) | image(20261223-070343).webp |
| 01-H | [Core1–Edge BFD 패킷](images/01-h-bfd-edge-control.webp) | image(20261223-072021).webp |
| 01-H | [Core1–Edge OSPF Hello (Frame 71)](images/01-h-ospf-edge-hello-71.webp) | image(20261223-071655).webp |
| 02-B | [DHCP Discover 반복 XID 0xafe9d134](images/02-b-dhcp-discover-4956.png) | image(20261223-073822).png |
| 02-B | [VLAN 10 DORA 재캡처](images/02-b-dhcp-v10-dora.webp) | image(20261223-075556).webp |
| 02-I | [DHCP 반복 재현 중 네 스위치의 이벤트 로그](images/02-i-dhcp-bfd-stp-event-logs.png) | image(20261223-093154).png |
| 03-A | [Core1 Connected Route 및 SVI 상태](images/03-a-connected-routes-svi.webp) | image(20261223-094108).webp |
| 03-B/C | [Edge PAT 변환 두 건 및 NAT 통계](images/03-b-pat-translations.png) | image(20261223-094341).png |
| 03-D | [PAT 허용 VLAN 10, 30](images/03-d-nat-inside-acl.png) | image(20261223-104836).png |
| 04-A | [Core1 Guest ACL 전후 카운터](images/04-a-core1-guest-acl.png) | image(20261223-094728).png |
| 04-A | [Core2 Guest ACL 전후 카운터](images/04-a-core2-guest-acl.png) | image(20261223-094730).png |
| 04-A | [Guest 내부망 실패 및 ISP 성공](images/04-a-guest-ping.png) | image(20261223-094736).png |
| 04-C | [PC-Admin SSH 로그인 성공](images/04-c-admin-ssh-allowed.png) | image(20261223-104506).png |
| 04-C | [PC-User SSH 접속 거부](images/04-c-user-ssh-denied.png) | image(20261223-104457).png |
| 06-B | [Core1 재기동 후 HSRP/STP/LACP](images/06-b-core1-role-restoration.png) | image(20261223-103532).png |
| 06-B | [Core2 역할 복귀 및 EtherChannel](images/06-b-core2-role-restoration.png) | image(20261223-103535).png |

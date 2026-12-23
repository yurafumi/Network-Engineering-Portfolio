# Verification Results — Campus Network CML v2

**Verification Period:** 2026-12-22 ~ 2026-12-23

**Document Date:** 2026-12-23

[Implementation Guide](../Documentation/Implementation_Guide.md) §5, §9

## Verification Summary

**주요 기능 및 장애 전환 검증 종료.** 구축 당시 결과, v2 YAML, 12월 22~23일 장비 출력과 PCAP을 함께 사용하였다. 패킷 반복의 근본 원인, 정량적 수렴 시간, 플랫폼 제약에 따른 기능 및 전체 랩 재기동은 미완료 범위로 명시한다.

| Test | Status | Evidence / Limitation |
| --- | --- | --- |
| 01 | PASS | VLAN, trunk, STP, LACP, HSRP, OSPF 및 BFD |
| 02 | PASS | 사용자·게스트 할당, 두 코어 Relay, VLAN 10 DORA. 반복 원인 미확정 |
| 03 | PASS | VLAN 간 통신, User·Guest PAT, 서버·관리망 외부 응답 실패와 NAT ACL(03-D) |
| 04 | PASS | Guest 내부 차단 +9, Core1 Admin SSH 허용 및 User 거부 |
| 05 | PASS | BFD 감지, OSPF 및 기본 경로 우회·복귀 확인. 감지·수렴 시간 및 연속 ping 손실 미측정 |
| 06 | PASS | Core2 Active/Root 인수, Core1 preempt 및 LACP 복구. 통신 손실 미측정 |
| 07 | FAIL / PENDING | Snooping 바인딩 실패, DAI/IPSG 보류 |
| 08 | PARTIAL | 새 Import 기존 기록, Core1 Stop/Start 및 SSH 복구, 구현 비교. 전체 랩 재기동과 동일 조건 정량 비교는 미실시 |

### Implementation Guide Status (2026-12-23)

2026-12-23 조회 시 GitHub 체크박스 72개 중 53개가 체크돼 있었다. 미체크 19개를 아래와 같이 재분류한다. 기능 중심의 검증 범위를 기준으로 분류했으며 각 장비의 모든 음성 시험이나 성능 측정을 완료했다는 뜻은 아니다.

| Category | Count | Item |
| --- | ---: | --- |
| 기능 확인 | 13 | §5 BFD 장애 감지, OSPF 이웃/경로. §4 및 §9 HSRP failover. §9 인터페이스, VLAN/trunk, Rapid PVST+, Inter-VLAN, OSPF 경로 복구, DHCP, NAT, ACL, 종단 통신 |
| 부분 확인 | 3 | §5 정확한 OSPF 재수렴 시간, §9 설정 영속성, 멀티벤더 비교 |
| 설계 변경 | 1 | §4 Uplink Tracking 대신 OSPF/BFD 우회 |
| 보류 | 2 | §8 DAI, IP Source Guard |

같은 실험이 여러 절에 걸쳐 있으므로 체크 수를 작업량이나 정확한 완성도로 환산하지 않는다.

PASS는 문서에 명시된 기능 범위의 통과이며 정량적 성능 검증까지 포함하지 않는다.

## 01. Baseline and Control Plane

### 01-A. Core1–Edge Routed Link

**목적**  Core1의 외부 업링크에서 BFD 세션과 Echo 기능의 동작 여부를 확인한다.

| Item | Observation |
| --- | --- |
| v2 구성 | Core1 Et0/3 (10.10.255.0/31) ↔ Edge Et0/0 (10.10.255.1/31) |
| 양단 설정 | `ip ospf bfd`, `bfd interval 300 min_rx 300 multiplier 3` |
| 기대 결과 | 이웃 10.10.255.1에 대한 세션 Up |
| 판정 | **통과** · Core1에서 세션 Up 및 Echo 사용 확인 |

Core1 콘솔 출력 발췌

```text
core1#show bfd neighbors details

IPv4 Sessions
NeighAddr                              LD/RD         RH/RS     State     Int
10.10.255.1                             2/1          Up        Up        Et0/3
Session state is UP and using echo function with 300 ms interval.
Session Host: Software
```

300 ms는 CLI에 표시된 Echo 간격이다. 이 출력만으로 장애 감지 시간이나 OSPF의 경로 전환 시간을 확정할 수 없다. 이 링크의 Control은 01-H에서 대조하였다. Echo 반환 프레임의 상세 분석은 01-B의 코어 간 VLAN 100을 대상으로 했다.

### 01-B. Core1–Core2 Transit VLAN 100

**Additional Evidence**

- [Transit VLAN 100 Echo 송신·반환 목록](images/01-b-bfd-echo-list.png)
- [VLAN 100 OSPF Hello](images/01-b-ospf-transit-hello.webp)
- [VLAN 100 BFD Control](images/01-b-bfd-transit-control.webp)
- [VLAN 100 OSPF (26 frames)](captures/01-b-ospf-transit.pcapng)
- [VLAN 100 BFD (1,080 frames)](captures/01-b-bfd-transit.pcapng)

**목적**  Core1이 보낸 Echo가 상대 코어에서 IP 포워딩을 거쳐 돌아오는지 확인한다.

- v2 구성은 Core1 Vlan100 (10.10.255.4/31) ↔ Core2 Vlan100 (10.10.255.5/31)이다.
- 양단 SVI에는 `ip ospf bfd`와 `bfd interval 1000 min_rx 1000 multiplier 3`이 설정되어 있다.
- Wireshark에서 같은 캡처의 프레임 43과 44를 비교하였다. 아래 필터는 재확인용이다.

```text
vlan.id == 100 && udp.dstport == 3785 && ip.src == 10.10.255.4 && ip.dst == 10.10.255.4
```

| Field | Frame 43 · 송신 | Frame 44 · 반환 |
| --- | --- | --- |
| 캡처 상대 시각 | 4.756731 s | 4.756952 s |
| 출발지 MAC | aa:bb:cc:80:01:00 | aa:bb:cc:80:03:00 |
| 목적지 MAC | aa:bb:cc:80:03:00 | aa:bb:cc:80:01:00 |
| 802.1Q VLAN ID | 100 | 100 |
| 출발지 IPv4 | 10.10.255.4 | 10.10.255.4 |
| 목적지 IPv4 | 10.10.255.4 | 10.10.255.4 |
| IPv4 Identification | 0x1fdd | 0x1fdd |
| TTL | 255 | 254 |
| IPv4 헤더 체크섬 | 0x890a | 0x8a0a |
| UDP 출발지 → 목적지 | 49152 → 3785 | 49152 → 3785 |
| Echo 데이터 끝 4바이트 | 00 00 56 73 | 00 00 56 73 |

**판정 — Core1 발신 Echo 반환 확인.** 두 프레임의 IP 식별자, UDP 포트, Echo 데이터가 일치했다. 송신 프레임의 IP 목적지는 Core1 자신이지만 Ethernet 목적지는 상대 코어다. 반환 프레임에서는 MAC 주소 방향이 뒤바뀌고 TTL이 1 감소했으며 IPv4 헤더 체크섬도 바뀌었다. 이는 상대 코어가 수신한 패킷을 Core1으로 라우팅한 결과와 일치한다.

두 프레임의 관측 시각 차이는 **0.221 ms**다. 가상 랩에서 관측한 한 쌍의 시간 차이이며, BFD 송신 주기나 장애 검출 시간으로 사용하지 않는다.

**증거 범위**  Wireshark 화면에서 판독했다. 원본 PCAP과 캡처한 물리 멤버 포트는 확인하지 못했다. 목록에는 10.10.255.5가 발신한 Echo도 보인다. 해당 방향의 상세 헤더 비교와 양쪽 SVI의 세션 상태 확인은 남아 있다.

#### Wireshark Evidence

![프레임 43 · VLAN 100에서 Core1이 송신한 BFD Echo, TTL 255](images/01-b-bfd-echo-frame43.png)

![프레임 44 · MAC 방향이 바뀌고 TTL이 254로 감소한 반환 프레임](images/01-b-bfd-echo-frame44.webp)

### 01-C. Core Baseline (2026-12-23)

**판정 — Core1 정상 상태 확인.** Core1에서 두 BFD 세션은 Up이고 OSPF 이웃은 모두 FULL이다. 기본 경로는 Edge 직결 링크를 사용한다. Po1에는 두 멤버가 참여한다. BFD 수치는 3차 조회 기준이며 OSPF와 Po1은 앞서 별도 조회했다.

| Core1 Item | Ethernet0/3 → Edge | Vlan100 → Core2 |
| --- | --- | --- |
| 인터페이스 / 로컬 주소 | up/up · 10.10.255.0/31 | up/up · 10.10.255.4/31 |
| BFD 이웃 / 상태 | 10.10.255.1 Up | 10.10.255.5 Up |
| 세션 Uptime | 01:02:09 | 01:01:34 |
| 등록 프로토콜 | OSPF CEF | OSPF CEF |
| Control MinTx / MinRx / Multiplier | 1000 ms / 1000 ms / 3 | 1000 ms / 1000 ms / 3 |
| Echo 간격 | 300 ms | 1000 ms |
| Echo 수신 최소 / 최대 / 평균 (ms) | 226 / 854 / 267 | 754 / 15088 / 880 |
| Echo 송신 최소 / 최대 / 평균 (ms) | 227 / 319 / 267 | 754 / 12582 / 880 |
| OSPF 이웃 Router ID | 10.255.10.3 FULL | 10.255.10.2 FULL |
| Area / Network Type | 0 / POINT_TO_POINT | 0 / POINT_TO_POINT |
| Hello / Dead | 10 s / 40 s | 10 s / 40 s |
| OSPF Cost | 10 | 1 |

**관찰 사항**  두 인터페이스 모두 OSPF에서 BFD enabled를 표시했다. Et0/3에서 300 ms는 Echo 간격이며 Control의 MinTx와 MinRx는 각각 1,000,000 µs다. 900 ms를 실제 장애 감지 시간으로 확정하지 않는다.

#### Core1 CLI Output

```text
core1#show ip ospf neigh
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.255.10.2       0   FULL/  -        00:00:30    10.10.255.5     Vlan100
10.255.10.3       0   FULL/  -        00:00:30    10.10.255.1     Ethernet0/3

core1#show ip route ospf
O*E2  0.0.0.0/0 [110/1] via 10.10.255.1, 00:47:07, Ethernet0/3
O        10.10.255.2/31 [110/11] via 10.10.255.5, 00:46:31, Vlan100
O        10.255.10.2/32 [110/2] via 10.10.255.5, 00:46:31, Vlan100
O        10.255.10.3/32 [110/11] via 10.10.255.1, 00:47:07, Ethernet0/3

core1#show etherchannel summary
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP        Et0/2(P)        Et1/0(P)
```

기본 경로의 [110/1]은 관리 거리 110과 OSPF 외부 Type 2 메트릭 1을 나타낸다. Et0/3의 인터페이스 Cost는 10이다. Core2–Edge 연결망에 대한 경로는 Vlan100을 사용한다. 장애 시 기본 경로가 실제로 Core2로 전환되는지는 시험 05에서 확인한다.

#### Core1 BFD Session Continuity (2026-12-23)

**통과** · 1차 BFD 조회는 예외로 제외했다. 2차에서 3차까지 7분 23초(443초) 동안 두 세션의 Uptime이 각각 443초 증가했다. 각 조회에서 상태는 Up이었고 LD/RD는 Et0/3에서 1/1, Vlan100에서 2/3으로 유지되었다.

| Item | Et0/3 2차 → 3차 | Vlan100 2차 → 3차 |
| --- | --- | --- |
| Uptime | 00:54:46 → 01:02:09 | 00:54:11 → 01:01:34 |
| Echo Tx | 12,248 → 13,905 (+1,657) | 3,721 → 4,225 (+504) |
| Echo Rx | 12,229 → 13,886 (+1,657) | 3,713 → 4,217 (+504) |
| Echo Tx−Rx | 19 → 19 | 8 → 8 |
| Echo 최대 수신 간격 | 854 → 854 ms | 15,088 → 15,088 ms |
| Echo 최대 송신 간격 | 319 → 319 ms | 12,582 → 12,582 ms |

두 세션 모두 재수립 징후가 없고 Echo 송수신 증가량이 일치했다. Vlan100의 누적 최대 수신 간격 15.088초는 2차와 3차에서 동일했다. 이 값으로 해당 구간의 장애를 판정하지 않는다. 개별 패킷 손실 여부와 장애 감지 시간은 이번 판정 범위에서 제외한다.

#### Core2 BFD and OSPF (2026-12-23)

**판정**  Core2에서 두 BFD 세션이 Up이고 OSPF 이웃 두 개가 FULL이다. 두 코어 모두 각자의 Edge 직결 링크를 기본 경로로 사용한다. 장애 시 우회 동작은 시험 05에서 검증한다.

두 번의 `show bfd neighbors details` 조회에서 각 세션의 Uptime은 15분 20초(920초) 증가했다. 두 세션 모두 OSPF와 CEF가 등록되어 있고 Control MinTx/MinRx는 각각 1,000 ms, Multiplier는 3이다.

| Core2 Item | Et0/3 → Edge | Vlan100 → Core1 |
| --- | --- | --- |
| 이웃 / LD·RD | 10.10.255.3 · 2/2 | 10.10.255.4 · 3/2 |
| Echo 간격 | 300 ms | 1,000 ms |
| Uptime | 00:44:52 → 01:00:12 | 00:44:25 → 00:59:45 |
| Echo Tx | 10,014 → 13,457 (+3,443) | 3,021 → 4,073 (+1,052) |
| Echo Rx | 10,001 → 13,444 (+3,443) | 3,020 → 4,072 (+1,052) |
| Echo 평균 수신 간격 | 269 → 267 ms | 881 → 876 ms |
| Echo 최대 수신 간격 | 597 → 597 ms | 1,699 → 1,699 ms |
| Echo 최대 송신 간격 | 319 → 319 ms | 1,013 → 1,013 ms |

두 구간 모두 송수신 증가량이 일치하고 세션 재수립 징후가 없다. Vlan100의 Core1 LD/RD 2/3과 Core2 LD/RD 3/2는 서로 대응한다.

| Vlan100 Maximum Interval | Core1 | Core2 |
| --- | ---: | ---: |
| Control Rx | 8,086 ms | 1,669 ms |
| Echo Rx | 15,088 ms | 1,699 ms |
| Echo Tx | 12,582 ms | 1,013 ms |

Core2의 누적 통계에는 Core1과 비슷한 규모의 긴 간격이 없다. 각 장비는 자신이 발신하고 돌려받은 Echo를 집계한다. 두 장비의 최대치는 같은 패킷의 양단 측정값으로 짝지을 수 없다. 발생 시각과 원인은 미확인이다.

**Core2 CLI 발췌**

```text
core2#show ip ospf neigh
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.255.10.1       0   FULL/  -        00:00:34    10.10.255.4     Vlan100
10.255.10.3       0   FULL/  -        00:00:36    10.10.255.3     Ethernet0/3

core2#show ip route ospf
O*E2  0.0.0.0/0 [110/1] via 10.10.255.3, 01:00:02, Ethernet0/3
O        10.10.255.0/31 [110/11] via 10.10.255.4, 00:59:35, Vlan100
O        10.255.10.1/32 [110/2] via 10.10.255.4, 00:59:35, Vlan100
O        10.255.10.3/32 [110/11] via 10.10.255.3, 01:00:02, Ethernet0/3
```

Core2는 Core1–Edge 연결망을 Vlan100으로 학습했다.

#### Core2 Links and Edge Return Routes (2026-12-23)

**정상 상태 검증 통과.** 두 코어의 Edge 직결 비용은 각각 10이고 상대 코어를 거쳐 Edge에 도달하는 내부 비용은 1 + 10 = 11이다. 두 코어는 각각 직결 경로를 선택했다. 반대 방향에서 Edge는 내부 VLAN마다 두 코어를 동일 비용 다음 홉으로 설치했다.

**Core2 CLI 발췌**

```text
core2#show ip ospf interface bri
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Vl100        1     0               10.10.255.5/31     1     P2P   1/1
Vl99         1     0               10.10.99.3/24      1     DR    0/0
Vl30         1     0               10.10.30.3/24      1     DR    0/0
Vl20         1     0               10.10.20.3/24      1     DR    0/0
Vl10         1     0               10.10.10.3/24      1     DR    0/0
Et0/3        1     0               10.10.255.2/31     10    P2P   1/1

core2#show etherchannel summary
1      Po1(SU)         LACP        Et0/2(P)        Et1/0(P)
```

양단 모두 Po1이 L2 채널로 사용 중이며 Et0/2와 Et1/0이 번들에 참여한다. 단일 멤버 장애 시 전달 지속 여부는 별도 시험 대상이다.

**Edge의 BFD 및 OSPF 관측값**

| Item | Et0/0 → Core1 | Et0/1 → Core2 |
| --- | --- | --- |
| 로컬 주소 | 10.10.255.1/31 | 10.10.255.3/31 |
| BFD 이웃 · LD/RD | 10.10.255.0 Up · 1/1 | 10.10.255.2 Up · 2/2 |
| 등록 프로토콜 | OSPF CEF | OSPF CEF |
| Echo 간격 / 수신 평균 / 최대 | 300 / 266 / 556 ms | 300 / 266 / 316 ms |
| BFD Uptime | 01:07:33 | 01:07:25 |
| OSPF Router ID | 10.255.10.1 FULL | 10.255.10.2 FULL |
| Area / 유형 / Cost | 0 / P2P / 10 | 0 / P2P / 10 |

**Edge CLI 발췌**

```text
edge#show ip ospf neigh
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.255.10.2       0   FULL/  -        00:00:35    10.10.255.2     Ethernet0/1
10.255.10.1       0   FULL/  -        00:00:30    10.10.255.0     Ethernet0/0

edge#show ip route ospf
O        10.10.10.0/24 [110/11] via 10.10.255.2, 01:07:59, Ethernet0/1
                       [110/11] via 10.10.255.0, 01:08:09, Ethernet0/0
O        10.10.20.0/24 [110/11] via 10.10.255.2, 01:07:59, Ethernet0/1
                       [110/11] via 10.10.255.0, 01:08:09, Ethernet0/0
O        10.10.30.0/24 [110/11] via 10.10.255.2, 01:07:59, Ethernet0/1
                       [110/11] via 10.10.255.0, 01:08:09, Ethernet0/0
O        10.10.99.0/24 [110/11] via 10.10.255.2, 01:07:59, Ethernet0/1
                       [110/11] via 10.10.255.0, 01:08:09, Ethernet0/0
O        10.10.255.4/31 [110/11] via 10.10.255.2, 01:07:59, Ethernet0/1
                        [110/11] via 10.10.255.0, 01:08:09, Ethernet0/0
O        10.255.10.1/32 [110/11] via 10.10.255.0, 01:08:09, Ethernet0/0
O        10.255.10.2/32 [110/11] via 10.10.255.2, 01:07:59, Ethernet0/1

edge#show ip route 0.0.0.0
Routing entry for 0.0.0.0/0, supernet
  Known via "static", distance 1, metric 0, candidate default path
  Routing Descriptor Blocks:
  * 203.0.113.0
      Route metric is 0, traffic share count is 1
```

VLAN 10·20·30·99와 코어 간 /31에는 각각 두 경로가 있다. 각 코어의 Loopback /32는 해당 코어 방향으로만 설치되었다. Edge의 ISP 기본 경로는 정적이며, 코어에서 관측한 OSPF 외부 기본 경로와 구분한다.

**검증 범위**  RIB의 ECMP 설치를 확인하였다. HSRP Active가 Core1이어도 응답은 Core2를 경유할 수 있다. 시험 03에서 두 Edge 내부 링크를 동시에 캡처하고 같은 ICMP 식별자와 시퀀스의 요청·응답을 대조한다. 부하 분산 비율과 장애 전환 시간은 이번 출력으로 판정하지 않는다.

### 01-D. Interfaces, VLANs and 802.1Q Trunks (2026-12-23)

**통과 · Core1, Core2, Access1, Access2의 포트 및 VLAN 구성 확인.** 두 코어에서 `show interfaces status`, `show vlan brief`, `show interfaces trunk`의 결과가 일치했다. 코어 간 라우팅에 쓰는 VLAN 100은 Po1에서만 허용했다.

| Port | Core Observations | Purpose |
| --- | --- | --- |
| Et0/0, Et0/1 | connected · trunk | Access 스위치 연결 |
| Et0/2, Et1/0 | connected · trunk | 01-C에서 확인한 Po1 멤버 |
| Po1 | connected · trunk | 코어 간 논리 링크 |
| Et0/3 | connected · routed · TO_EDGE | Edge 연결 |
| Et1/1~Et1/3 | disabled · VLAN 999 · UNUSED_PORT | 미사용 포트, 두 코어 합계 6개 |

VLAN 10 USERS, 20 SERVERS, 30 GUEST, 99 MGMT, 100 CORE-TRANSIT, 998 NATIVE, 999 UNUSED가 모두 active였다. VLAN 1은 기본 VLAN으로 존재하며 할당된 액세스 포트가 없었다. VLAN 1·998·999는 모든 코어 트렁크의 허용 목록에서 제외되었다.

**두 코어의 트렁크 출력 발췌**  각 장비에서 허용 목록, 활성 목록, STP 전달 중이며 pruning되지 않은 목록이 포트별로 일치했다.

```text
Port           Mode             Encapsulation  Status        Native vlan
Et0/0          on               802.1q         trunking      998
Et0/1          on               802.1q         trunking      998
Po1            on               802.1q         trunking      998

Port           Vlans allowed on trunk
Et0/0          10,20,30,99
Et0/1          10,20,30,99
Po1            10,20,30,99-100

Port           Vlans in spanning tree forwarding state and not pruned
Et0/0          10,20,30,99
Et0/1          10,20,30,99
Po1            10,20,30,99-100
```

Po1의 99-100은 VLAN 99와 100을 뜻한다. Native VLAN 지정과 허용 목록은 별개다.

#### Access1 and Access2

네 단말 포트가 모두 connected이며 인터페이스 상태와 VLAN별 포트 목록이 일치한다. 단말명은 토폴로지 기준이다.

| Switch | Port | Peer | Observed VLAN |
| --- | --- | --- | --- |
| Access1 | Et0/2 | pc-user | 10 USERS |
| Access1 | Et0/3 | pc-guest | 30 GUEST |
| Access2 | Et0/2 | svc1 | 20 SERVERS |
| Access2 | Et0/3 | pc-admin | 99 MGMT |

두 Access 스위치 모두 VLAN 100이 VLAN 목록과 트렁크 허용 목록에서 제외되었다. 네 업링크 모두 코어 쪽과 동일하게 802.1Q, Native VLAN 998, 허용 VLAN 10·20·30·99를 사용한다.

**두 Access 스위치의 공통 출력 발췌**

```text
Port           Mode             Encapsulation  Status        Native vlan
Et0/0          on               802.1q         trunking      998
Et0/1          on               802.1q         trunking      998

Port           Vlans allowed on trunk
Et0/0          10,20,30,99
Et0/1          10,20,30,99

Port           Vlans allowed and active in management domain
Et0/0          10,20,30,99
Et0/1          10,20,30,99

Port           Vlans in spanning tree forwarding state and not pruned
Et0/0          10,20,30,99
Et0/1          none
```

Et0/1은 두 장비 모두 connected 및 trunking 상태다. 네 VLAN이 모두 허용되고 활성화되어 있지만 STP Forwarding이면서 pruning되지 않은 VLAN은 없다. Et0/0은 네 VLAN 모두를 전달한다. 이 결과는 설계한 이중화 구조와 일치한다. 01-E에서 VLAN 10의 Et0/1이 Alternate임을 확인하였다.

### 01-E. Rapid PVST+ Root and Port Roles (2026-12-23)

**Additional Evidence**

- [VLAN 20 BPDU (이전 캡처)](images/01-e-stp-v20-bpdu-history.webp)
- [네 스위치의 Root 및 VLAN 10 포트 역할](images/01-e-stp-root-port-roles.png)
- [Rapid PVST+ 및 HSRP 혼재 캡처 (4,855 frames)](captures/01-e-rapid-pvst.pcapng.gz)
- [Access1–Core1 BPDU (456 frames)](captures/01-e-stp-access1-core1.pcapng)
- [Access1–Core2 BPDU (320 frames)](captures/01-e-stp-access1-core2.pcapng)

**CLI 확인**  네 장비의 `show spanning-tree root`와 `show spanning-tree vlan 10` 화면을 대조하였다. VLAN 10에서 양쪽 Access의 Et0/1은 Altn BLK이며 01-D의 전달 목록과 일치한다. 화면에 보인 VLAN 10의 프로토콜은 rstp, Hello 2초, Max Age 20초, Forward Delay 15초다.

#### Root Bridge per VLAN

표에 있는 모든 VLAN의 Root MAC은 Core1의 `aabb.cc00.0100`이다. Core1의 Root Path Cost는 모두 0이다.

| VLAN | Root Priority (Base + VLAN ID) | Core2 Root Port / Cost | Access1·2 Root Port / Cost |
| --- | --- | --- | --- |
| 10 | 24576 + 10 = 24586 | Po1 / 56 | Et0/0 / 100 |
| 20 | 24576 + 20 = 24596 | Po1 / 56 | Et0/0 / 100 |
| 30 | 24576 + 30 = 24606 | Po1 / 56 | Et0/0 / 100 |
| 99 | 24576 + 99 = 24675 | Po1 / 56 | Et0/0 / 100 |
| 100 | 32768 + 100 = 32868 | Po1 / 56 | 코어 전용 |

VLAN 100의 Core1 우선순위는 기본값 32768에 해당한다. 현재 Core1이 루트라는 사실과 우선순위로 루트를 지정했는지는 구분한다. Core2의 VLAN 100 Bridge ID는 화면에 없어 동률 여부는 미확인이다.

#### VLAN 10 Port Roles

| Device | Bridge Priority | Et0/0 | Et0/1 | Notes |
| --- | ---: | --- | --- | --- |
| Core1 | 24586 | Desg FWD | Desg FWD | Po1 Desg FWD |
| Core2 | 28682 | Desg FWD | Desg FWD | Po1 Root FWD |
| Access1 | 32778 | Root FWD | Altn BLK | Et0/2 Desg FWD · Edge |
| Access2 | 32778 | Root FWD | Altn BLK | VLAN 10 단말 포트 없음 |

두 Access 스위치에서 로컬 포트 비용은 각각 100이다. CLI 기준 Core1 직결 경로의 총비용은 0 + 100 = 100이고 Core2를 경유하면 56 + 100 = 156이다. 경로 비용에서 우열이 결정되므로 포트 번호를 비교할 필요가 없다. Core2와 Access 사이에서는 Core2의 루트 비용 56이 Access의 100보다 낮아 Core2가 해당 세그먼트의 지정 포트를 맡는다.

#### STP Mode and Protection Defaults (2026-12-23)

**정상 상태 CLI 검증 통과.** 네 장비 모두 rapid-pvst 모드와 short 경로 비용 방식을 사용한다. 조회 시점의 inconsistent port는 모두 0개였다.

| Device | Root VLAN | Blocking | Forwarding | STP Active | PortFast Default |
| --- | --- | ---: | ---: | ---: | --- |
| Core1 | 10, 20, 30, 99, 100 | 0 | 13 | 13 | 꺼짐 |
| Core2 | 없음 | 0 | 13 | 13 | 꺼짐 |
| Access1 | 없음 | 4 | 6 | 10 | 켜짐 |
| Access2 | 없음 | 4 | 6 | 10 | 켜짐 |

표의 합계는 VLAN별 포트 상태를 더한 값이다. 각 Access에서는 VLAN 10·20·30·99마다 포트 하나가 차단된다. 01-D의 Et0/1 전달 목록과 VLAN 10의 Altn BLK 출력이 이 결과와 일치한다. 두 코어에서는 네 VLAN의 포트 3개씩과 VLAN 100의 Po1 한 개가 전달 상태다.

네 장비 모두 PortFast BPDU Guard Default, Loopguard Default, EtherChannel misconfig guard 및 Extended system ID가 활성화되어 있다. PortFast BPDU Filter Default는 비활성화되어 있다. 이 출력으로 개별 포트의 Root Guard 적용 여부나 장애 시 보호 기능의 차단 및 복구 동작까지 판정하지 않는다.

![네 스위치의 Rapid PVST+ 모드와 VLAN별 포트 집계](images/01-e-stp-summary.png)

![네 장비에서 비일관 포트 0개 확인](images/01-e-stp-inconsistent.png)

#### Po1 Bandwidth and Path Cost

Core1과 Core2에서 Et0/2의 표시 대역폭은 10,000 Kbit/s, Po1은 20,000 Kbit/s이며 MTU는 모두 1500이다. 앞서 VLAN 10에서 확인한 Po1의 STP 비용은 56이다. 이 환경에서는 short 방식의 비용이 대역폭에 단순 반비례하지 않는다. 표시 대역폭은 실제 처리량 측정값과 구분한다. 단일 멤버 장애 시 비용 변화는 미측정이다.

![Core1과 Core2의 Po1 및 Et0/2 대역폭](images/01-e-stp-bandwidth.png)

#### VLAN 10 BPDU — Core1 Et0/0 to Access1 Et0/0

**Frame 830 · Core1 송신 확인.** Wireshark 화면에서 VLAN 10의 Root Identifier와 Bridge Identifier가 일치하고 Root Path Cost가 0이다. Core1이 자신을 루트로 광고하며, 송신 포트 역할과 상태도 VLAN 10 CLI의 Et0/0 Desg FWD와 일치한다.

| Field | Observation |
| --- | --- |
| Ethernet 출발지 / 목적지 | aa:bb:cc:00:01:00 / 01:00:0c:cc:cc:cd (PVST+) |
| 802.1Q VLAN ID / Originating VLAN | 10 / 10 |
| Protocol Version / BPDU Type | 2 (RSTP) / 0x02 |
| Root ID 및 Bridge ID | 24576 + 10 = 24586 · aabb.cc00.0100 |
| Root Path Cost / Message Age | 0 / 0초 |
| Port Identifier | 0x8001 · CLI 128.1 (Et0/0) |
| Hello Time / Max Age / Forward Delay | 2초 / 20초 / 15초 |

Flags `0x3c`의 역할 비트는 11(Designated)이며 Learning과 Forwarding이 모두 1이다. Proposal, Agreement, Topology Change, TCA는 모두 0이다. 이 한 프레임에서 초기 동기화 교환이나 실제 송신 주기까지 확인할 수는 없다.

![Frame 830 · Core1이 송신한 VLAN 10 BPDU](images/01-e-stp-core1-bpdu-830.webp)

#### VLAN 10 BPDU — Core2 Et0/0 to Access1 Et0/1

**01-E 통과.** Access1의 두 업링크에서 같은 루트를 광고하는 BPDU를 확인하였다. 송신 브리지별 광고 비용에 Access1의 수신 포트 비용을 더한 결과가 VLAN 10의 CLI 포트 역할과 일치한다.

| Item | Core1 → Access1 Et0/0 | Core2 → Access1 Et0/1 |
| --- | --- | --- |
| Root ID (우선순위 및 MAC) | 24586 · aabb.cc00.0100 | 24586 · aabb.cc00.0100 |
| 송신 Bridge ID | 24586 · aabb.cc00.0100 | 28682 · aabb.cc00.0300 |
| BPDU Root Path Cost | 0 | 56 |
| Message Age | 0초 | 1초 |
| 송신 Port ID / Flags | 0x8001 / 0x3c | 0x8001 / 0x3c |
| Access1의 경로 비용 계산 | 0 + 100 = 100 | 56 + 100 = 156 |
| Access1 CLI | Root FWD | Altn BLK |

Core2가 광고한 56은 Core2에서 Po1을 거쳐 Core1까지 가는 STP 비용과 같다. 두 프레임의 Flags는 모두 송신 측 지정 포트의 Learning 및 Forwarding 상태를 표시한다. Access1 Et0/1은 VLAN 10의 일반 데이터 프레임 전달을 차단하면서 BPDU를 수신해 대체 경로 정보를 유지한다. 이 링크에서 BPDU가 관측되는 것은 정상이다.

![Core2가 송신한 VLAN 10 BPDU · Root Path Cost 56, Message Age 1](images/01-e-stp-core2-bpdu.webp)

### 01-F. LACP Member State (2026-12-23)

**Additional Evidence**

- [LACP Actor/Partner (이전 캡처)](images/01-f-lacp-actor-partner-history.webp)
- [LACP Slow Protocol (24 frames)](captures/01-f-lacp.pcapng)

**Frame 49 · 포트 번호 257의 동기화 확인.** LACP 버전 1, 목적지 01:80:c2:00:00:02, 캡처 길이 124바이트. Actor는 송신 장비 자신의 정보이며 Partner는 송신 장비가 파악한 상대 장비의 정보다. 양단 CLI와 대조한 결과 이 프레임은 Core2 Et1/0에서 Core1 Et1/0으로 전송되었다.

| LACP Field | Actor (Core2) | Partner (Core1) |
| --- | --- | --- |
| System Priority | 32768 | 32768 |
| System MAC | aa:bb:cc:80:03:00 | aa:bb:cc:80:01:00 |
| Key | 1 | 1 |
| Port Priority | 32768 | 32768 |
| Port Number | 257 (0x101) | 257 (0x101) |
| State | 0x3d | 0x3d |

**상태 해석**  양쪽 필드 모두 Activity, Aggregation, Synchronization, Collecting, Distributing 비트가 설정되었다. 두 포트가 Active 모드로 동기화되어 데이터 수신과 송신에 참여할 수 있는 상태다. Timeout 비트는 0으로 장기 타임아웃을 요청한다. Defaulted와 Expired도 0이다. 실제 LACPDU 송신 주기와 데이터 분산 비율은 이 한 프레임에서 측정할 수 없다.

![Frame 49 · Actor와 Partner의 LACP 상태 0x3d](images/01-f-lacp-frame49.webp)

#### Po1 LACP Port Numbers and Counters

**CLI 검증 통과.** Core1의 이웃 Dev ID는 두 포트 모두 aabb.cc80.0300(Core2), Core2의 이웃 Dev ID는 두 포트 모두 aabb.cc80.0100(Core1)이다. Frame 49의 Actor MAC은 Core1에서 확인한 이웃과 일치하며 양단 Port Number 257은 16진수 0x101이다.

| Link Ports | Local / Peer Port Number | Oper Key | Flags / State | Port State |
| --- | --- | --- | --- | --- |
| Et0/2 | 0x3 / 0x3 (3) | 0x1 | SA / bndl | 0x3D |
| Et1/0 | 0x101 / 0x101 (257) | 0x1 | SA / bndl | 0x3D |

각 코어에서 두 멤버의 시스템 ID와 운영 키가 같고 포트 번호는 다르다. SA는 Slow LACPDU 요청과 Active 모드, bndl은 번들 참여를 뜻한다. 01-C의 Po1(SU), Et0/2(P), Et1/0(P)와 일치한다.

| Device | Port | LACPDU Tx | Rx | Pkts Err |
| --- | --- | ---: | ---: | ---: |
| Core1 | Et0/2 | 353 | 353 | 0 |
| Core1 | Et1/0 | 354 | 354 | 0 |
| Core2 | Et0/2 | 358 | 352 | 0 |
| Core2 | Et1/0 | 359 | 353 | 0 |

모든 멤버에서 양방향 LACPDU 교환 기록이 있고 오류 카운터는 0이다. 같은 포트의 송신과 수신은 반대 방향의 누적값이다. 손실 여부를 확인하려면 같은 관측 구간에서 한쪽 송신 증가량과 반대편 수신 증가량을 대조한다.

![Core1과 Core2의 LACP neighbor, internal 및 counters 출력](images/01-f-lacp-cli.png)

#### Frame 148 — Core1 Et0/2 to Core2 Et0/2

**01-F 정상 상태 검증 통과.** Frame 148에서 Actor는 Core1, Partner는 Core2다. Frame 49와 송신 방향이 반대이므로 장비별로 Actor와 Partner 필드를 교차 비교하였다.

| Device / System MAC | Frame 49 · Et1/0 | Frame 148 · Et0/2 |
| --- | --- | --- |
| Core1 · aabb.cc80.0100 | Partner · 257 (0x101) | Actor · 3 (0x3) |
| Core2 · aabb.cc80.0300 | Actor · 257 (0x101) | Partner · 3 (0x3) |
| 양단 System Priority / Port Priority | 32768 / 32768 | 32768 / 32768 |
| 양단 Key / State | 1 / 0x3d | 1 / 0x3d |

두 멤버에서 각 장비의 System ID와 Key가 유지되고 Port Number는 CLI의 물리 포트 매핑과 일치했다. 두 프레임 모두 양단의 Synchronization, Collecting, Distributing 비트가 설정되었다. 양쪽 CLI의 bndl 및 Po1(SU) 상태와 함께 두 멤버의 정상 참여를 확인하였다. 단일 멤버 장애 시 통신 지속 여부와 실제 트래픽 분산 비율은 이번 검증 범위에서 제외했다.

![Frame 148 · Core1 Et0/2에서 보낸 LACPDU, 양단 포트 번호 3](images/01-f-lacp-frame148.webp)

### 01-G. HSRP Baseline (2026-12-23)

**Additional Evidence**

- [VLAN 10 HSRP Hello (이전 캡처)](images/01-g-hsrp-v10-hello-standby-history.webp)
- [VLAN 10 HSRP Hello 상세 (이전 캡처)](images/01-g-hsrp-v10-hello-history.webp)
- [HSRP Interface State TLV 패킷 목록](images/01-g-hsrp-interface-state-tlv-list.webp)
- [VLAN 10 Standby Hello (이전 캡처)](images/01-g-hsrp-v10-standby-history.webp)
- [HSRP Interface State TLV 상세](images/01-g-hsrp-interface-state-tlv.webp)
- [show standby redirect (설정 및 가상 주소)](images/01-g-hsrp-redirect-cli.png)
- [HSRP Hello / Interface State TLV (406 frames)](captures/01-g-hsrp-hello-interface-state.pcapng)
- [양쪽 Core HSRP (2,387 frames)](captures/01-g-hsrp.pcapng)

**CLI 검증 통과.** 두 코어의 `show standby brief`를 대조하였다. 네 그룹에서 Core1은 Active(110), Core2는 Standby(100)이며 양쪽 모두 P(Preempt)가 표시되었다. 01-E에서 확인한 네 VLAN의 STP Root와 HSRP Active가 모두 Core1에 일치한다.

| VLAN / 그룹 | Core1 Active | Core2 Standby | Virtual Gateway |
| --- | --- | --- | --- |
| 10 | 10.10.10.2 | 10.10.10.3 | 10.10.10.1 |
| 20 | 10.10.20.2 | 10.10.20.3 | 10.10.20.1 |
| 30 | 10.10.30.2 | 10.10.30.3 | 10.10.30.1 |
| 99 | 10.10.99.2 | 10.10.99.3 | 10.10.99.1 |

#### VLAN 10 HSRP Details

`show standby vlan 10`에서 양단 모두 HSRPv2 그룹 10, Hello 3초, Hold 10초를 표시했다. 가상 MAC `0000.0c9f.f00a`는 Core1에서 MAC In Use, Core2에서 MAC Not In Use로 확인되었다. Core2가 Active 라우터에 대해 표시한 `aabb.cc80.0100`과 가상 게이트웨이 MAC은 구분한다.

![Core1과 Core2의 HSRP 그룹별 상태 및 VLAN 10 상세 출력](images/01-g-hsrp-state.png)

#### VLAN 20 HSRPv2 Active and Standby Hello

**그룹 20 Hello 검증 통과.** 두 프레임의 802.1Q 태그와 HSRP 그룹은 모두 20이다. 송신 IP, 역할, 우선순위 및 VIP가 양쪽 코어의 `show standby brief` VLAN 20 행과 일치한다. 위의 VLAN 10 상세 출력과는 별도 그룹이다.

| Field | Frame 38 · Core1 | Frame 59 · Core2 |
| --- | --- | --- |
| HSRPv2 상태 | Active (6) | Standby (5) |
| Priority | 110 | 100 |
| Ethernet 출발지 | 00:00:0c:9f:f0:14 | aa:bb:cc:80:03:00 |
| HSRP Identifier | aa:bb:cc:80:01:00 | aa:bb:cc:80:03:00 |
| IPv4 출발지 | 10.10.20.2 | 10.10.20.3 |
| Virtual IP | 10.10.20.1 | 10.10.20.1 |
| 광고한 Hello / Hold | 3,000 / 10,000 ms | 3,000 / 10,000 ms |

두 Hello의 목적지는 224.0.0.102 (01:00:5e:00:00:66)이며 UDP 출발지와 목적지 포트는 모두 1985다. 타이머는 패킷에 표시된 값이다. 실제 주기를 측정하려면 같은 송신자의 연속 프레임을 비교해야 한다.

Core1은 그룹 20의 가상 MAC `0000.0c9f.f014`를 Ethernet 출발지로 사용하면서 IPv4 출발지에는 자신의 SVI 주소를 사용하였다. Core2의 Ethernet 출발지는 자신의 HSRP Identifier와 일치했다. 두 캡처에는 기본 평문 인증 필드도 보인다. 공개 전 인증 정보 노출 여부를 검토한다.

![VLAN 20 Frame 38 · Core1 Active Hello](images/01-g-hsrp-v20-active-38.webp)

![VLAN 20 Frame 59 · Core2 Standby Hello](images/01-g-hsrp-v20-standby-59.webp)

#### VLAN 10 Virtual Gateway Reachability and MAC Learning

**01-G 정상 상태 검증 통과.** PC-User에서 가상 IP로 보낸 ICMP 요청 3건에 모두 응답이 왔다. 단말의 ARP 항목과 Access1의 동적 MAC 주소 항목이 Core1의 그룹 10 가상 MAC과 일치했다. Access1이 이 주소를 학습한 Et0/0은 01-E에서 확인한 Core1 방향의 Root FWD 포트다.

| Checkpoint | Pre-Failure Observation |
| --- | --- |
| Core1 / Core2 | 그룹 10 Active / Standby |
| PC-User eth0 | 10.10.10.1 → 00:00:0c:9f:f0:0a · REACHABLE |
| Access1 VLAN 10 | 0000.0c9f.f00a → Et0/0 · DYNAMIC |
| Ping | 3/3 응답, 손실 0%, 평균 RTT 2.637 ms |

```text
pc-user:~$ ping -c 3 10.10.10.1
PING 10.10.10.1 (10.10.10.1): 56 data bytes
64 bytes from 10.10.10.1: seq=0 ttl=42 time=2.903 ms
64 bytes from 10.10.10.1: seq=1 ttl=42 time=1.701 ms
64 bytes from 10.10.10.1: seq=2 ttl=42 time=3.308 ms

--- 10.10.10.1 ping statistics ---
3 packets transmitted, 3 packets received, 0% packet loss
round-trip min/avg/max = 1.701/2.637/3.308 ms

pc-user:~$ ip neigh show
10.10.10.1 dev eth0 lladdr 00:00:0c:9f:f0:0a REACHABLE

access1#show mac address-table address 0000.0c9f.f00a
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0000.0c9f.f00a    DYNAMIC     Et0/0
Total Mac Addresses for this criterion: 1
```

**시험 06 비교 기준**  Core1 전체 정지 후 Core2가 Active로 전환되고 STP가 수렴하면 단말의 VIP와 가상 MAC 매핑은 유지되고 Access1의 학습 포트는 Et0/1로 바뀔 것으로 예상한다. 전환 및 복귀는 미측정이다. 시험 05의 Edge 업링크 단독 장애와 구분한다.

### 01-H. Core1–Edge Control Packets (2026-12-23)

#### OSPFv2 Hello — Core1 Et0/3

**Frame 71 · Hello 검증 통과.** Core1이 Area 0에서 보낸 Hello에 Edge의 Router ID가 실려 있다. 01-C에서 확인한 양단의 POINT_TO_POINT 설정 및 FULL/- 상태와 일치한다.

| Field | Wireshark Observation |
| --- | --- |
| IPv4 출발지 → 목적지 | 10.10.255.0 → 224.0.0.5 (AllSPFRouters) |
| OSPF 버전 / 메시지 | 2 / Hello (1) |
| Source OSPF Router / Area ID | 10.255.10.1 / 0.0.0.0 |
| Network Mask | 255.255.255.254 (/31) |
| Hello / Dead | 10초 / 40초 |
| Router Priority | 1 |
| DR / BDR | 0.0.0.0 / 0.0.0.0 |
| Active Neighbor | 10.255.10.3 (Edge) |
| 인증 / 체크섬 | Null (0) / 0xc19a (correct) |

Core1의 송신 주소는 /31 인터페이스 주소이고, Hello의 송신자와 이웃은 Router ID로 식별한다. Core1이 보낸 Priority는 1이며, 앞서 Edge의 이웃 표에는 Core1이 Pri 0으로 표시되었다. 이 P2P 링크에서는 DR·BDR 선출을 수행하지 않는다. Hello의 이웃 목록은 Core1이 Edge의 Hello를 수신했음을 보여 준다. FULL 판정은 양단 CLI에 근거한다.

![Frame 71 · Core1의 OSPFv2 Hello와 이웃 Router ID](images/01-h-ospf-edge-hello-71.webp)

[참고 · RFC 2328, Hello 패킷 형식](https://www.rfc-editor.org/rfc/rfc2328.html#appendix-A.3.2)

#### BFD Control — Core1–Edge

**01-H 통과.** Core1–Edge 캡처에서 UDP 목적지 3784의 Control 메시지를 확인하였다. 상태, 식별자 및 타이머는 01-C의 양단 CLI와 일치한다. 화면에 IP 헤더와 프레임 번호가 보이지 않고 양단 식별자가 같아 송신 방향은 특정하지 않았다.

| Wireshark Field | Observation |
| --- | --- |
| UDP 출발지 → 목적지 | 49152 → 3784 |
| Version / Length | 1 / 24바이트 |
| State / Diagnostic | Up (3) / No Diagnostic (0) |
| My / Your Discriminator | 1 / 1 |
| Detect Multiplier | 3 |
| Desired Min TX / Required Min RX | 1,000 ms / 1,000 ms |
| Required Min Echo Interval | 300 ms |

![BFD Control · Up 상태와 Control 및 Echo 타이머](images/01-h-bfd-edge-control.webp)

**3,000 ms의 의미**  양단의 비동기 Control 감지 타이머는 상대 Detect Mult × max(로컬 Required Min RX, 상대 Desired Min TX)로 계산한다. 여기서는 3 × max(1,000, 1,000) = 3,000 ms다. Wireshark의 표시값은 이 계산과 일치한다. 300 ms는 광고된 최소 Echo 수신 간격이며 CLI에서도 Echo 사용 간격이 300 ms로 확인되었다. Echo 실패 판정 방식은 구현에 따라 다르므로 900 ms로 단정하지 않는다.

[근거 · RFC 5880 §6.8.4–6.8.5](https://www.rfc-editor.org/rfc/rfc5880.html#section-6.8.4)

**시험 01 완료 (A–H).** 정상 상태의 CLI와 패킷을 대조하였다. 장애 주입 시 실제 BFD Down 사유와 감지 시간, OSPF 경로 변경 및 사용자 통신 복구 시점은 시험 05에서 별도로 측정한다.

## 02. DHCP DORA and Relay

### 02-B. VLAN 10 Address Assignment and Repeated Discover (2026-12-23)

**Additional Evidence**

- [단말 측 DORA 캡처 (9,553 frames)](captures/02-b-dhcp-dora.pcapng.gz)

**기능 판정 · PC-User 주소 할당 성공(실습자 확인).** Discover가 반복 관측된 실습에서 최종적으로 DHCP 주소를 받았다. 단말 CLI에서 VLAN 10 풀 범위(10.10.10.100–199)에 속하는 주소와 HSRP 가상 게이트웨이를 확인하였다. 서버 임대 기록은 미수집 상태다.

| Item | Evidence |
| --- | --- |
| DHCP 주소 할당 | PC-User eth0에 10.10.10.101/24 및 기본 경로 10.10.10.1 확인 |
| XID 0xAFE9D134의 DORA | Discover와 SISF 로그의 XID 일치. 해당 XID로 ACK를 받았는지, 다른 거래에서 성공했는지는 미확인 |
| Relay 경로 | 서버 측 giaddr와 응답 패킷 대조 필요 |
| 안정성 | DHCP 반복 중 OSPF 인접 관계 2개가 재수립됨(02-I). 원인과 사용자 트래픽 손실은 미확정 |

#### Discover Capture

**조사 중.** 재할당 실습에서 Discover가 약 5,000개 늘어난 뒤 후속 패킷을 확인할 수 없었다는 보고가 있었다. 화면의 목록에서 같은 XID와 길이가 반복된다. 11.100397초부터 11.100446초까지 49 µs 동안 6개가 표시되었다. 전체 캡처의 프레임 수와 캡처 종료 원인은 미확인이다.

| Frame 4956 | Observation |
| --- | --- |
| 메시지 / 길이 | DHCP Discover / 342바이트 |
| XID | 0xafe9d134 |
| Ethernet 출발지 / chaddr | 52:54:00:f7:d7:f7 |
| IPv4 및 UDP | 0.0.0.0:68 → 255.255.255.255:67 |
| Hops / giaddr | 0 / 0.0.0.0 |

선택한 프레임은 클라이언트 브로드캐스트 형식이다. 이 화면에서 두 Relay의 서버 방향 중계를 확인할 수 없다. 짧은 간격은 [RFC 2131 §4.1](https://www.rfc-editor.org/rfc/rfc2131.html#section-4.1)의 일반적 재전송 대기 시간과 차이가 크다. 동일 XID만으로 루프나 중복 캡처를 확정하지 않는다.

![동일 XID의 DHCP Discover 반복과 Frame 4956](images/02-b-dhcp-discover-4956.png)

#### Access1 Port Counters and VLAN 10 State

**반복 원인 미확정.** 세 포트 모두 up/up, Full-duplex이며 카운터 초기화 이력은 never다. 아래 수치는 누적값으로 프레임 4956과 같은 시점에 발생한 DHCP 패킷만을 집계한 값이 아니다.

| Port | VLAN 10 Role | Input Packets | Output Packets | Output broadcasts | Output Errors / Collisions | Output Drops |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Et0/2 · PC-User | Desg FWD Edge | 63 | 566,611 | 558,027 | 141,523 / 141,523 | 55 |
| Et0/0 · Core1 | Root FWD | 68,167 | 324,751 | 324,706 | 71,538 / 71,538 | 0 |
| Et0/1 · Core2 | Altn BLK | 114,275 | 297 | 297 | 4 / 4 | 0 |

Et0/2의 5분 평균은 입력 0 pps, 출력 139 pps다. 출력은 단말 방향이다. 포트가 집계한 입력 63개로는 단말이 Discover 수천 개를 직접 보냈다는 해석을 뒷받침하기 어렵다. Et0/1의 입력은 해당 포트가 VLAN 10 프레임을 전달했다는 증거가 아니다. 조회 시 STP 역할은 01-E와 같았다.

```text
*Dec 23 2026 07:40:01.854: %AMDP2_FE-6-EXCESSCOLL: Ethernet0/2 TDR=0, TRC=0
Packets Forwarded                    = 0
Packets Dropped                      = 0
Packets Dropped From untrusted ports = 0
```

Snooping 통계만으로 기능의 활성 여부와 실제 처리를 판정할 수 없다. [IOL-L2에서 보고된 유사 로그](https://community.cisco.com/t5/switching/cml-excesscoll-error-on-iol-l2-switch/td-p/5238543)는 참고 사례이며 이번 현상의 원인은 미확인이다.

#### PC-User and Access1 — XID Correlation

**같은 XID에서 SISF 오류 확인.** Frame 4956과 Access1 로그의 XID가 0xAFE9D134로 일치한다. 단말 eth0의 MAC도 프레임의 chaddr와 일치한다. SISF 오류 발생과 Discover 반복의 인과관계는 미확인이다.

| Counter | Initial | Follow-Up | Delta |
| --- | ---: | ---: | ---: |
| PC-User eth0 RX | 407,191 | 407,191 | 0 |
| PC-User eth0 TX | 108 | 108 | 0 |
| Access1 Et0/2 입력 | 63 | 63 | 0 |
| Access1 Et0/2 출력 | 566,611 | 567,040 | 429 |
| Access1 Et0/2 Output broadcasts | 558,027 | 558,456 | 429 |
| Access1 Et0/2 괄호 내 multicasts | 18,220 | 18,649 | 429 |

장비별 측정 구간은 동기화되지 않았다. PC-User의 누적 수신량 139,250,730바이트를 407,191개로 나누면 평균 약 341.98바이트로 Discover 길이 342바이트와 가깝다. 패킷 종류나 방향별 XID를 입증하려면 원본 캡처가 필요하다. 단말 재조회 중 송수신 증가는 없었고 udhcpc는 PID 2380 한 개였다. 스위치의 출력 증가분은 33,200바이트로 평균 약 77.4바이트이며 multicast 증가분과 건수가 같아 Discover 429건으로 해석할 수 없다.

**Access1 상태**  DHCP Snooping은 VLAN 10·30에서 operational이다. Et0/0·Et0/1은 trusted, Et0/2·Et0/3은 untrusted에 15 pps 제한이 설정되었다. Option 82 삽입은 꺼져 있다. 통계 세 항목은 여전히 0이다. MAC 5254.00f7.d7f7의 동적 항목은 조회 시 보이지 않았다. 이전 VLAN 10 출력의 Aging Time은 300초이므로 새 트래픽 직후 다시 확인한다.

| Device Log Time (Dec 23) | Event |
| --- | --- |
| 07:34:22.457 | SISF Unexpected REQ · 다른 XID 7EA4B20B |
| 07:35:22.287 | Et0/2 EXCESSCOLL |
| 07:35:27.434 | SISF Unexpected REQ for XID AFE9D134 attached to a REP |
| 07:35:29.063–29.067 | VLAN 20 Et0/1 Loop Guard 차단 및 해제 |
| 07:35:34.095–34.097 | VLAN 10 Et0/0 Loop Guard 차단 및 해제 |

차단과 해제의 로그 시각 차이는 BPDU 미수신 기간을 나타내지 않는다. VLAN 10 외에 VLAN 20·30에도 Loop Guard 이력이 있다. L2 루프, 중복 중계 또는 특정 구현 결함은 아직 확정할 수 없다.

#### PC-User Address and Routes

```text
pc-user:~$ ip addr show eth0
    link/ether 52:54:00:f7:d7:f7 brd ff:ff:ff:ff:ff:ff
    inet 10.10.10.101/24 brd 10.10.10.255 scope global eth0
       valid_lft forever preferred_lft forever
pc-user:~$ ip route
default via 10.10.10.1 dev eth0 metric 202
10.10.10.0/24 dev eth0 proto kernel scope link src 10.10.10.101
```

단말 MAC은 Frame 4956의 chaddr와 일치한다. 세 번째 조회에서도 RX 407,191개, TX 108개로 변화가 없었다. 실제 임대 시간은 DHCP ACK의 Option 51이나 서버 임대 기록에서 별도로 확인한다.

#### SVC1 Capture Limit and Follow-Up

**관측 범위**  실습자에 따르면 SVC1 측 캡처도 5,000프레임에 도달해 이후 구간을 볼 수 없었다. 이 숫자는 전체 캡처 건수다. 같은 XID의 Discover 수, 중계 횟수, ACK 유무는 아직 확인되지 않았다. PC-User의 주소 할당 성공 판정은 유지한다.

1. 양쪽 원본을 보존한다. SVC1 캡처에서 `dhcp.hw.mac_addr == 52:54:00:f7:d7:f7 && dhcp.option.dhcp == 5`로 다른 XID의 ACK도 찾는다. 해당 단말의 응답 주소와 XID를 대조한다.
2. `dhcp.id == 0xafe9d134`로 기존 요청의 목적지, UDP 포트와 giaddr를 확인한다. 서버의 dnsmasq 기록에서 같은 MAC의 임대 및 응답을 대조한다.
3. 재캡처가 필요하면 SVC1–Access2 Et0/2에서 CML BPF `src host 10.10.20.10 and udp src port 67`로 서버 응답만 수집한다. 이 방법은 Discover와 Request도 제외하므로 전체 DORA 검증용 원본과 구분한다.

[CML 2.11 캡처 한도 및 BPF 설정](https://developer.cisco.com/docs/modeling-labs/running-a-packet-capture/)

#### VLAN 10 DORA Recapture (XID 0x3e38ed0c)

**네 메시지 유형 확인.** Frame 1의 Release는 별도 거래다. 이전 SISF 오류의 XID 0xafe9d134와 이번 XID도 다르므로, 이번 ACK로 이전 거래의 성공을 판정하지 않는다. 아래 표는 재캡처 화면에서 각 유형의 첫 프레임을 정리한 것이다.

| Stage | Frame | Relative Time (s) | Source → Destination |
| --- | ---: | ---: | --- |
| Discover | 2 | 2.906527 | 0.0.0.0 → 255.255.255.255 |
| Offer | 5 | 5.917567 | 10.10.10.2 → 10.10.10.101 |
| Request | 9 | 5.920564 | 0.0.0.0 → 255.255.255.255 |
| ACK | 24 | 5.929992 | 10.10.10.2 → 10.10.10.101 |

첫 Discover부터 첫 ACK까지 약 3.023465초가 걸렸다. Frame 2와 3의 Discover 간격이 3.007327초이며, Frame 3부터 첫 ACK까지는 16.138 ms다. 첫 요청에 응답이 늦어진 이유는 확인되지 않았다.

**반복 관측**  Frame 2–24의 23개 중 Discover 9개, Offer 9개, Request 4개, ACK 1개가 보인다. Frame 5와 7에서 각각 Core1(.2)과 Core2(.3)의 SVI 주소를 출발지로 하는 Offer가 관측되었다. Frame 9 뒤에도 Discover가 보이고 Frame 24 뒤에는 Offer가 보인다. 두 코어의 단말 방향 응답이 확인됐지만 서버 수, 반복 발생 지점과 원인은 목록만으로 결정할 수 없다.

![VLAN 10 재캡처 · 동일 XID의 DORA와 반복 메시지](images/02-b-dhcp-v10-dora.webp)

#### Full PCAPNG Analysis — DHCP DORA.pcapng

**VLAN 10 DORA 및 임대 옵션 확인. 반복 원인은 조사 중이다.** 파일의 단일 캡처 인터페이스에서 13.422436초 동안 기록된 9,553프레임을 전수 분석했다. Frame 1은 별도 XID 0x26611c08의 Release다. 나머지 9,552개는 모두 0x3e38ed0c이며 chaddr는 52:54:00:f7:d7:f7이다. UDP 68→67과 67→68만 있고 Relay–서버 간 67→67은 없다. 단말 측 패킷으로 해석하며 물리 링크 이름은 파일만으로 특정하지 않는다.

| Type | Total | First → Last Frame | After First ACK | Byte-Distinct Frames |
| --- | ---: | --- | ---: | ---: |
| Discover | 8,516 | 2 → 9553 | 8,507 | 2 |
| Offer | 974 | 5 → 9525 | 965 | 974 |
| Request | 23 | 9 → 136 | 19 | 1 |
| ACK | 39 | 24 → 137 | 38 | 39 |

**응답 경로**  각 응답에서 IPv4 출발지와 giaddr가 일치했고 hops는 1이었다. 서버 식별자(Option 54)는 모두 10.10.20.10이었다. 두 중계 주소를 별도 DHCP 서버로 계산하지 않는다.

| giaddr | Offer | ACK | Total |
| --- | ---: | ---: | ---: |
| 10.10.10.2 (Core1) | 573 | 20 | 593 |
| 10.10.10.3 (Core2) | 401 | 19 | 420 |

**임대 조건**  Request 23개의 Option 50은 10.10.10.101, Option 54는 10.10.20.10이었다. 모든 Offer와 ACK의 yiaddr는 10.10.10.101, 서브넷 마스크는 /24, Router(3)는 10.10.10.1이다. 임대(51) 86,400초, T1(58) 43,200초, T2(59) 75,600초로 각각 24시간, 12시간, 21시간이다. ACK 39건은 서로 다른 임대 39개를 뜻하지 않는다.

**반복 패턴과 해석**

- Frame 2는 secs=0이다. Frame 3을 포함한 나머지 Discover 8,515개는 secs=3으로 Ethernet 헤더부터 끝까지 동일하다. 두 유형의 차이는 secs와 UDP 체크섬뿐이다. Request 23개도 바이트 단위로 동일하다.
- Frame 137(5.984775초)이 마지막 ACK다. 이후 마지막 프레임까지 7.437661초 동안 Discover 8,489개와 Offer 927개가 더 기록됐고 Request와 ACK는 없었다. 마지막 프레임도 Discover여서 반복 종료 시점은 미확인이다.
- Core1의 Offer 573개와 Core2의 Offer 401개는 각각 같은 출발지 안에서 IPv4 ID가 모두 달랐다. 동일 패킷의 단순 표시 중복만으로 전체 현상을 설명할 수 없다. 단말이 8,516번 송신했는지, 반복이 어디서 시작했는지 또는 서버가 몇 번 응답했는지는 이 파일로 확정할 수 없다.
- 이전 XID 0xafe9d134의 SISF 로그와 이번 거래를 구분한다. SVC1 링크에서 이번 XID의 67→67 패킷을 giaddr별로 집계한 뒤 서버 전후의 반복 규모를 비교한다. 같은 시각 Access1 로그에서 3E38ED0C를 찾는다.

### 02-D. SVC1–Access2 Et0/2 Relay Path

**Additional Evidence**

- [서버 측 원본 (88,153 frames)](captures/02-d-dhcp-svc1-access2.pcap.gz)

**판정**  두 코어의 DHCP 중계와 SVC1의 ACK 송신을 확인하였다. 대량 반복도 서버 링크에서 관측되었다. 증폭이 시작된 위치와 해당 시점의 SISF 동작은 미확정이다.

#### Comparison Scope

두 파일의 클라이언트 주소는 52:54:00:f7:d7:f7이다. 기록된 시작 시각과 XID가 다르므로 같은 거래의 전후 패킷 수를 비교하거나 증폭 배율을 계산할 수 없다.

| 2026-12-23 · KST | First Packet Time | Capture Duration | XID Except Release |
| --- | --- | --- | --- |
| PC-User 측 | 16:55:29.195 | 13.422초 | 0x3e38ed0c |
| SVC1 측 | 17:08:51.937 | 37.978초 | 0x8ba4ec69, 0x4f736e0b |

#### Server-Side Packet Counts

총 88,153프레임 중 첫 프레임은 별도의 Release(0xa5bf2078)다. 나머지 88,152건은 모두 UDP 67→67, DHCP hops 1이다.

| XID | giaddr | Discover | Offer | Request | ACK |
| --- | --- | ---: | ---: | ---: | ---: |
| 0x8ba4ec69 | 10.10.10.2 | 30,595 | 21,255 | 1 | 0 |
| 0x8ba4ec69 | 10.10.10.3 | 20,751 | 15,536 | 0 | 0 |
| 0x4f736e0b | 10.10.10.2 | 3 | 3 | 1 | 1 |
| 0x4f736e0b | 10.10.10.3 | 2 | 2 | 1 | 1 |
| 합계 | 양쪽 코어 | 51,351 | 36,796 | 3 | 2 |

**대량 반복 거래 — 원본 Frame 2–88139.** 약 16.79초 동안 Discover 51,346건과 Offer 36,791건이 관측되었다. Frame 42439에서 10.10.10.101을 요청했지만 같은 XID의 ACK는 파일에 없다. 각 giaddr별 Discover의 DHCP 본문은 한 가지이고 secs는 모두 0이다. 반면 IPv4 ID는 Core1 경유 27,848종, Core2 경유 20,751종이었다. 단순히 한 프레임을 반복 표시한 현상으로 전체를 설명할 수 없다. 서버가 수신한 개별 요청의 처리 여부는 로그 대조가 필요하다.

**ACK 확인 거래 — 원본 Frame 88140–88153.** Frame 88150과 88151에서 두 코어가 각각 Request를 전달했다. SVC1은 Frame 88152와 88153에서 각 giaddr로 ACK를 송신했다. 두 ACK 모두 서버 10.10.20.10, yiaddr 10.10.10.101/24, Router 10.10.10.1, 임대 86,400초다. 단말 수신 여부는 이 서버 측 캡처만으로 확정하지 않는다.

| Original Frame | IP Source / giaddr | Ethernet Source | IPv4 ID | TTL |
| --- | --- | --- | --- | ---: |
| 88140 | 10.10.10.2 | aabb.cc80.0100 | 0x768e | 255 |
| 88141 | 10.10.10.2 | aabb.cc80.0300 | 0x768e | 254 |
| 88142 | 10.10.10.3 | aabb.cc80.0300 | 0x70de | 255 |

첫 두 프레임은 509 µs 간격이며 Ethernet 출발지, TTL, IPv4 헤더 체크섬만 다르다. 같은 중계 패킷이 추가 L3 전달을 거쳐 다시 관측된 정황이다. 세 번째 프레임은 Core2가 자체 giaddr를 사용한 별도의 중계다. TTL 254인 Discover는 전체 파일에서 한 건이므로 이를 첫 거래의 대량 반복 원인으로 일반화하지 않는다.

[성공 거래 14프레임 발췌 PCAP](captures/02-d-dhcp-svc1-success-excerpt.pcap) · 발췌본 1–14번은 원본 88140–88153번에 순서대로 대응한다. 원본에서 Wireshark 표시 필터 `dhcp.id == 0x4f736e0b`로 재현할 수 있다.

### 02-E. Access Loop Guard Logs and SVC1 Capture

**판정**  두 스위치의 Core1 방향에서 VLAN 10 차단이 거의 동시에 발생했다. 대량 반복 종료와 시각이 가깝지만 인과관계는 미확정이다.

2026-12-23 PCAP 시각은 UTC로 변환했다. 장비 로그는 표시 시각을 그대로 사용하였다. 장비가 UTC이고 캡처 호스트와 동기화됐다는 가정에서만 아래 시차가 유효하다.

| Time | Evidence | Observation |
| --- | --- | --- |
| 08:08:54.517 | SVC1 #2 | 8BA4EC69 최초 Discover |
| 08:08:59.244 / .245 | Access1 / Access2 | Et0/0 VLAN 30 차단 후 각각 19 ms, 33 ms 만에 해제 |
| 08:09:03.415 | SVC1 #42439 | 해당 XID의 유일한 Request |
| 08:09:11.280 / .282 | Access2 / Access1 | Et0/0 VLAN 10 차단 |
| 08:09:11.306 | SVC1 #88139 | 8BA4EC69 마지막 Offer. 같은 XID의 ACK는 관측되지 않음 |
| 08:09:13.282 | 양쪽 Access | Et0/0 VLAN 10 차단 해제 |
| 08:09:26.899–29.914 | SVC1 #88140–88153 | 새 XID 4F736E0B에서 ACK 2건 확인 |

두 Et0/0은 각각 Core1 Et0/0과 Et0/1에 연결된다. 앞선 07:55:44에도 양쪽 Et0/0에서 VLAN 99 차단이 1 ms 차이로 시작돼 약 6초간 지속되었다. 반대편 Et0/1에서도 07:55:57.574에 양쪽 VLAN 10 차단이 기록되었다. Core1과 공통 가상화 환경 양쪽을 조사한다. Access1의 08:09:13.297 VLAN 99 차단은 발췌에 해제 기록이 없어 현재 상태를 별도로 확인해야 한다.

**SISF 대조**  제공된 양쪽 로그에 8BA4EC69와 4F736E0B는 없다. 두 발췌 모두 성공 거래 시각까지 기록이 이어지지 않아 오류 부재를 단정할 수 없다. Access1의 3E38ED0C는 이전 PC-User 캡처와 일치한다. 4606B92A는 두 장비에서 5 ms 간격으로 기록된 별도 거래다.

**후속 확인**  네 스위치의 시계와 차단 상태 및 Core 로그는 02-F와 02-G에 기록하였다. 재발 시 양쪽 Access의 Core1 방향 링크에서 VLAN 10 BPDU 간격과 DHCP를 동시 기록해 송신 공백과 수신 처리 지연을 구분한다.

### 02-F. Core1 Link Interruption and Core2 Root Guard

**판정**  VLAN 10에서 Access 두 대와 Core2가 Core1 방향 포트를 거의 동시에 차단했다. Core1의 BPDU 송신과 세 링크의 전달·수신을 우선 점검한다. 실제 L2 루프 발생 여부와 DHCP 반복의 최초 원인은 미확정이다.

#### Event Correlation

2026-12-23 두 Core의 시각은 UTC로 표시됐고 시간 출처는 hardware calendar였다. Access 및 캡처 호스트와의 시계 오차를 측정하지 않았으므로 아래 순서는 기록 시각 기준이다.

| Time | Observation | Interpretation |
| --- | --- | --- |
| 08:08:54.517 | SVC1의 첫 중계 Discover | XID 8BA4EC69 |
| 08:08:54.530–.531 | Core2 Et1/0 및 Core1 Et0/2 EXCESSCOLL | 서로 다른 Po1 멤버다. 이후에도 반복되어 DHCP에만 나타난 현상으로 보기 어렵다. |
| 08:08:59.244–.245 | VLAN 30에서 Core2 Po1과 양쪽 Access Et0/0이 Loop Guard로 차단 | 세 링크가 모두 Core1 방향이다. |
| 08:09:05.261–.281 | VLAN 20 Core2 Po1 차단 및 해제. .271에 Core2 Et0/1이 Access2의 superior BPDU를 수신해 Root Guard로 차단 | 해당 VLAN에서 Core2가 Access2 쪽 경로를 더 우수하다고 판단한 시점이다. |
| 08:09:11.280–.284 | VLAN 10에서 Access2 Et0/0, Access1 Et0/0, Core2 Po1 순으로 차단 | 세 장비의 기록 시각 범위는 4 ms다. |
| 08:09:11.290 | Core2 Et0/0이 Access1의 superior BPDU를 수신해 차단 | VLAN 20에서 발생했다. VLAN 10과 구분한다. |
| 08:09:11.306 | SVC1에서 8BA4EC69의 마지막 Offer 관측 | 최초 차단 기록과 약 26 ms 차이다. |
| 08:09:13.282 | 세 포트 모두 VLAN 10 차단 해제 | 약 2초 후 복구했다. |
| 08:09:13.301–.303 | Core2 VLAN 30 Po1 Loop Guard 및 Et0/1 Root Guard 차단 | 다른 VLAN에서도 경로 불안정이 관측되었다. |

#### Diagnostic Scope and Follow-Up

- 08:16:38경 두 Core 모두 CPU 5초 0%, 1분 0%, 5분 1%이며 inconsistent 포트는 0개였다. 분 단위 CPU 이력의 8분 전 열은 Core1 최대 28%, Core2 최대 25%다. 지속적인 CPU 포화 근거는 없으며 순간적인 처리 지연과 가상화 호스트의 스케줄링 지연은 판단할 수 없다.
- 제공된 Core 로그에서 MACFLAP과 SISF 오류는 확인되지 않았다. 일부 차단·해제 기록은 짝이 없어 개별 차단 시간을 모두 복원할 수 없다.
- 재발 시 Core1의 Access 방향 두 링크 및 Po1의 양쪽 물리 멤버에서 VLAN 10 BPDU와 DHCP를 동시에 기록한다. 정상 시 Hello 간격 2초와 비교하고 세션별 최초 반복 시점을 찾는다. 보호 기능은 유지한다.

### 02-G. VLAN 10 Recovery State and Transitions

**판정**  조회 시점에 네 스위치 모두 inconsistent 포트가 0개였다. 두 Access에서 Core1(aabb.cc00.0100)이 Root이고 토폴로지 변경 플래그는 해제돼 있었다.

| Item | Access1 | Access2 |
| --- | --- | --- |
| 장비 시각 UTC · hardware calendar | 08:18:39.695 | 08:18:39.737 |
| VLAN 10 변경 누계 / 마지막 변경 | 15회 / 9분 35초 전 Et0/0 | 15회 / 9분 35초 전 Et0/0 |
| Et0/0 · Root FWD, cost 100 | FWD 전환 8회, BPDU 수신 7,769 | FWD 전환 7회, BPDU 수신 7,773 |
| Et0/1 · Altn BLK | FWD 전환 6회, BPDU 수신 7,796 | FWD 전환 6회, BPDU 수신 7,791 |

양쪽 모두 예비 포트가 과거에 실제로 전달 상태로 전환되었다. 누적 횟수만으로 이번 거래 중 어느 시점에 전환됐는지, 두 포트가 동시에 전달했는지 알 수 없다. Access1의 PC-User 연결 Et0/2는 FWD 전환 1회, BPDU 수신 0건이다.

시계 조회 시각에서 9분 35초를 빼면 약 08:09:05 UTC다. 시계 조회 이후 상세 명령 실행까지 걸린 시간이 빠진 추정치다. 08:09:11 VLAN 10 차단과 초 단위로 일치한다고 판단하지 않는다. 다음 수집 시 상세 명령 전후에 시각을 기록하고 두 Core의 VLAN 10 변경 출처와 대조한다.

### 02-H. Access1–Core1 DHCP Repetition and BPDU Sequence

**판정**  이번 링크에서는 Discover 대량 반복이 VLAN 10의 BPDU 공백보다 먼저 관측되었다. 반복이 BPDU 공백을 일으켰는지, 다른 구간에서 문제가 먼저 발생했는지는 미확정이다.

[트렁크 원본 PCAP](captures/02-h-dhcp-access1-core1.pcap.gz) · 2026-12-23 09:26:23.114–09:27:54.085 UTC · 70,645프레임. 02-D와 별도 재현이다. 같은 캡처 안에서 순서를 비교했으므로 장비 간 시각 보정이 필요 없다.

| VLAN 10 XID | Discover | Offer | Request | ACK |
| --- | ---: | ---: | ---: | ---: |
| 0xf1486313 | 56,981 | 13,142 | 5 | 0 |
| 0x7351846a | 1 | 2 | 1 | 2 |

VLAN 20의 중계 프레임과 별도 Release는 표에서 제외했다. 첫 거래의 Discover 56,980건은 #231과 캡처 바이트 전체가 같다. #14645만 secs가 0에서 3으로 바뀌고 UDP 체크섬이 달라졌다. 최초 프레임과 같은 사본은 그 뒤에도 계속 관측되었다. 두 번째 거래의 두 ACK는 모두 서버 식별자 10.10.20.10과 할당 주소 10.10.10.101을 담고 있다.

| UTC | Frame | Observation |
| --- | --- | --- |
| 09:27:05.130968 | 223 | 반복 직전 Core1 VLAN 10 BPDU |
| 09:27:06.440159 | 231 | 첫 Discover. #234와 #235에서 동일 프레임 반복 |
| 09:27:07.130382–15.149818 | 3854, 13420, 21921, 30823, 40384 | Core1 VLAN 10 BPDU가 약 2초 간격으로 계속 보임. #40384 앞까지 Discover 34,465건 |
| 09:27:21.153018 | 70430 | 직전 Core1 VLAN 10 BPDU 이후 6.003200초 경과 |
| 09:27:21.157986 | 70452 | 마지막 반복 Discover. BPDU 재관측 약 5 ms 뒤 |
| 09:27:21.414720–21.418719 | 70459, 70460 | VLAN 10에서 Access1과 Core1 순으로 TC 비트가 설정된 BPDU 관측 |
| 09:27:28.796014–28.809119 | 70501–70506 | 새 XID에서 양쪽 코어를 경유한 Offer와 ACK 확인 |

Core1의 VLAN 30과 99도 약 6초, VLAN 20은 최대 약 4초의 BPDU 간격을 보였다. 캡처 누락, 전송 지연, 송신 중단을 단일 링크에서 구분할 수 없다. TC 비트만으로 Loop Guard 작동을 확정할 수도 없다.

**Wireshark 재현**  첫 필터로 VLAN 10의 Core1 BPDU만 표시하고 표시 프레임 간 시간 차이를 확인한다. 두 번째 필터는 반복 거래, 세 번째는 ACK가 관측된 거래다.

```text
stp && vlan.id == 10 && eth.src == aa:bb:cc:00:01:00
vlan.id == 10 && dhcp.id == 0xf1486313
vlan.id == 10 && dhcp.id == 0x7351846a
```

**후속 확인**  네 장비의 09:27 UTC 로그에서 F1486313, 7351846A 및 보호 기능 이벤트를 대조한다. 같은 거래의 PC-User eth0 송신 전용 캡처와 Access1 양쪽 업링크를 비교하면 최초 반복 위치를 좁힐 수 있다.

### 02-I. BFD and OSPF Changes During DHCP Repetition

**Additional Evidence**

- [DHCP 반복 재현 중 네 스위치의 이벤트 로그](images/02-i-dhcp-bfd-stp-event-logs.png)

**판정**  02-H 재현 중 Core1–Core2와 Core1–Edge에서 OSPF 인접 관계가 내려갔다가 FULL로 복구되었다. 장애 주입 없이 관측된 사건으로 기록한다. 경로 전환과 실제 패킷 손실을 측정하는 05 시험은 별도로 진행한다.

2026-12-23 UTC 기준으로 네 스위치의 필터 로그와 02-H 트렁크 캡처를 대조하였다. 장비 간 시계 오차가 확인되지 않아 밀리초 단위 선후관계는 같은 장비 내에서 해석한다.

| Link / Device | OSPF FULL → DOWN | LOADING → FULL | Elapsed Log Time |
| --- | --- | --- | ---: |
| VLAN 100 / Core1 | 09:27:15.803 | 09:27:18.614 | 2.811초 |
| VLAN 100 / Core2 | 09:27:15.808 | 09:27:18.622 | 2.814초 |
| Et0/3 → Edge / Core1 | 09:27:19.952 | 09:27:23.707 | 3.755초 |

- 09:27:06.440에 XID F1486313 반복이 시작되었다. 06.448–06.491에 네 스위치에서 EXCESSCOLL이 기록되었다. 이 로그만으로 물리 충돌 여부를 판단할 수 없다.
- 09:27:15.452 Access2에서 같은 XID의 SISF 오류가 발생했다. 마지막 Request 관측은 15.389858이다. 오류 기록은 최초 Discover보다 약 9초 늦었다.
- 09:27:15.801 Core1 VLAN 100 BFD의 사유는 ECHO FAILURE, 15.802 Core2는 RX DOWN이었다. 두 장비 모두 OSPF 사유는 BFD node down이다. Core2 Po1의 VLAN 100 Loop Guard 차단은 18.522–18.543으로 해당 인접 관계가 이미 내려간 뒤였다.
- 09:27:19.952 Core1의 Edge 이웃 10.255.10.3이 BFD node down으로 내려갔다. 제공된 Core1 로그에 이 링크의 세부 BFD 진단은 없다.
- VLAN 10 Loop Guard는 Core2 Po1에서 21.149–21.152, Access1 Et0/0에서 21.150–21.153으로 각각 약 3 ms 유지되었다. 이는 BPDU 관측 간격 6.0032초와 구분된다. Access2에는 VLAN 10 해제만 보여 차단 시간을 계산할 수 없다. 21.153018에 VLAN 10 BPDU가 다시 보였고 21.157986에 마지막 반복 Discover가 기록되었다.
- 두 OSPF 구간의 DOWN 시간은 기록상 겹치지 않는다. 대체 경로 사용, 사용자 통신 단절, VLAN 10 차단에 의한 반복 종료는 현재 자료로 입증되지 않았다.

### 02-J. Edge BFD and OSPF State

**판정**  09:27 사건에서 Edge의 Core1 방향 세션만 재수립되었다. Core2 방향 BFD는 해당 구간을 포함해 1시간 29분 이상 유지되었다. 조회 시 두 링크 모두 BFD Up, OSPF FULL이었다.

| Edge Observation | Et0/0 → Core1 | Et0/1 → Core2 |
| --- | ---: | ---: |
| 이웃 IP | 10.10.255.0 | 10.10.255.2 |
| 09:27 BFD Down 사유 | DETECT TIMER EXPIRED | Down 기록 없음 |
| BFD Uptime | 00:07:27 | 01:29:05 |
| Control 수신 최대 간격 | 3,009 ms | 2,656 ms |
| Echo 수신 최대 간격 | 3,567 ms | 575 ms |
| Echo 송신 최대 간격 | 3,268 ms | 305 ms |
| Echo 수신 평균 간격 | 267 ms | 267 ms |

#### Edge Et0/0 Log Sequence

- 09:27:20.747 BFD 감지 타이머가 만료되고 OSPF 이웃 10.255.10.1이 FULL에서 DOWN으로 전환되었다.
- 09:27:20.754 BFD UP 로그가 기록되었다. 7 ms는 두 상태 로그의 간격이며 장애 감지 시간은 알 수 없다.
- 09:27:23.706 OSPF가 FULL로 복귀했고 OSPF의 BFD 세션 생성 로그가 기록되었다. Edge에서 측정한 OSPF 복구 시간은 2.959초다. 같은 링크의 Core1 측 기록은 3.755초다.

양쪽 링크의 Control 최소 송수신 간격은 1초, 배수는 3, Echo 간격은 300 ms다. Core1 방향 Control 수신 최대 간격은 3초를 넘었지만 최대값에 발생 시각이 없어 특정 패킷 공백과 연결할 수 없다. Edge의 로그에는 DETECT TIMER EXPIRED가 기록되었다. 02-I의 ECHO FAILURE는 Core1의 VLAN 100에서 발생했다.

**해석과 다음 검증**  재수립된 두 인접 관계의 공통 장비는 Core1이다. Edge Et0/0의 Echo 송신 간격에도 큰 편차가 있어 Core1 단독 장애로 단정하지 않는다. 당시 대체 경로 사용 및 손실 여부는 미측정이다. 재현 전 Core1의 BFD 통계와 인터페이스 카운터를 보존한다. 이후 동일 거래에서 PC-User 송신과 Access1 두 업링크를 동시 수집해 반복이 처음 나타나는 구간을 좁힌다.

## 03. Inter-VLAN Routing and PAT

### 03-A. PC-User to SVC1 Connectivity

**Additional Evidence**

- [Core1 Connected Route 및 SVI 상태](images/03-a-connected-routes-svi.webp)

**CLI 기능 검증 통과.** VLAN 10의 PC-User에서 VLAN 20의 SVC1로 보낸 ICMP Echo 요청 5건에 모두 응답이 왔다. 평균 왕복 시간은 2.277 ms였다.

```text
pc-user:~$ ping -c 5 10.10.20.10
5 packets transmitted, 5 packets received, 0% packet loss
round-trip min/avg/max = 2.072/2.277/2.497 ms
```

Core1의 `show ip route connected`와 `show ip interface brief` 확인 결과

| SVI | Connected Route | SVI Address | State |
| --- | --- | --- | --- |
| Vlan10 | 10.10.10.0/24 | 10.10.10.2 | up/up |
| Vlan20 | 10.10.20.0/24 | 10.10.20.2 | up/up |

이번 시험은 CLI로 범위를 한정했다. 양단 패킷 캡처를 통한 MAC 주소, TTL, ICMP 식별자 및 시퀀스 비교는 수행하지 않았다.

### 03-B/C. Concurrent Users and Guest PAT

**Additional Evidence**

- [Edge PAT 변환 두 건 및 NAT 통계](images/03-b-pat-translations.png)

**Edge 변환 검증 통과.** 두 단말이 ISP 루프백 192.0.2.1로 보낸 ICMP에 대해 Edge가 외부 주소 203.0.113.1을 공유하는 동적 변환 두 건을 동시에 유지했다. 아래 숫자는 ICMP 식별자다.

| Test | Inside local | Original ID | Inside global | Translated ID | NAT-INSIDE |
| --- | --- | ---: | --- | ---: | --- |
| 03-B · PC-User | 10.10.10.101 | 18015 | 203.0.113.1 | 1024 | seq 10 · 1 match |
| 03-C · PC-Guest | 10.10.30.194 | 14781 | 203.0.113.1 | 1025 | seq 20 · 1 match |

Edge의 `show ip nat statistics`에서 Inside는 Et0/0·Et0/1, Outside는 Et0/2다. NAT-INSIDE 기반 Et0/2 overload 매핑의 refcount는 2였다. 활성 변환 2건은 모두 동적이며 Hits 40, Misses 0, CEF Translated 40으로 표시되었다.

**03-C 종단 통신 통과.** PC-Guest는 192.0.2.1에서 10/10 응답을 받았다. 손실률은 0%, 평균 RTT는 2.503 ms였다. 03-B PC-User는 12월 22일 v2에서 ISP 응답 성공이 보고되었다. 12월 23일 변환표와 함께 수행한 10회 시험의 수신 수는 미기록이다. 양단 PCAP 대조는 생략했다.

### 03-D. Server and Management VLAN PAT Exclusion

**Additional Evidence**

- [PAT 허용 VLAN 10, 30](images/03-d-nat-inside-acl.png)

2026-12-23 사용자는 SVC1과 PC-Admin에서 ISP 루프백 192.0.2.1 대상 통신이 모두 실패했다고 보고했다. Edge의 NAT-INSIDE 표준 ACL은 다음과 같다.

| Sequence | Permitted Source | Matches |
| --- | --- | ---: |
| 10 | 10.10.10.0/24 | 2 |
| 20 | 10.10.30.0/24 | 2 |

VLAN 20 및 99는 NAT 매핑 선택 대상에 포함되지 않는다. 실제 외부 응답 실패는 기대한 정책 결과와 일치한다. 이 시험의 동시 NAT 변환표, ISP 반환 경로 및 WAN 패킷은 미수집이다. 따라서 NAT ACL에 의한 패킷 폐기나 WAN 송신 차단으로 판정하지 않는다.

## 04. ACL and Management Services

### 04-A. Guest Isolation and ISP Reachability

**Additional Evidence**

- [Core1 Guest ACL 전후 카운터](images/04-a-core1-guest-acl.png)
- [Core2 Guest ACL 전후 카운터](images/04-a-core2-guest-acl.png)
- [Guest 내부망 실패 및 ISP 성공](images/04-a-guest-ping.png)

**통과.** PC-Guest에서 각 목적지로 ICMP Echo 요청을 3회씩 보냈다. 내부 세 주소로 보낸 9건 모두 응답이 없었고 Core1의 GUEST-ISOLATION seq 30 차단 건수가 9건 증가했다. ISP 루프백은 모두 응답했다.

| Destination | Address | Received / Sent | Status |
| --- | --- | ---: | --- |
| PC-User | 10.10.10.101 | 0/3 | 차단 |
| SVC1 | 10.10.20.10 | 0/3 | 차단 |
| PC-Admin | 10.10.99.10 | 0/3 | 차단 |
| ISP 루프백 | 192.0.2.1 | 3/3 | 허용 · 평균 2.293 ms |

두 Core에서 시험 전후 `show ip access-lists GUEST-ISOLATION`을 비교하였다. 매치 수 미표시는 0으로 읽었다.

| Rule | Core1 전 → 후 | Core2 전 → 후 |
| --- | ---: | ---: |
| 30 · 10.10.30.0/24 → 10.0.0.0/8 차단 | 0 → 9 (+9) | 0 → 0 |
| 40 · 나머지 Guest IP 트래픽 허용 | 8,420 → 8,470 (+50) | 7,646 → 7,682 (+36) |

seq 10·20의 DHCP 예외가 seq 30보다 먼저 적용된다. seq 40은 여러 흐름을 합산하므로 ISP ping 성공은 단말 응답으로 판정했다. Core2의 seq 30은 이번 시험에서 증가하지 않아 장애 전환 후 동일 차단 여부는 별도 검증 대상이다.

### 04-B. SSH and Service Configuration

12월 21일 구축 기록에서 PC-Admin의 Core1·Core2·Access1·Access2·Edge SSH 성공과 Core1의 비관리 주소 두 곳에 대한 접속 거부를 확인하였다. PC-User 출발 거부는 별도 항목이다. 12월 22일 v2 Import 직후 Core1은 키가 없어 SSH Disabled로 표시되었다. 08-A에서 Core1의 4096비트 RSA 키 및 SSH v2 활성화를 확인하였다. 키 생성 시점은 미기록이다.

v2 YAML의 다섯 장비에 SSH 전용 VTY, SSH-MGMT-EXT 인바운드 ACL, HTTP·HTTPS 비활성화 및 일부 UDP 전달 제외가 설정돼 있다. SSH 허용 출발지는 10.10.99.10이며 목적지는 장비별 관리 주소다. 08-A에서 Core1의 SSH 활성화를 확인했고 04-C에서 Admin 허용 및 User 거부를 확인하였다. 서비스 자체가 꺼진 상태의 실패는 ACL 증거에서 제외한다.

### 04-C. SSH Access After Restart

**Additional Evidence**

- [PC-User SSH 접속 거부](images/04-c-user-ssh-denied.png)
- [PC-Admin SSH 로그인 성공](images/04-c-admin-ssh-allowed.png)

**Core1 관리 접근 정책 기능 검증 통과.** 2026-12-23 현재 v2에서 같은 목적지로 대조하였다.

| Source Host | Command | Observed Result |
| --- | --- | --- |
| PC-Admin | ssh admin@10.10.99.2 | 인증 성공, Core1 EXEC 프롬프트 확인 후 exit |
| PC-User | ssh -o ConnectTimeout=5 admin@10.10.99.2 | TCP 22 Connection refused |

Core1 SSH 서비스가 활성화된 상태에서 허용 단말과 비허용 단말을 대조하였다. 최초 연결 시 호스트 키 등록과 비양자내성 키 교환 경고가 표시됐으나 로그인은 성공했다. ACL 규칙별 hit count는 수집하지 않았다. 나머지 네 장비의 Admin 접속 성공은 12월 21일 구축 기록을 재사용하며, 현재 v2에서의 User 거부 개별 시험은 미수행이다. 

## 05. BFD and OSPF Failover

### 05-A. Core1–Edge Uplink Failure and Alternate Route

**장애 감지 및 RIB 우회 확인.** 2026-12-23 10:08 UTC 장애 시험에서 Core1의 Edge 방향 BFD 세션이 Down 상태로 전환되고 OSPF 이웃이 제거되었다. 장애 주입 시각과 실제 인터페이스 up/up 여부, 손실 적용 방법은 미기록이다.

| Item | Baseline (01-C) | Failure State |
| --- | --- | --- |
| Edge 방향 BFD | UP | DOWN, Et0/3 |
| Core2 방향 BFD | UP | UP, Vlan100 |
| OSPF Edge 이웃 | FULL | 제거 |
| OSPF Core2 이웃 | FULL | FULL |
| 기본 경로 | 10.10.255.1, Et0/3 | 10.10.255.5, Vlan100 |
| OSPF 기본 경로 유형 | E2, metric 1 | E2, metric 1, forward metric 11 |
| HSRP VLAN 10/20/30/99 | Core1 Active | Core1 Active, 우선순위 110 |

10:08:15.568에 BFD ECHO FAILURE, OSPF 등록 해제 및 OSPF 이웃 FULL → DOWN이 같은 밀리초에 기록되었다. 10:09:15.568에는 CEF 등록 세션 제거가 기록되었다. 앞선 09:27 사건(02-I/J)과 별개의 시험이다. 로그의 동일 시각은 BFD 감지 지연을 측정한 값이 아니다.

기본 경로가 Core2로 변경된 것은 확인하였다. 복구 상태는 05-B에 기록한다.

### 05-B. Core1–Edge Uplink Recovery

**BFD, OSPF 및 기본 경로 복귀 통과.** Core1에서 Edge와 Core2 방향 BFD가 모두 Up이고 OSPF 이웃 두 개가 FULL로 복귀했다.

| Item | During Failure | After Recovery |
| --- | --- | --- |
| Edge BFD | Down | Up (LD/RD 2/3) |
| Core2 BFD | Up | Up (LD/RD 1/2) |
| Edge OSPF | 이웃 제거 | FULL |
| 기본 경로 | 10.10.255.5 / Vlan100 | 10.10.255.1 / Ethernet0/3 |
| E2 forward metric | 11 | 10 |

- 10:11:44.644 OSPF LOADING → FULL 및 BFD 세션 생성
- 10:11:44.645 BFD UP
- OSPF Down(10:08:15.568)부터 FULL까지 209.076초. 장애를 유지한 시간도 포함하므로 복구 수렴 시간으로 사용하지 않는다.
- 장애 해제 시각, 연속 ping 손실·응답 및 실제 장애 감지 시간은 미확인이다. 라우팅 제어 평면의 장애 전환·복귀는 확인했으며 데이터 평면 연속성 판정은 유보한다.

## 06. HSRP Failover and Recovery

### 06-A. Core2 Role Takeover

**HSRP 및 STP 역할 전환 확인.** Core2의 `show standby brief`, `show spanning-tree root`, `show spanning-tree summary`, `show ip ospf neighbor` 결과를 기록하였다.

| VLAN | Core2 HSRP | VIP | STP Root ID |
| --- | --- | --- | --- |
| 10 | Active | 10.10.10.1 | 28682 / aabb.cc00.0300 |
| 20 | Active | 10.10.20.1 | 28692 / aabb.cc00.0300 |
| 30 | Active | 10.10.30.1 | 28702 / aabb.cc00.0300 |
| 99 | Active | 10.10.99.1 | 28771 / aabb.cc00.0300 |
| 100 | 해당 없음 | 해당 없음 | 32868 / aabb.cc00.0300 |

HSRP 우선순위 100, preempt 표시 P, Active local, Standby unknown이 네 그룹에서 확인되었다. Core2는 다섯 VLAN의 Root이며 root path cost 0이다. Et0/0·Et0/1은 VLAN 10/20/30/99에서 Desg FWD였다. STP summary상 VLAN별 차단 포트 1개가 있었고, VLAN 10 및 20의 상세 출력에서 Po1 Root BKN *LOOP_Inc를 확인하였다. 복구 후 inconsistent 상태 해제 여부를 확인한다.

Core2의 Edge 방향 OSPF 이웃 10.255.10.3은 Ethernet0/3에서 FULL 유지했다. PC-User 연속 ping 결과, 전환 시간 및 Core1 재기동 후 preempt 결과는 아직 미확인이다.

### 06-B. Core1 Role Restoration

**Additional Evidence**

- [Core1 재기동 후 HSRP/STP/LACP](images/06-b-core1-role-restoration.png)
- [Core2 역할 복귀 및 EtherChannel](images/06-b-core2-role-restoration.png)

**HSRP preempt 및 STP/LACP 복구 통과.** Core1 재기동 후 두 코어의 상태를 대조하였다.

| Item | Core1 | Core2 |
| --- | --- | --- |
| HSRP VLAN 10/20/30/99 | Active, 110, P | Standby, 100, P |
| VIP | 각 VLAN .1 유지 | 각 VLAN .1 유지 |
| STP VLAN 10/20/30/99/100 | Root, aabb.cc00.0100, cost 0 | Core1을 Root로 인식, cost 56, Po1 |
| STP inconsistent | 0 | 0 |
| EtherChannel | Po1(SU), LACP, Et0/2(P) Et1/0(P) | Po1(SU), LACP, Et0/2(P) Et1/0(P) |

06-A에서 관측한 Po1 loop-inconsistent가 해제되었다. Core1이 Stop/Start 이후 HSRP, STP 및 LACP의 기존 설정과 역할을 회복했으므로 08 설정 영속성에 이 증거를 재사용한다. 단말 연속 ping과 장애 시작·복구 시각은 미기록이다. OSPF/BFD 재기동 이후 상태는 08-A에 기록하였다.

## 07. Layer 2 Security

| Item | Status | Result |
| --- | --- | --- |
| DHCP Snooping | FAIL | 동적 바인딩 생성 및 통계 검증 실패 |
| Rogue DHCP Blocking | PENDING | 실제 차단 기능 미검증 |
| DAI / IP Source Guard | PENDING | 동적 바인딩 실패에 따른 적용 보류 |

기존 장애 분석과 조치 내역은 [Troubleshooting & Lessons Learned](../Documentation/Troubleshooting_and_Lessons_Learned.md)를 참조한다. DHCP 반복 및 제어 평면 변동 관련 추가 관측은 02-B~J에 기록하였다.

## 08. Configuration Persistence and Implementation Comparison

### 08-A. Core1 Stop/Start and Service State

**Core1 재기동 범위 통과.** 06-A/B의 Stop/Start 결과와 재기동 후 CLI 출력을 함께 사용한다.

| Item | After Restart |
| --- | --- |
| HSRP / STP / LACP | 06-B 정상 복귀 |
| OSPF | Core2 Vlan100 및 Edge Et0/3 양쪽 FULL |
| BFD | 10.10.255.1 및 10.10.255.5 모두 Up |
| SSH | Enabled, version 2.0 |
| RSA 호스트 키 | core1.campus.lab, 4096 bits |

SSH 키가 없는 새 YAML Import와 기존 노드 Stop/Start는 구분한다. 이번 출력에서 Core1의 키 존재 및 SSH 활성화를 확인하였다. 공개 문서에는 키 본문을 넣지 않는다. 재기동 후 실제 Core1 SSH 허용·거부는 04-C에서 확인하였다. 전체 랩 재기동 시 서비스 유지 여부는 확인하지 못했다. 별도 전체 재기동 시험은 미실시로 남긴다.

### 08-B. Multi-Vendor Implementation Comparison

[Containerlab 구축 기록](https://github.com/yurafumi/Network-Engineering-Portfolio/blob/main/Campus-Network-Containerlab/Documentation/Implementation_Guide.md)과 [CML 설계표](../README.md)를 대조하였다. 아래 Containerlab 결과는 가이드의 완료 표시 기준이다.

| Feature | Containerlab | CML |
| --- | --- | --- |
| 게이트웨이 | cEOS VRRP Master 전환 확인 | HSRP Active/Standby 전환 및 preempt 복귀 확인(06-A/B) |
| OSPF | 인접 및 경로 확인 | 01-C 정상, 02-I/J 재인접 관측, 05-A/B 우회 및 원래 경로 복귀 확인 |
| PAT | MikroTik RouterOS src-nat 변환 확인 | IOS NAT Overload, 03-B/C 동시 변환 확인 |
| Guest 격리 | cEOS 포트 ACL | Core의 GUEST-ISOLATION, 04-A 차단 카운터 +9 |

동일 조건의 손실·복구 시간 비교는 아직 없다. 플랫폼별 장애 시험 조건이 다른 상태에서 성능 순위를 매기지 않는다.

## Remaining Verification Scope

- DHCP Discover 대량 반복의 근본 원인 및 제어 평면 불안정의 인과관계(02-B~J).
- DHCP Snooping 동적 바인딩 실패, DAI/IP Source Guard 실제 적용 및 차단 검증. [기존 장애 기록](../Documentation/Troubleshooting_and_Lessons_Learned.md)을 재사용한다.
- BFD/OSPF 및 HSRP의 정량적인 장애 감지·수렴 시간과 단말 손실. Po1 단일 멤버 및 Transit SVI 단독 장애의 별도 시험.
- 전체 랩의 Stop/Start 후 모든 노드 서비스 유지, Core1 이외 현재 v2의 관리자 접속·User 거부 대조, Core2의 장애 중 Guest ACL 차단. 서버·관리 VLAN의 WAN 송신·반환 경로 대조 및 NAT 변환표.
- 멀티벤더 동일 조건 정량 비교. 아래 구현 비교는 기술 및 기능 비교로 사용한다.

이번 검증 단계에서는 위 추가 실험을 수행하지 않았다. 기존 증거 및 원본 캡처를 보존한다.

## Evidence Index

캡처와 이미지는 시험 ID에 따라 파일명을 부여하였다. 원본 이진 데이터는 변경하지 않았다. 일부 큰 PCAP은 무손실 gzip 압축으로 저장하였다. 압축 파일은 Wireshark에서 직접 열거나 압축 해제한 뒤 사용할 수 있다. SHA-256은 압축 전 원본 기준이다. 동일한 바이트의 캡처는 하나의 파일로 관리한다.

### Setup and Historical Screenshots

- [구축 중 서비스 및 포워딩 설정 스냅샷 (최종 검증 아님)](images/00-service-configuration-history.png)
- [CML 랩 목록](images/00-cml-lab-list.webp)

### Packet Capture Inventory

| Test | Capture | Scope | Original Filename |
| --- | --- | --- | --- |
| 01-E | [01-e-rapid-pvst.pcapng.gz](captures/01-e-rapid-pvst.pcapng.gz) | Rapid PVST+ 및 HSRP 혼재 캡처 (4,855 frames) | 01-Rapid-PVST.pcapng |
| 01-F | [01-f-lacp.pcapng](captures/01-f-lacp.pcapng) | LACP Slow Protocol (24 frames) | 02-LACP.pcapng |
| 01-G | [01-g-hsrp-hello-interface-state.pcapng](captures/01-g-hsrp-hello-interface-state.pcapng) | HSRP Hello / Interface State TLV (406 frames) | 03-HSRP hello.pcapng / 04-HSRP Interface State TLV.pcapng |
| 01-B | [01-b-ospf-transit.pcapng](captures/01-b-ospf-transit.pcapng) | VLAN 100 OSPF (26 frames) | 05-OSPF.pcapng |
| 01-B | [01-b-bfd-transit.pcapng](captures/01-b-bfd-transit.pcapng) | VLAN 100 BFD (1,080 frames) | 06. BFD.pcapng |
| 01-E | [01-e-stp-access1-core1.pcapng](captures/01-e-stp-access1-core1.pcapng) | Access1–Core1 BPDU (456 frames) | 07. STP-access1-core1.pcapng |
| 01-E | [01-e-stp-access1-core2.pcapng](captures/01-e-stp-access1-core2.pcapng) | Access1–Core2 BPDU (320 frames) | 07. STP-access1-core2.pcapng |
| 01-G | [01-g-hsrp.pcapng](captures/01-g-hsrp.pcapng) | 양쪽 Core HSRP (2,387 frames) | 08.HSRP.pcapng |
| 02-B | [02-b-dhcp-dora.pcapng.gz](captures/02-b-dhcp-dora.pcapng.gz) | 단말 측 DORA 캡처 (9,553 frames) | 09. DHCP DORA.pcapng / DHCP DORA.pcapng |
| 02-H | [02-h-dhcp-access1-core1.pcap.gz](captures/02-h-dhcp-access1-core1.pcap.gz) | Access1–Core1 원본 (70,645 frames) | 10. DHCP.pcap / Campus-Network-CML-access1-Ethernet0_0_-_core1-Ethernet0_0.pcap |
| 02-D | [02-d-dhcp-svc1-access2.pcap.gz](captures/02-d-dhcp-svc1-access2.pcap.gz) | 서버 측 원본 (88,153 frames) | Campus-Network-CML-svc1-eth0_-_access2-Ethernet0_2.pcap |
| 02-D | [02-d-dhcp-svc1-success-excerpt.pcap](captures/02-d-dhcp-svc1-success-excerpt.pcap) | 성공 거래 14프레임 발췌 (원본과 별도) | svc1-4f736e0b.pcap |

### Screenshot Inventory

| Test | Image | Original Filename |
| --- | --- | --- |
| 00 | [CML 랩 목록](images/00-cml-lab-list.webp) | image(20261222-072340).webp |
| 00 | [구축 중 서비스 및 포워딩 설정 스냅샷 (최종 검증 아님)](images/00-service-configuration-history.png) | image(20261222-044621).png |
| 01-B | [Core1 송신 Echo (Frame 43)](images/01-b-bfd-echo-frame43.png) | image(20261222-123533).png |
| 01-B | [Core2 반환 Echo (Frame 44)](images/01-b-bfd-echo-frame44.webp) | image(20261222-123538).webp |
| 01-B | [Transit VLAN 100 Echo 송신·반환 목록](images/01-b-bfd-echo-list.png) | image(20261222-123351).png |
| 01-B | [VLAN 100 BFD Control](images/01-b-bfd-transit-control.webp) | image(20261222-122800).webp |
| 01-B | [VLAN 100 OSPF Hello](images/01-b-ospf-transit-hello.webp) | image(20261222-113707).webp |
| 01-E | [Po1 및 멤버 인터페이스 대역폭](images/01-e-stp-bandwidth.png) | image(20261223-060815).png |
| 01-E | [Core1 VLAN 10 BPDU](images/01-e-stp-core1-bpdu-830.webp) | image(20261223-062201).webp |
| 01-E | [Core2 VLAN 10 BPDU](images/01-e-stp-core2-bpdu.webp) | image(20261223-063250).webp |
| 01-E | [네 스위치의 inconsistent 포트 0개](images/01-e-stp-inconsistent.png) | image(20261223-060743).png |
| 01-E | [네 스위치의 Root 및 VLAN 10 포트 역할](images/01-e-stp-root-port-roles.png) | image(20261223-054342).png |
| 01-E | [네 스위치의 Rapid PVST+ 및 포트 집계](images/01-e-stp-summary.png) | image(20261223-060728).png |
| 01-E | [VLAN 20 BPDU (이전 캡처)](images/01-e-stp-v20-bpdu-history.webp) | image(20261222-074057).webp |
| 01-F | [LACP Actor/Partner (이전 캡처)](images/01-f-lacp-actor-partner-history.webp) | image(20261222-094634).webp |
| 01-F | [LACP Neighbor, Internal, Counters](images/01-f-lacp-cli.png) | image(20261223-064008).png |
| 01-F | [Core1 LACPDU (Frame 148)](images/01-f-lacp-frame148.webp) | image(20261223-064716).webp |
| 01-F | [Core2 LACPDU (Frame 49)](images/01-f-lacp-frame49.webp) | image(20261223-063706).webp |
| 01-G | [HSRP Interface State TLV 패킷 목록](images/01-g-hsrp-interface-state-tlv-list.webp) | image(20261222-110425).webp |
| 01-G | [HSRP Interface State TLV 상세](images/01-g-hsrp-interface-state-tlv.webp) | image(20261222-112815).webp |
| 01-G | [show standby redirect (설정 및 가상 주소)](images/01-g-hsrp-redirect-cli.png) | image(20261222-113413).png |
| 01-G | [양쪽 Core HSRP 그룹 상태](images/01-g-hsrp-state.png) | image(20261223-065743).png |
| 01-G | [VLAN 10 HSRP Hello 상세 (이전 캡처)](images/01-g-hsrp-v10-hello-history.webp) | image(20261222-110127).webp |
| 01-G | [VLAN 10 HSRP Hello (이전 캡처)](images/01-g-hsrp-v10-hello-standby-history.webp) | image(20261222-104906).webp |
| 01-G | [VLAN 10 Standby Hello (이전 캡처)](images/01-g-hsrp-v10-standby-history.webp) | image(20261222-110519).webp |
| 01-G | [VLAN 20 Active Hello](images/01-g-hsrp-v20-active-38.webp) | image(20261223-070324).webp |
| 01-G | [VLAN 20 Standby Hello](images/01-g-hsrp-v20-standby-59.webp) | image(20261223-070343).webp |
| 01-H | [Core1–Edge BFD Control](images/01-h-bfd-edge-control.webp) | image(20261223-072021).webp |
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

### Capture Integrity

| Capture | Original Bytes | Original SHA-256 |
| --- | ---: | --- |
| [01-e-rapid-pvst.pcapng.gz](captures/01-e-rapid-pvst.pcapng.gz) | 586,116 | `1e7a95cc26ec07cd2623948a41b6d1835ee5b3f546127a9e8157aabe5416a666` |
| [01-f-lacp.pcapng](captures/01-f-lacp.pcapng) | 4,072 | `2d8473ccf7962c4f301501944535630401d3d480b6ab6f311034502edeb08360` |
| [01-g-hsrp-hello-interface-state.pcapng](captures/01-g-hsrp-hello-interface-state.pcapng) | 52,624 | `b98a137eabe78f8d3294f825bb48089323989631a87bafc457228be4b56d0ac4` |
| [01-b-ospf-transit.pcapng](captures/01-b-ospf-transit.pcapng) | 4,280 | `d7c08e5e45bdff603b4a20243d1564768797a7bc0c370390b2903e130a3867d9` |
| [01-b-bfd-transit.pcapng](captures/01-b-bfd-transit.pcapng) | 99,688 | `4f4863a142fe67e26cbed18f58f26c181f03c0d8ebcd437d7e8df269f4502b4b` |
| [01-e-stp-access1-core1.pcapng](captures/01-e-stp-access1-core1.pcapng) | 45,928 | `a4ea6a838e24e885146c6afbbced719c92096017be5df349e12433d07a710d00` |
| [01-e-stp-access1-core2.pcapng](captures/01-e-stp-access1-core2.pcapng) | 32,328 | `b44fd8219e8e3eb868c859a149989321a255f08231a5faef432b838458c5f3a2` |
| [01-g-hsrp.pcapng](captures/01-g-hsrp.pcapng) | 311,272 | `c01714d73c51f533d4e95255fe9086c6f2f3713e7b5d3c94b30db916350723b6` |
| [02-b-dhcp-dora.pcapng.gz](captures/02-b-dhcp-dora.pcapng.gz) | 3,592,256 | `c8c89764f9bf3200127d5b93e749cd4a88435b4629d63e9b580120a058ffee9c` |
| [02-h-dhcp-access1-core1.pcap.gz](captures/02-h-dhcp-access1-core1.pcap.gz) | 25,442,792 | `661763a64931d40b6753012ec2dcd954dce7e41b3d241df58e7a740e80a64460` |
| [02-d-dhcp-svc1-access2.pcap.gz](captures/02-d-dhcp-svc1-access2.pcap.gz) | 31,558,801 | `7bc4eeb5f85ca1cdaacbbd9d185a424dbf49facfd29c2165e632afc0996b350c` |
| [02-d-dhcp-svc1-success-excerpt.pcap](captures/02-d-dhcp-svc1-success-excerpt.pcap) | 5,038 | `bcbab10f15c7f52fa6076df9d78442ec6e3bc689dad00123a4ee48e86e53b374` |

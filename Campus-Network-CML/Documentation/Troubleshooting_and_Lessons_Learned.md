# Troubleshooting & Lessons Learned

구축 중 발생한 문제, 원인, 조치, 검증 결과 및 플랫폼별 설계 변경 사항을 기록합니다.

## Alpine Resource Optimization (docker image 최적화)
**Observation**

기본 Alpine 이미지의 512 MB RAM 할당 상태에서 OS 인식 메모리는 468 MB, 사용량은 약 37 MiB였습니다.

**Action**

노드 메모리 할당량을 128 MB로 변경하고 필수 네트워크 패키지(iproute2, curl, bind-tools, dnsmasq)를 설치하였습니다.

**Verification**

128 MiB 할당 상태에서 정상 부팅하였으며, 패키지 설치 후 OS 인식 메모리 91 MiB, 사용량 33 MB, 가용 메모리 52 MB, Swap 사용량 2 MB를 확인하였습니다. 커스텀 이미지 저장 및 구동도 확인하였습니다.

**Lessons Learned**

VM 할당 메모리와 게스트 OS 인식 메모리는 다르며, 부팅 직후 사용량만으로 서비스 부하 상태의 안정성을 판단할 수 없습니다. 역할별 기능과 전체 토폴로지 구동을 추가 검증할 예정입니다.

---

### BFD Timer Limitation on IOL-L2 SVI

#### Issue
Core 간 OSPF 장애 감지 시간을 단축하기 위해 VLAN 100 SVI에 BFD를 적용하던 중, 물리 인터페이스에서 정상적으로 사용했던 300ms Interval 설정이 거부되었다.

#### Root Cause

CLI 명령어의 허용 범위를 확인한 결과, 현재 IOL-L2 이미지의 SVI에서는 BFD Interval 설정 범위가 999~9999ms로 제한되어 있었다.

```cisco
core2(config-if)#bfd interval ?
  <999-9999> Milliseconds
```

#### Resolution

물리 Routed Interface와 SVI의 BFD Timer를 구분하여 설정하였다.

| Interface Type | Interval | Multiplier | Expected Detection Time |
|---|---:|---:|---:|
| Routed Interface | 300ms | 3 | 900ms |
| SVI (VLAN 100) | 1000ms | 3 | 3000ms |

```cisco
interface Vlan100
 bfd interval 1000 min_rx 1000 multiplier 3
 ip ospf bfd
```

#### Verification

- Routed Interface BFD Session UP 확인
- BFD Echo Mode 동작 확인
- Registered Protocols: OSPF, CEF 확인
- SVI BFD Session 및 실제 장애 감지 시간 검증 예정

#### Lesson Learned

동일한 장비 및 IOS 버전에서도 인터페이스 유형에 따라 지원되는 기능과 파라미터의 범위가 달라질 수 있다.
실제 장비의 CLI 및 Operational State를 확인하는 과정이 필요하다.

---

### DHCP Server IPv4 Address Loss on Alpine Linux

#### Issue

VLAN 10(USERS)과 VLAN 30(GUEST)의 클라이언트에서 DHCP Discover를 반복적으로 전송했으나 IP 주소를 할당받지 못했다.

#### Troubleshooting

**1. DHCP Server 상태 확인**

dnsmasq 설정 문법, 서비스 실행 상태 및 UDP 67번 포트 바인딩을 확인하였다.

```bash
dnsmasq --test
rc-service dnsmasq status
netstat -ulnp | grep ':67'
```

모두 정상적으로 확인되었다.

**2. Packet Capture**

DHCP Relay 동작 여부를 확인하기 위해 svc1에서 패킷을 캡처하였다.

```bash
tcpdump -ni eth0 -vvv 'udp port 67 or udp port 68'
```

| Client | giaddr | Destination | Message Type |
|---|---|---|---|
| pc-user | 10.10.10.2 | 10.10.20.10 | Discover |
| pc-guest | 10.10.30.2 | 10.10.20.10 | Discover |

두 VLAN에서 발생한 DHCP Discover가 Core1의 DHCP Relay를 통해 서버까지 전달되는 것을 확인하였다. 그러나 DHCP Offer는 관찰되지 않았다.

**3. DHCP Server Log 확인**

```bash
grep dnsmasq /var/log/messages | tail -30
```

DHCP Pool은 정상적으로 로드되었으나 `log-dhcp`가 활성화된 상태에서도 DHCP 요청 처리 기록이 존재하지 않았다.

이에 따라 패킷 수신 이후 서버 내부의 네트워크 처리 과정에 문제가 있을 가능성을 검토하였다.

**4. Network Interface 및 Routing Table 확인**

```bash
ip -br addr
ip route
ping -c 3 10.10.10.2
ping -c 3 10.10.30.2
```

확인 결과 eth0는 UP 상태였으나 IPv4 주소가 존재하지 않았으며, IPv4 Routing Table 또한 비어 있었다.

```text
eth0    UP    fe80::5054:ff:fe04:3fd0/64

ping: sendto: Network unreachable
```

#### Root Cause

초기 네트워크 설정에서 DHCP 방식과 Static IPv4 설정이 혼재되어 있었다.

```ini
iface eth0 inet dhcp
    address 10.10.20.10/24
    gateway 10.10.20.1
```

불필요한 DHCP Client(udhcpc)를 종료하는 과정에서 기존 IPv4 주소와 Default Route가 제거된 것으로 추정된다.

이후 eth0에서 DHCP Discover 패킷은 캡처되었으나 목적지 IPv4 주소가 서버에 존재하지 않아 dnsmasq에서 정상적으로 요청을 처리할 수 없었다.

#### Resolution

`/etc/network/interfaces`에서 IPv4 주소 할당 방식을 Static으로 통일하였다.

```ini
auto eth0
iface eth0 inet static
    address 10.10.20.10/24
    gateway 10.10.20.1
```

네트워크 및 DHCP 서비스를 재시작하였다.

```bash
rc-service networking restart
rc-service dnsmasq restart
```

#### Verification

- DHCP Client IP 주소 할당 성공
- DHCP DORA 과정 및 이중 Relay 동작은 최종 검증 단계에서 Wireshark를 통해 추가 확인 예정

#### Lesson Learned

- Static IP를 사용하는 서버에서는 DHCP Client와의 설정 충돌 여부를 확인해야 한다.
- 인터페이스의 UP 상태만으로 정상적인 L3 통신을 보장할 수 없다.
- tcpdump에서 패킷이 관찰되더라도 해당 패킷이 애플리케이션까지 전달되었다고 단정할 수 없다.
- 장애 분석 시 패킷 캡처, 애플리케이션 로그, 인터페이스 주소 및 라우팅 테이블을 교차 검증하여 장애 범위를 단계적으로 좁히는 것이 중요하다.

---

### DHCP Snooping Binding Failure on IOL-L2

#### Issue

DHCP Snooping을 활성화한 이후에도 DHCP Snooping Binding Table이 생성되지 않는 현상이 발생하였다.

클라이언트의 DHCP 주소 할당 및 네트워크 통신은 정상적으로 이루어졌으나 DHCP Snooping Statistics의 모든 카운터가 0으로 유지되었다.

#### Environment

| Component | Specification |
|---|---|
| Platform | Cisco Modeling Labs Free 2.11 |
| Device | Cisco IOL-L2 |
| IOS Version | IOS-XE 26.02.1 |
| DHCP Server | Alpine Linux (dnsmasq) |
| DHCP Relay | Core1 / Core2 |
| Target VLAN | VLAN 10 (USERS), VLAN 30 (GUEST) |

#### Configuration

정상적인 DHCP 서버 응답은 Core Switch를 통해 전달되므로 두 Uplink를 Trusted Port로 지정하였다.

클라이언트 연결 포트는 Untrusted 상태를 유지하고 DHCP 메시지의 과도한 유입을 제한하기 위해 Rate Limit을 적용하였다.

또한 기존 DHCP Relay 환경과의 호환성을 고려하여 Option 82 삽입을 비활성화하였다.

```cisco
ip dhcp snooping
ip dhcp snooping vlan 10,30
no ip dhcp snooping information option

interface range Ethernet0/0 - 1
 ip dhcp snooping trust

interface range Ethernet0/2 - 3
 ip dhcp snooping limit rate 15
```

#### Troubleshooting

**1. DHCP Snooping Operational State 확인**

```cisco
show ip dhcp snooping
```

```text
Switch DHCP snooping is enabled

DHCP snooping is configured on following VLANs:
10,30

DHCP snooping is operational on following VLANs:
10,30

Insertion of option 82 is disabled
```

Global 및 VLAN 단위에서 DHCP Snooping이 정상적으로 활성화된 것을 확인하였다.

**2. Trust Boundary 확인**

| Interface | Connected Device | Trusted | Rate Limit |
|---|---|---|---|
| Ethernet0/0 | Core1 | Yes | Unlimited |
| Ethernet0/1 | Core2 | Yes | Unlimited |
| Ethernet0/2 | pc-user | No | 15 pps |
| Ethernet0/3 | pc-guest | No | 15 pps |

DHCP Relay를 수행하는 Core Switch 방향과 클라이언트 연결 포트의 Trust 설정이 설계와 일치함을 확인하였다.

**3. DHCP 재할당 테스트**

DHCP Snooping 활성화 이전에 할당받은 Lease의 영향을 배제하기 위해 두 클라이언트에서 네트워크 서비스를 재시작하였다.

```bash
sudo rc-service networking restart
ip -br addr
ip route
```

두 클라이언트 모두 정상적으로 DHCP 주소를 재할당받았으나 Binding Table은 생성되지 않았다.

**4. Layer 2 Forwarding 및 MAC Address Learning 확인**

```cisco
show interfaces status
show mac address-table
show mac address-table aging-time
```

최초 확인 시 클라이언트 MAC 주소가 존재하지 않아 MAC Aging 가능성을 고려하였다.

클라이언트에서 지속적인 ICMP 트래픽을 발생시킨 후 MAC Address Table을 다시 확인하였다.

| VLAN | MAC Address | Type | Interface |
|---|---|---|---|
| 10 | 5254.00f7.d7f7 | DYNAMIC | Et0/2 |
| 30 | 5254.004e.41eb | DYNAMIC | Et0/3 |

```text
Global Aging Time: 300
```

두 클라이언트의 MAC 주소가 설계된 VLAN 및 Access Port에서 정상적으로 학습되는 것을 확인하였다.

**5. DHCP Snooping Binding 및 Statistics 확인**

```cisco
show ip dhcp snooping binding
show ip source binding
show ip dhcp snooping statistics
```

```text
Total number of bindings: 0

Packets Forwarded                    = 0
Packets Dropped                      = 0
Packets Dropped From untrusted ports = 0
```

DHCP 재할당 이후에도 Dynamic Binding이 생성되지 않았으며, DHCP Snooping 관련 패킷 카운터에도 변화가 없었다.

**6. DHCP Snooping Debugging**

DHCP 메시지 처리 과정에서 내부 오류가 발생하는지 확인하기 위해 Debug를 활성화하였다.

```
debug ip dhcp snooping packet
debug ip dhcp snooping event
```

DHCP 재요청 과정에서 다음 오류가 관찰되었다.

```
%SISF-3-INTERNAL: Internal error,
Unexpected REQ for XID C5A7EA56 attached to a REP
-Process= "SISF Switcher Thread", ipl= 0, pid= 100
-Traceback=
```

SISF(Switch Integrated Security Features) 내부에서 DHCP Transaction ID와 관련된 처리 오류가 발생한 정황을 확인하였다.

동일한 테스트 과정에서 Loop Guard Block/Unblock 및 EXCESSCOLL 메시지도 관찰되었으나, DHCP Snooping 장애와의 직접적인 인과관계는 확인되지 않았다.

#### Root Cause Analysis

DHCP 서버 및 Relay 동작, VLAN 구성, MAC Address Learning, Trust Boundary와 DHCP Snooping Operational State를 단계적으로 검증하였다.

| Verification Item | Result |
|---|---|
| DHCP Server | PASS |
| DHCP Relay | PASS |
| DHCP Address Assignment | PASS |
| Access VLAN Configuration | PASS |
| MAC Address Learning | PASS |
| DHCP Snooping Configuration | PASS |
| DHCP Snooping Operational State | PASS |
| Trust Boundary Configuration | PASS |
| Dynamic Binding Creation | FAIL |
| DHCP Snooping Statistics | FAIL |
| Rogue DHCP Server Blocking | Not Verified |

Cisco 공식 문서에서는 IOL-L2의 DHCP Snooping 기능이 테스트를 통과한 것으로 명시되어 있으나, Cisco Community에서도 유사한 Binding Table 미생성 사례가 보고되어 있었다.

현재까지의 검증 결과와 SISF Internal Error를 근거로 IOL-L2 이미지의 내부 처리 문제 또는 가상화 환경의 제약 가능성이 있다고 판단하였다.

다만 공식 Bug ID 및 독립적인 재현 환경을 확보하지 못했으므로 근본 원인은 확정하지 않았다.

#### Decision & Workaround

- DHCP Snooping 설정 및 검증 결과를 문서화한다.
- DHCP Snooping의 실제 보안 기능 검증은 미완료 상태로 관리한다.
- Dynamic Binding에 의존하는 DAI(Dynamic ARP Inspection) 및 IP Source Guard의 적용을 보류한다.
- 기존 GUEST-ISOLATION ACL 및 SSH-MGMT 정책은 유지한다.
- 향후 다른 IOS 이미지 또는 물리 스위치 환경에서 동일한 구성을 재검증한다.

#### Lesson Learned

- CLI 명령어 지원 여부와 실제 Data Plane 동작 여부는 별도로 검증해야 한다.
- Operational 상태만으로 보안 기능의 정상 동작을 보장할 수 없다.
- DHCP 주소 할당 성공과 DHCP Snooping Binding 생성은 별개의 검증 항목이다.
- MAC Address Table, Binding Table, Packet Counter 및 Debug Log를 교차 검증하여 장애 범위를 좁힐 수 있다.
- 보안 기능 간 의존성을 고려하지 않고 후속 기능을 활성화할 경우 정상적인 사용자 트래픽까지 차단될 수 있다.

#### References

- [Cisco Modeling Labs - IOL-L2](https://developer.cisco.com/docs/modeling-labs/iol-l2/)
- [Cisco Community - IOL-L2 DHCP Snooping / Port Security not enforcing in dataplane](https://community.cisco.com/t5/cisco-modeling-labs-discussions/cml-iol-l2-dhcp-snooping-port-security-not-enforcing-in/td-p/5358574)
- [Cisco - Operate and Troubleshoot DHCP Snooping](https://www.cisco.com/c/en/us/support/docs/ip/dynamic-host-configuration-protocol-dhcp-dhcpv6/217055-operate-and-troubleshoot-dhcp-snooping.html)
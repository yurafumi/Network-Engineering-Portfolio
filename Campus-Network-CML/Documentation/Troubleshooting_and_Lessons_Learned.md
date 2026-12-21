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
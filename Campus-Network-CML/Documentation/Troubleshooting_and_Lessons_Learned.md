# 장애 분석 및 배운 점

구축과 검증 중에 어떤 문제가 생겼고 무엇을 확인했는지 정리했다. 조치와 결과를 기록할 때는 해결한 문제와 원인을 확정하지 못한 현상을 구분했다.

## Alpine Linux 메모리 최적화

**상태: 완료**

### 문제

실습 환경에서 여러 Linux 단말을 동시에 구동하려면 메모리 사용량을 줄일 필요가 있었다. 기본 이미지의 메모리 할당량은 512 MiB였으며 OS가 인식한 메모리는 약 468 MiB였다.

### 조치

메모리 할당량을 128 MiB로 조정하고, 필요한 네트워크 패키지(iproute2, curl, bind-tools, dnsmasq)를 설치하였다. 커스텀 이미지를 저장하고 정상 부팅 여부를 확인하였다.

### 결과 및 배운 점

| 항목 | 변경 전 | 변경 후 |
| --- | --- | --- |
| VM 메모리 할당량 | 512 MiB | 128 MiB |
| OS 인식 메모리 | 약 468 MiB | 약 91 MiB |

메모리 할당량을 75% 줄였다. 변경 후 기본 패키지를 설치하고 정상 부팅을 확인하였다. VM에 할당한 메모리와 실제 OS가 사용할 수 있는 메모리는 다르며, 부팅 직후 수치만으로 서비스 부하 상태의 안정성을 판단할 수 없다.

## DHCP 서버 IPv4 주소 유실

**상태: 해결**

### 문제

PC-User와 PC-Guest가 DHCP Discover를 전송하지만 주소를 할당받지 못하였다.

### 확인 과정

1. dnsmasq의 설정 문법, 실행 상태 및 UDP 67번 포트 바인딩을 확인하였다. 모두 정상 상태였다.
2. SVC1에서 패킷을 캡처하여 두 VLAN의 Discover가 DHCP Relay를 통해 전달된 것을 확인하였다. DHCP Offer는 관찰되지 않았다.
3. DHCP 서버 로그에는 정상적으로 로드된 DHCP Pool 정보가 있었지만 요청 처리 기록은 없었다.
4. SVC1의 인터페이스와 라우팅 테이블을 확인하니 eth0가 Up 상태였으나 IPv4 주소와 기본 경로가 없었다.

~~~bash
dnsmasq --test
rc-service dnsmasq status
netstat -ulnp | grep ':67'
tcpdump -ni eth0 -vvv 'udp port 67 or udp port 68'
ip -br addr
ip route
~~~

### 원인과 조치

기존 설정 파일에서 DHCP 방식과 고정 IPv4 주소가 혼재되어 있었다.

~~~ini
iface eth0 inet dhcp
    address 10.10.20.10/24
    gateway 10.10.20.1
~~~

불필요한 DHCP Client(udhcpc)를 종료하면서 기존 IPv4 주소와 기본 경로가 제거된 것으로 추정하였다. 서버 주소가 유지되도록 /etc/network/interfaces를 고정 IP 방식으로 변경하였다.

~~~ini
auto eth0
iface eth0 inet static
    address 10.10.20.10/24
    gateway 10.10.20.1
~~~

~~~bash
rc-service networking restart
rc-service dnsmasq restart
~~~

### 결과 및 배운 점

단말의 DHCP 주소 할당이 정상화되었다. 이후 VLAN 10의 DORA 및 양쪽 Core의 DHCP Relay 동작을 확인하였다([검증 결과 02](../Verification/CML-Verification-Results.md#02-dhcp-주소-할당-및-relay)).

인터페이스가 Up 상태인 것과 정상적인 L3 통신이 가능한 것은 별개의 문제다. 패킷이 캡처되더라도 서버 애플리케이션까지 정상적으로 처리되었는지 추가로 확인해야 한다.

## DHCP Snooping 바인딩 생성 실패

**상태: 기능 검증 실패, 원인 미확정**

### 문제

DHCP Snooping을 활성화한 뒤에도 바인딩 테이블이 생성되지 않았다. 일반 DHCP 주소 할당과 네트워크 통신은 가능했으나 관련 패킷 카운터는 0이었다.

### 확인 과정

Access1에서 DHCP Snooping을 VLAN 10과 30에 적용하였다. Core 방향 업링크는 Trusted, 단말 포트는 Untrusted로 설정하고 초당 15개의 DHCP 메시지 제한을 적용하였다. Option 82 삽입 기능은 비활성화하였다.

~~~cisco
ip dhcp snooping
ip dhcp snooping vlan 10,30
no ip dhcp snooping information option
interface range Ethernet0/0 - 1
 ip dhcp snooping trust
interface range Ethernet0/2 - 3
 ip dhcp snooping limit rate 15
~~~

| 확인 항목 | 결과 |
| --- | --- |
| VLAN 10, 30 DHCP Snooping 활성화 | 정상 |
| Trusted / Untrusted 포트 | 설계와 일치 |
| DHCP 주소 재할당 | 성공 |
| 단말 MAC 주소 학습 | 정상 |
| 동적 바인딩 생성 | 실패 |
| DHCP Snooping 통계 | 0 유지 |
| Rogue DHCP Server 차단 | 미검증 |

~~~cisco
show ip dhcp snooping
show ip dhcp snooping binding
show ip source binding
show ip dhcp snooping statistics
~~~

~~~text
Total number of bindings: 0

Packets Forwarded                    = 0
Packets Dropped                      = 0
Packets Dropped From untrusted ports = 0
~~~

디버그 및 장비 로그에서 SISF 내부 오류를 확인하였다. 실습 환경 또는 이미지 처리 문제일 가능성을 고려했으나 근본 원인은 확정하지 않았다.

### 조치 및 결과

- DHCP Snooping 설정은 기능 검증 실패 상태로 기록하였다.
- 바인딩 테이블의 정상 동작을 확인하지 못해 DAI 및 IP Source Guard 적용을 보류하였다.
- 기존 Guest 격리 ACL과 SSH 접근 제한은 유지하였다.

### 배운 점

CLI 명령어 입력과 기능이 활성화되었다는 출력만으로 실제 보안 기능이 정상이라고 판단할 수 없다. DHCP 주소 할당 성공, 바인딩 생성 및 Rogue DHCP 차단은 별도로 확인해야 한다.

## DHCP 패킷 대량 반복 및 제어 평면 변동

**상태: DHCP 할당 성공, 반복의 근본 원인 미확정**

### 현상

2026-12-23 DHCP 재할당 과정에서 같은 Transaction ID의 Discover가 대량으로 반복되었다. 초기 캡처 화면에서 프레임 수가 빠르게 5,000개에 도달하였다. 단말 측과 서버 측에서 반복 패킷을 관측하였다.

![동일 XID의 DHCP Discover 반복](../Verification/images/02-b-dhcp-discover-4956.png)

### 확인 과정

- Wireshark에서 반복 Discover의 Transaction ID가 0xafe9d134로 동일함을 확인하였다.
- Access1의 인터페이스 카운터에서 대량의 출력 브로드캐스트 및 출력 오류를 관측하였다. 누적 카운터이므로 모두 DHCP로 발생했다고 단정하지 않았다.
- PC-User는 실습 후 유효한 DHCP 주소(10.10.10.101/24)와 기본 게이트웨이(10.10.10.1)를 보유하였다.
- Access1 로그에서 동일한 Transaction ID가 포함된 SISF 오류를 확인하였다.

~~~text
%SISF-3-INTERNAL: Internal error, Unexpected REQ for XID AFE9D134 attached to a REP
~~~

- DHCP 재캡처에서 다른 Transaction ID 0x3e38ed0c의 Discover, Offer, Request, ACK를 모두 확인하였다.
- 반복 현상을 조사하는 과정에서 Access 스위치의 Loop Guard 차단 및 복구 로그와 일부 BFD 및 OSPF 인접 관계의 Down/Up 로그가 관측되었다.

~~~text
%SPANTREE-2-LOOPGUARD_BLOCK: Loop guard blocking port Ethernet0/0 on VLAN0010.
%SPANTREE-2-LOOPGUARD_UNBLOCK: Loop guard unblocking port Ethernet0/0 on VLAN0010.
%OSPF-5-ADJCHG: Process 1, Nbr 10.255.10.2 on Vlan100 from FULL to DOWN, Neighbor Down: BFD node down
~~~

![Access 및 Core에서 관측한 이벤트 로그](../Verification/images/02-i-dhcp-bfd-stp-event-logs.png)

### 결과 및 배운 점

단말의 DHCP 주소 할당과 두 Core의 중계 기능은 확인하였다. 반복 패킷이 발생한 최초 지점과 SISF 오류, Loop Guard 및 BFD/OSPF 변동 사이의 인과관계는 확정하지 못하였다.

조회 시점에 STP Inconsistent Port는 0이고 OSPF 이웃도 FULL로 복구되었다. 단순히 DHCP 할당이 성공했다는 결과만으로 반복 현상이나 전체 네트워크의 안정성까지 정상이라고 판단해서는 안 된다.

**증빙:** [단말 측 DHCP 캡처](../Verification/captures/02-b-dhcp-dora.pcapng.gz), [서버 측 원본 캡처](../Verification/captures/02-d-dhcp-svc1-access2.pcap.gz), [Access1–Core1 구간 캡처](../Verification/captures/02-h-dhcp-access1-core1.pcap.gz)

## YAML Import 이후 SSH 접속 실패

**상태: Core1 복구 확인**

### 문제

CML 새 YAML Import 직후 Core1에서 SSH가 Disabled 상태로 표시되었으며 호스트 키가 없었다.

### 확인 및 결과

장비에 SSH 전용 VTY와 접근 제한 ACL이 설정되어 있어도 호스트 키가 없으면 SSH 서비스가 동작하지 않을 수 있다. 새 YAML Import와 이미 설정된 장비의 Stop/Start를 구분하였다.

이후 Core1에서 show ip ssh를 조회하여 SSH Version 2.0 및 4096비트 RSA 호스트 키가 존재하는 것을 확인하였다. 실제 키 생성 시점은 기록하지 않았다. PC-Admin은 로그인에 성공하고 PC-User는 동일한 관리 주소의 TCP 22 접속이 거부되었다.

**증빙:** [SSH 접근 정책 검증](../Verification/CML-Verification-Results.md#04-bc-ssh-관리-접속), [관리 단말 로그인](../Verification/images/04-c-admin-ssh-allowed.png)

### 배운 점

장비 서비스 자체가 비활성화된 상태에서의 접속 실패를 ACL 차단의 증거로 사용하면 안 된다. 서비스 활성 상태를 확인한 후 허용·거부 대상의 접근을 동일 조건에서 비교해야 한다.

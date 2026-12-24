# NetBox로 관리한 캠퍼스 네트워크 자산과 IP 주소

Cisco CML에서 구축한 [캠퍼스 네트워크](../README.md)의 장비와 포트 연결, IP 주소를 NetBox에 수동으로 등록했다. 장비를 기준으로 연결된 포트를 찾고, IP 주소를 기준으로 해당 장비와 인터페이스를 확인할 수 있게 정리했다.

2026년 12월 24일 기준으로 NetBox Community v4.7.8(Docker)에 장비 10대, 케이블 13개, VLAN 7개, IPv4 프리픽스 8개, IP 주소 28개, DHCP 주소 범위 2개를 등록했다.

[대시보드와 변경 이력](screenshots/01-dashboard.webp)

## 장비와 포트 연결

Campus Network 사이트에 코어 스위치 2대, 액세스 스위치 2대, Edge와 ISP 라우터 각 1대, 서버 1대, 단말 3대를 등록했다.

![장비별 역할과 대표 IP 주소](screenshots/02-devices.webp)

예를 들어 core1에서 core2로 연결되는 포트는 Ethernet0/2와 Ethernet1/0이다. 두 포트를 Port-channel1의 멤버로 등록하고 [케이블 목록](screenshots/07-cables.webp)에 양쪽 장비와 포트를 기록했다. Edge로 연결되는 Ethernet0/3에는 10.10.255.0/31을 할당했다.

![core1의 물리 포트, Port-channel1, Loopback과 VLAN 인터페이스](screenshots/03-core1-interfaces.webp)

## VLAN과 IP 주소 관리

[IP 주소 설계](../Address-Planning/ip-plan.md)에 따라 사용자·서버·게스트·관리망에는 각각 /24를 사용했다. 코어 간 연결과 Core–Edge, Edge–ISP 구간에는 /31을 사용했다. [VLAN 목록](screenshots/04-vlans.webp)에서 Native VLAN 998과 미사용 포트용 VLAN 999에는 프리픽스를 연결하지 않았다.

![네트워크별 프리픽스와 VLAN 매핑](screenshots/05-prefixes.webp)

DHCP 할당 범위는 사용자망 10.10.10.100~10.10.10.199와 게스트망 10.10.30.100~10.10.30.199로 나눠 등록했다.

## HSRP 가상 게이트웨이

VLAN 10, 20, 30, 99에 [HSRP 그룹](screenshots/08-HSRP.webp)을 하나씩 등록했다. 각 그룹에 두 코어의 SVI를 연결하고 가상 IP는 그룹에 할당했다.

| VLAN 10 주소 | NetBox 할당 대상 |
| --- | --- |
| 10.10.10.1/24 | HSRP-VLAN10 그룹 |
| 10.10.10.2/24 | core1의 Vlan10 |
| 10.10.10.3/24 | core2의 Vlan10 |

![HSRP 가상 IP와 장비별 인터페이스 주소 할당 내역 일부](screenshots/06-ip-addresses.webp)

## 등록 정보 대조와 백업

CML의 [장비 설정](../Configuration_Files/)과 NetBox 등록 정보를 대조해 불일치한 항목을 수정하고 백업했다. HSRP와 라우팅 등 실제 동작을 확인한 과정은 [CML 검증 결과](../Verification/CML-Verification-Results.md)에 정리했다.

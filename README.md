# Network Engineering Portfolio

네트워크 인프라 엔지니어를 목표로, 기업망을 직접 설계하고 구축·검증·문서화한 포트폴리오입니다.
모든 랩은 코드(YAML, config)로 관리하며 누구나 같은 환경을 재현할 수 있습니다.

---

# Projects

| Project | Description | Technologies | Status |
|---------|-------------|--------------|--------|
| [Campus Network (containerlab)](./Campus-Network-Containerlab) | 코어·액세스 이중화 구조의 기업 캠퍼스 네트워크 | VLAN, VRRP, OSPF, STP, DHCP Relay, NAT/PAT, ACL, SSH | In progress |
| [Multi-Site Network (containerlab)](./Multi-Site-Network-Containerlab) | HQ 이중화 내부망과 ISP를 경유하는 지사 간 IPsec VPN | VLAN, VRRP, OSPF, eBGP, GRE over IPsec, NAT/PAT, ACL, DNS, NTP, Syslog, TFTP | Planned |

---

# Technical Skills Demonstrated

구현과 검증이 끝난 항목부터 체크합니다.

## Switching
- [ ] VLAN, 802.1Q Trunk
- [ ] Inter-VLAN Routing (SVI)
- [ ] Spanning Tree

## Routing
- [ ] OSPF
- [ ] VRRP
- [ ] eBGP (ISP 연동, 경로 필터링)

## VPN
- [ ] GRE over IPsec (IKEv2)
- [ ] 터널 위 동적 라우팅 (OSPF → BGP)

## Network Services
- [ ] DHCP / DHCP Relay
- [ ] DNS, NTP, Syslog, TFTP

## Security
- [ ] NAT/PAT
- [ ] ACL, SSH 접근 제한, 관리 VLAN

## Tools
- [ ] containerlab, Docker
- [ ] Arista cEOS, FRRouting
- [ ] Git, GitHub

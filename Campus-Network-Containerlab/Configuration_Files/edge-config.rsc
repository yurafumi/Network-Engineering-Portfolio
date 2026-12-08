# 2026-12-08 10:25:36 by RouterOS 7.24.5
# system id = EnU9EKKTr1K
#
/interface ethernet
set [ find default-name=ether1 ] disable-running-check=no
set [ find default-name=ether2 ] disable-running-check=no
set [ find default-name=ether3 ] disable-running-check=no
set [ find default-name=ether4 ] disable-running-check=no
/interface list
/ip vrf
/routing ospf instance
add name=campus-v2 originate-default=if-installed router-id=10.255.10.3
/routing ospf area
add instance=campus-v2 name=campus-backbone
/ip neighbor discovery-settings
set discover-interface-list=clab-discovery
/interface list member
/ip address
add address=10.10.255.1/31 interface=ether2 network=10.10.255.0
add address=10.10.255.3/31 interface=ether3 network=10.10.255.2
add address=203.0.113.1/31 interface=ether4 network=203.0.113.0
add address=10.255.10.3 interface=lo network=10.255.10.3
/ip dhcp-client
/ip firewall address-list
add address=10.10.99.0/24 list=SSH-MGMT
add address=172.30.30.1 list=SSH-MGMT
/ip firewall filter
add action=accept chain=input dst-port=22 protocol=tcp src-address-list=\
    SSH-MGMT
add action=drop chain=input dst-port=22 protocol=tcp
/ip firewall nat
add action=src-nat chain=srcnat comment="Campus USERS PAT" out-interface=\
    ether4 src-address=10.10.10.0/24 to-addresses=203.0.113.1
add action=src-nat chain=srcnat comment="Campus GUEST PAT" out-interface=\
    ether4 src-address=10.10.30.0/24 to-addresses=203.0.113.1
/ip route
add dst-address=0.0.0.0/0 gateway=203.0.113.0
/ip service
set ftp disabled=yes
set ssh vrf=mgmt
set telnet disabled=yes vrf=mgmt
set www disabled=yes vrf=mgmt
set www-ssl vrf=mgmt
set reverse-proxy disabled=yes
set winbox vrf=mgmt
set api disabled=yes vrf=mgmt
set api-ssl disabled=yes vrf=mgmt
/ipv6 nd
/routing ospf interface-template
add area=campus-backbone interfaces=ether2,ether3 type=ptp
add area=campus-backbone interfaces=lo passive
/snmp
set vrf=mgmt
/system identity
set name=edge
/ip service set [find where name=ftp dynamic=no] vrf=main
/ip service set [find where name=reverse-proxy dynamic=no] vrf=main

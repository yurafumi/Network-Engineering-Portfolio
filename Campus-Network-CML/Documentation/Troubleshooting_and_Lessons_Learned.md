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

## Issue Log Template

- Problem:
- Root Cause:
- Solution:
- Verification:
- Lessons Learned:

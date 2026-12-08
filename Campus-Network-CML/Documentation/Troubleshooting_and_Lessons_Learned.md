# Troubleshooting & Lessons Learned

구축 중 발생한 문제, 원인, 조치, 검증 결과 및 플랫폼별 설계 변경 사항을 기록합니다.

## Alpine Resource Optimization

**Observation**

기본 Alpine 이미지의 512 MiB RAM 할당 상태에서 OS 인식 메모리는 468 MiB, 사용량은 약 37 MiB였습니다.

**Action**

노드 메모리 할당량을 128 MiB로 변경하고 필수 네트워크 패키지(iproute2, curl, bind-tools, dnsmasq)를 설치하였습니다.

**Verification**

128 MiB 할당 상태에서 정상 부팅하였으며, 패키지 설치 후 OS 인식 메모리 91 MiB, 사용량 33 MiB, 가용 메모리 52 MiB, Swap 사용량 2 MiB를 확인하였습니다. 커스텀 이미지 저장 및 구동도 확인하였습니다.

**Lessons Learned**

VM 할당 메모리와 게스트 OS 인식 메모리는 다르며, 부팅 직후 사용량만으로 서비스 부하 상태의 안정성을 판단할 수 없습니다. 역할별 기능과 전체 토폴로지 구동을 추가 검증할 예정입니다.

---

## Issue Log Template

- Problem:
- Root Cause:
- Solution:
- Verification:
- Lessons Learned:

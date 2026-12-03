# Troubleshooting & Lessons Learned

구축하면서 겪은 문제는 발생 즉시 아래 형식으로 기록합니다.

## Issue 1 – L3 Routed Link 수정

### Problem
초기 계획에 Routed p2p Link를 /30 네트워크로 기획해서 ip 주소를 낭비

### Root Cause
관성적으로 L3 Router 간 연결을 /30 네트워크로 해버렸다.

### Resolution
기획을 /31 대역으로 수정, ip주소 재설정

### Verification
P2P routed link이므로 RFC 3021 기반 /31 사용

### Lesson Learned
/30 대역에서 /31 대역으로 수정 후 네트워크/브로드캐스트 주소를 절약해서 기존 라우팅만으로 .11까지 사용되었던 것을 .5 까지 절약할 수 있었다.

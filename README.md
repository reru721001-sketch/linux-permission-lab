# Linux 계정·권한 실습

- `docs/checklist.md` – 계정과 권한 점검 체크리스트
- `docs/failure-recovery.md` – 권한 실패 3종 재현과 복구
- `docs/bonus.md` – 계정별 접근 범위
- `scripts/lab.sh` – 전체 실습 명령어

실행 (Ubuntu 22.04, sudo 가능한 일반 계정):
```bash
bash scripts/lab.sh 2>&1 | tee lab-output.txt
```
비밀번호·키 파일은 저장소에 포함하지 않는다.

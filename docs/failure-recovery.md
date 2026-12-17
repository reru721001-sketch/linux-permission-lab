# 권한 관련 실패 3종 재현과 복구

모두 일반 계정으로 `/srv/practice` 안에서 수행했다. 출력은 lab-output.txt 의 "4." 구간에서 복사한다.

## 1. 읽기 거부

```text
$ chmod 000 /srv/practice/secret.txt
$ cat /srv/practice/secret.txt
<붙여넣기: cat: /srv/practice/secret.txt: Permission denied>
```
- 원인 확인: `ls -l /srv/practice/secret.txt` → `----------` 소유자 자리에 r 없음
- 복구: `chmod 644 /srv/practice/secret.txt` → `cat` 성공

## 2. 실행 거부 (`/srv/practice/run.sh`)

```bash
#!/bin/bash
whoami
```
```text
$ chmod a-x /srv/practice/run.sh
$ /srv/practice/run.sh
<붙여넣기: bash: /srv/practice/run.sh: Permission denied>
$ echo $?
126
```
- 원인 확인: `ls -l run.sh` → `-rw-r--r--` x 없음
- 복구: `chmod u+x /srv/practice/run.sh` → 계정 이름 출력, `echo $?` → 0
- 참고: `sudo -u devuser /srv/practice/run.sh` 로 실행하면 sudo가 실행 파일을 찾지 못해 `command not found`, 종료 코드 1.

## 3. 디렉토리 진입 거부

```text
$ chmod 600 /srv/practice/locked
$ cd /srv/practice/locked
<붙여넣기: bash: cd: /srv/practice/locked: Permission denied>
$ cat /srv/practice/locked/a.txt
<붙여넣기: Permission denied>
```
- 원인 확인: `ls -ld locked` → `drw-------` r은 있지만 x 없음 → 진입/내부 접근 불가
- 복구: `chmod 700 /srv/practice/locked`

## 같은 메시지 "Permission denied" 원인 구분 절차

세 경우 모두(그리고 guestuser의 shared 거부도) 메시지는 똑같이 `Permission denied` 이다. 다음 순서로 구분했다.

1. `whoami`, `id` – 지금 누가 실행 중인지, 어떤 그룹에 속하는지
2. `namei -l <경로>` – 경로의 **모든 상위 디렉토리**의 권한·소유자를 한 번에 확인 (상위 디렉토리 x 부재 = 진입 거부)
3. `ls -l` / `stat -c '%A %U %G'` – 대상 자체의 권한
4. 소유자 → 그룹 → 기타 중 **처음 맞는 부류 하나**의 자리만 보고 필요한 비트(r/w/x)가 있는지 판정

| 상황 | 해당 부류 | 빠진 비트 | 구분 근거 |
|---|---|---|---|
| secret.txt 읽기 | 소유자 | 파일 r | `ls -l` 파일 권한 |
| run.sh 실행 | 소유자 | 파일 x | `ls -l` 파일 권한, 종료코드 126 |
| locked 진입 | 소유자 | 디렉토리 x | `namei -l` 상위 디렉토리 |
| guestuser → shared/memo.txt | 기타 | 디렉토리 x(`---`) | `id guestuser` 에 devteam 없음 + `namei -l` |

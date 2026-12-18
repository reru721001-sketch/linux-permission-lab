# Linux 계정·권한 실습

여러 사람이 함께 쓰는 서버에서 **누가 무엇을 할 수 있는지** 확인한 실습입니다.
사용자와 그룹을 만들고 권한을 바꿔 가며, 같은 파일이라도 계정에 따라 결과가 달라지는 것을 직접 확인했습니다.

- 환경: Ubuntu 22.04 (WSL2), 작업 계정 `student` (sudo 가능한 일반 계정)
- 실습 디렉토리: `/srv/practice`
- 만든 계정: `devuser` (devteam 팀원), `guestuser` (팀 외부인)

| 문서 | 내용 |
|---|---|
| [docs/checklist.md](docs/checklist.md) | 산출물 1: 계정과 권한 점검 체크리스트 |
| [docs/failure-recovery.md](docs/failure-recovery.md) | 산출물 2: 권한 거부 3종 재현과 복구 |
| [docs/practice-log.md](docs/practice-log.md) | 명령어를 한 줄씩 직접 입력한 실습 기록 |
| [scripts/lab.sh](scripts/lab.sh) / [lab-output.txt](lab-output.txt) | 전체 실습 스크립트와 실행 출력 |

> 아래는 [실제 실행 로그](lab-output.txt)에서 고른 기록입니다. `# Linux 계정·권한 실습

여러 사람이 함께 쓰는 서버에서 **누가 무엇을 할 수 있는지** 확인한 실습입니다.
사용자와 그룹을 만들고 권한을 바꿔 가며, 같은 파일이라도 계정에 따라 결과가 달라지는 것을 직접 확인했습니다.

- 환경: Ubuntu 22.04 (WSL2), 작업 계정 `student` (sudo 가능한 일반 계정)
- 실습 디렉토리: `/srv/practice`
- 만든 계정: `devuser` (devteam 팀원), `guestuser` (팀 외부인)

| 문서 | 내용 |
|---|---|
| [docs/checklist.md](docs/checklist.md) | 산출물 1: 계정과 권한 점검 체크리스트 |
| [docs/failure-recovery.md](docs/failure-recovery.md) | 산출물 2: 권한 거부 3종 재현과 복구 |
| [docs/practice-log.md](docs/practice-log.md) | 명령어를 한 줄씩 직접 입력한 실습 기록 |
| [scripts/lab.sh](scripts/lab.sh) / [lab-output.txt](lab-output.txt) | 전체 실습 스크립트와 실행 출력 |
로 시작하는 줄이 명령이고, 그 아래가 출력입니다. `[exit=0]`은 성공, 0이 아닌 값은 명령이 성공하지 않았다는 뜻입니다. 출력 없이 끝나는 명령도 종료 코드로 확인할 수 있습니다.

---

## 목표 1. 계정을 만들고 전환한 뒤, 실행 주체를 확인한다

### 계정과 그룹 만들기

```console
$ sudo groupadd -f devteam
[exit=0]
$ sudo useradd -m -s /bin/bash devuser
[exit=0]
$ sudo useradd -m -s /bin/bash guestuser
[exit=0]
$ sudo usermod -aG devteam devuser
[exit=0]
$ sudo usermod -aG devteam student
[exit=0]
```

### 계정별 소속과 실행 주체 확인

```console
$ id devuser
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
[exit=0]
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
[exit=0]
$ getent group devteam
devteam:x:1001:devuser,student
[exit=0]
$ whoami
student
[exit=0]
$ sudo -u devuser whoami
devuser
[exit=0]
$ sudo -u guestuser whoami
guestuser
[exit=0]
```

- `id`와 `getent group`으로 그룹 소속을 확인합니다. 실습 계정 `student`와 `devuser`는 `devteam`에 속하고, `guestuser`는 속하지 않습니다.
- `whoami`로 명령을 실행하는 계정을 확인합니다. `sudo -u devuser whoami`의 출력은 `devuser`입니다. 로그인 셸로 직접 전환한 과정은 [직접 실습 기록](docs/practice-log.md)에서 볼 수 있습니다.

## 목표 2. 파일과 디렉토리에서 rwx가 결정하는 것

| 대상 | r | w | x | 실습 값 |
|---|---|---|---|---|
| 파일 | 내용 읽기 | 내용 수정 | 실행 | 444 (`r--r--r--`) |
| 디렉토리 | 목록 보기 | 안에 파일 생성·**삭제** | 들어가기·안의 파일 접근 | 555 (`r-xr-xr-x`) |

숫자는 r=4, w=2, x=1을 더한 값이고, 세 자리는 **주인 / 그룹 / 나머지** 순서입니다.

### 시도 1. 상위 디렉토리에 쓰기 권한이 있을 때

```console
$ echo hello > readonly.txt && chmod 444 readonly.txt
[exit=0]
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
[exit=0]
$ rm -f readonly.txt
[exit=0]
$ ls -l readonly.txt
ls: cannot access 'readonly.txt': No such file or directory
[exit=2]
```

### 시도 2. 상위 디렉토리의 쓰기 권한을 뺀 뒤

```console
$ echo hello > readonly.txt && chmod 444 readonly.txt
[exit=0]
$ chmod u-w /srv/practice
[exit=0]
$ ls -ld /srv/practice; ls -l readonly.txt
dr-xr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
[exit=0]
$ rm -f readonly.txt
rm: cannot remove 'readonly.txt': Permission denied
[exit=1]
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
[exit=0]
$ chmod u+w /srv/practice
[exit=0]
$ ls -ld /srv/practice
drwxr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
[exit=0]
$ rm -f readonly.txt
[exit=0]
```

두 번 모두 파일 자체는 읽기 전용(`444`)이었습니다. 차이는 **상위 디렉토리의 쓰기 권한**입니다. 첫 번째는 `rm`이 성공하고 파일이 사라졌고, 두 번째는 `Permission denied`가 나오고 파일이 남았습니다.

## 목표 3. 그룹 경계를 만들고, 어느 자리가 거부를 만드는지 설명한다

### 공유 폴더 만들고 권한 확인

```console
$ mkdir -p /srv/practice/shared
[exit=0]
$ sudo chgrp devteam /srv/practice/shared
[exit=0]
$ sudo chmod 2770 /srv/practice/shared
[exit=0]
$ chmod o+x /srv/practice
[exit=0]
$ ls -ld /srv/practice /srv/practice/shared
drwxr-xr-x 3 student student 4096 Dec 17 17:16 /srv/practice
drwxrws--- 2 student devteam 4096 Dec 17 17:16 /srv/practice/shared
[exit=0]
```

### 팀원 `devuser`: 파일 만들기·목록 보기·읽기 성공

```console
$ sudo -u devuser bash -c 'echo memo > /srv/practice/shared/memo.txt'
[exit=0]
$ sudo su - devuser -c 'whoami; ls -l /srv/practice/shared; cat /srv/practice/shared/memo.txt'
devuser
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt
memo
[exit=0]
```

### 외부인 `guestuser`: 목록 보기·읽기·만들기 거부

```console
$ sudo -u guestuser ls /srv/practice/shared
ls: cannot open directory '/srv/practice/shared': Permission denied
[exit=2]
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied
[exit=1]
$ sudo -u guestuser touch /srv/practice/shared/memo2.txt
touch: cannot touch '/srv/practice/shared/memo2.txt': Permission denied
[exit=1]
```

| 계정 | 검사 과정 | 적용 자리 | 결과 |
|---|---|---|---|
| devuser | 주인 아님 → **devteam 팀원** | 그룹 `rws` | 파일 만들기·읽기 성공 |
| guestuser | 주인 아님 → 팀원 아님 → **나머지** | 기타 `---` | `Permission denied` |

권한 검사는 **주인 → 그룹 → 기타** 순서로 처음 맞는 자리 하나만 봅니다. `guestuser`에는 기타 자리 `---`가 적용됐습니다.

## 목표 4. 같은 거부 메시지라도 원인이 다르다

네 경우 모두 메시지는 `Permission denied`였지만 원인은 달랐습니다.

| 상황 | 원인 | 구분한 명령 | 복구 |
|---|---|---|---|
| `cat secret.txt` | 파일에 r 없음 (`000`) | `ls -l` → `----------` | `chmod 644` |
| `run.sh` 실행 | 파일에 x 없음 | `ls -l`, `echo $?` → **126** | `chmod u+x` |
| `cat locked/a.txt` | 상위 디렉토리에 x 없음 (`600`) | `namei -l` → `drw------- locked` | `chmod 700` |
| guestuser `cat shared/memo.txt` | 디렉토리 기타 자리 `---` | `id guestuser`, `namei -l` | 그룹에 추가 |

### 4-1. 파일 읽기 거부 → 읽기 권한 복구

```console
$ echo secret > /srv/practice/secret.txt
[exit=0]
$ chmod 000 /srv/practice/secret.txt
[exit=0]
$ cat /srv/practice/secret.txt
cat: /srv/practice/secret.txt: Permission denied
[exit=1]
$ ls -l /srv/practice/secret.txt; stat -c '%A %U %G' /srv/practice/secret.txt
---------- 1 student student 7 Dec 17 17:16 /srv/practice/secret.txt
---------- student student
[exit=0]
$ chmod 644 /srv/practice/secret.txt
[exit=0]
$ cat /srv/practice/secret.txt
secret
[exit=0]
```

### 4-2. 파일 실행 거부 → 실행 권한 복구

```console
$ cat /srv/practice/run.sh
#!/bin/bash
whoami
[exit=0]
$ chmod 755 /srv/practice/run.sh && /srv/practice/run.sh
student
[exit=0]
$ chmod a-x /srv/practice/run.sh
[exit=0]
$ /srv/practice/run.sh; echo "exit code: $?"
lab.sh: line 7: /srv/practice/run.sh: Permission denied
exit code: 126
[exit=0]
$ ls -l /srv/practice/run.sh
-rw-r--r-- 1 student student 19 Dec 17 17:16 /srv/practice/run.sh
[exit=0]
$ chmod u+x /srv/practice/run.sh
[exit=0]
$ /srv/practice/run.sh; echo "exit code: $?"
student
exit code: 0
[exit=0]
```

### 4-3. 디렉토리 진입 거부 → 디렉토리 진입 권한 복구

```console
$ mkdir -p /srv/practice/locked && echo x > /srv/practice/locked/a.txt
[exit=0]
$ chmod 600 /srv/practice/locked
[exit=0]
$ cd /srv/practice/locked
lab.sh: line 7: cd: /srv/practice/locked: Permission denied
[exit=1]
$ cat /srv/practice/locked/a.txt
cat: /srv/practice/locked/a.txt: Permission denied
[exit=1]
$ ls -ld /srv/practice/locked; namei -l /srv/practice/locked/a.txt
drw------- 2 student student 4096 Dec 17 17:16 /srv/practice/locked
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
[exit=1]
$ chmod 700 /srv/practice/locked
[exit=0]
$ cd /srv/practice/locked && pwd
/srv/practice/locked
[exit=0]
```

### 4-4. 외부 계정의 공유 파일 읽기 거부

```console
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied
[exit=1]
$ namei -l /srv/practice/shared/memo.txt
f: /srv/practice/shared/memo.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drwxrws--- student devteam shared
-rw-rw-r-- devuser devteam memo.txt
[exit=0]
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
[exit=0]
```

> 4-2의 `exit code: 126`은 스크립트 실행 실패입니다. 바로 뒤의 `[exit=0]`은 같은 줄 마지막의 `echo`가 성공했다는 뜻입니다.

같은 `Permission denied`라도 `id`로 **누가** 실행했는지, `namei -l`로 **경로의 어디**에서 막혔는지, `ls -l`로 **파일 자체**의 권한을 구분할 수 있습니다.

## 목표 5. 프로세스 실행 계정을 확인하는 이유와 sudo 범위

아래 PID는 실행 당시 값입니다. 직접 실습할 때는 같은 숫자를 복사하지 말고, 본인이 띄운 `sleep`의 PID를 `ps`로 확인합니다.

### 실행 계정 확인

```console
$ ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep'
USER                     PID    PPID COMMAND
student                  201      41 sleep
root                     205     204 sleep
[exit=0]
```

### 일반 계정과 관리자의 종료 결과 비교

```console
$ kill 205
lab.sh: line 7: kill: (205) - Operation not permitted
[exit=1]
$ kill 201
[exit=0]
$ sudo kill 205
[exit=0]
$ ps -eo user:20,pid,comm | grep sleep
[exit=1]
```

`student`는 자기 프로세스(201)를 종료할 수 있지만, `root` 프로세스(205)를 일반 권한으로 종료하면 `Operation not permitted`가 나옵니다. 마지막 `grep`의 `[exit=1]`은 `sleep`과 일치하는 줄이 없었다는 뜻입니다.

---

## 재현 방법

Ubuntu 22.04에서 sudo를 쓸 수 있는 **일반 계정**으로 실행합니다 (root로 실행하면 권한 거부가 재현되지 않습니다).
```bash
bash scripts/lab.sh 2>&1 | tee lab-output.txt # 전체 실습 실행, 출력을 화면과 파일에 함께 저장
```
비밀번호·키 파일은 저장소에 포함하지 않습니다.

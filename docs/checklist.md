# 계정과 권한 점검 체크리스트

- 환경: Ubuntu 22.04.5 LTS (WSL2), 작업 계정 `student` (sudo 그룹 일반 계정)
- 모든 출력은 `scripts/lab.sh` 실행 결과 원문이다. 전체 로그는 [`lab-output.txt`](../lab-output.txt).

| 항목 | 확인 명령어 | 결과 |
|---|---|---|
| 실습 디렉토리 소유자 | `ls -ld /srv/practice` | `drwxr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice` |
| devuser 그룹 소속 | `id devuser` | `uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)` |
| guestuser 그룹 소속 | `id guestuser` | `uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)` |
| devteam 구성원 | `getent group devteam` | `devteam:x:1001:devuser,student` |
| 계정 전환 확인 | `sudo su - devuser -c whoami` | `devuser` |
| 읽기 전용 파일 삭제 1차 | `rm -f readonly.txt; ls -l readonly.txt` | `ls: cannot access 'readonly.txt': No such file or directory` (삭제됨) |
| 읽기 전용 파일 삭제 2차 | `chmod u-w /srv/practice; rm -f readonly.txt` | `rm: cannot remove 'readonly.txt': Permission denied` (파일 남음) |
| 공유 디렉토리 권한 | `ls -ld /srv/practice/shared` | `drwxrws--- 2 student devteam 4096 Dec 17 17:16 /srv/practice/shared` |
| devuser 접근 | `sudo su - devuser -c 'ls -l ...; cat ...'` | 목록·읽기 성공 (`memo`) |
| guestuser 접근 | `sudo -u guestuser cat /srv/practice/shared/memo.txt` | `cat: /srv/practice/shared/memo.txt: Permission denied` |
| 프로세스 실행 계정 | `ps -eo user:20,pid,ppid,comm \| grep sleep` | `student 201 sleep` / `root 205 sleep` |
| sudo 프로세스 kill | `kill 205` | `kill: (205) - Operation not permitted` |

## 1. 계정과 그룹 생성

```text
$ sudo groupadd -f devteam
$ sudo useradd -m -s /bin/bash devuser
$ sudo useradd -m -s /bin/bash guestuser
$ sudo usermod -aG devteam devuser
$ sudo usermod -aG devteam student
$ id devuser
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
$ getent group devteam
devteam:x:1001:devuser,student
$ whoami
student
$ sudo su - devuser -c whoami
devuser
$ sudo su - guestuser -c whoami
guestuser
```

## 2. 읽기 전용 파일 삭제 실험

| 시도 | 결과 |
|---|---|
| 실습 디렉토리에 444 파일을 만들고 삭제 | 메시지 없이 삭제됨. 이후 `ls`: `No such file or directory` |
| 같은 444 파일 재생성 → `/srv/practice` 쓰기 권한 제거 → 삭제 | `rm: cannot remove 'readonly.txt': Permission denied`, 파일 남음 |

```text
# 시도 1
$ echo hello > readonly.txt && chmod 444 readonly.txt
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
$ rm -f readonly.txt
$ ls -l readonly.txt
ls: cannot access 'readonly.txt': No such file or directory
# 시도 2
$ echo hello > readonly.txt && chmod 444 readonly.txt
$ chmod u-w /srv/practice
$ ls -ld /srv/practice; ls -l readonly.txt
dr-xr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
$ rm -f readonly.txt
rm: cannot remove 'readonly.txt': Permission denied
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
$ chmod u+w /srv/practice
$ ls -ld /srv/practice
drwxr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
```

**결과가 달라진 이유:**
두 시도에서 파일 권한은 똑같이 444였는데 결과만 달랐다. 그러니 파일 권한이 원인은 아니다. 삭제는 파일 내용을 건드리는 작업이 아니다. 디렉토리 안에 적힌 "이름 → 파일" 항목을 지우는 작업이다. 그래서 삭제할 수 있는지는 **상위 디렉토리의 w(와 x) 권한**이 정한다. 1차 시도에서는 `/srv/practice`가 `drwxr-xr-x`라 소유자에게 w가 있었고, 444 파일도 지워졌다. 2차 시도에서는 디렉토리를 `dr-xr-xr-x`로 바꿨기 때문에 항목을 지울 수 없어 `Permission denied`가 났다. 두 시도 모두 일반 계정 `student`로 수행했다. root는 권한 검사를 거치지 않아 두 결과가 같아지기 때문이다.

## 3. rwx 대응표

| 대상 | r로 할 수 있던 것 | w로 할 수 있던 것 | x로 할 수 있던 것 | 숫자 표기 |
|---|---|---|---|---|
| 파일 | 내용 읽기 (`cat`) | 내용 수정 (삭제와는 무관) | 실행 (`/srv/practice/run.sh`) | 444 (`r--r--r--`) |
| 디렉토리 | 목록 보기 (`ls`) | 안에 파일 생성·삭제 (x와 함께) | 진입(`cd`)·안의 파일 접근 | 555 (`r-xr-xr-x`, 2차 시도 때 `chmod u-w`로 만든 상태) |

## 4. 공유 디렉토리 그룹 경계

```text
$ mkdir -p /srv/practice/shared
$ sudo chgrp devteam /srv/practice/shared
$ sudo chmod 2770 /srv/practice/shared
$ ls -ld /srv/practice /srv/practice/shared
drwxr-xr-x 3 student student 4096 Dec 17 17:16 /srv/practice
drwxrws--- 2 student devteam 4096 Dec 17 17:16 /srv/practice/shared

# devuser (devteam 소속) – 성공
$ sudo -u devuser bash -c 'echo memo > /srv/practice/shared/memo.txt'
$ sudo su - devuser -c 'whoami; ls -l /srv/practice/shared; cat /srv/practice/shared/memo.txt'
devuser
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt
memo

# guestuser (devteam 비소속) – 거부
$ sudo -u guestuser ls /srv/practice/shared
ls: cannot open directory '/srv/practice/shared': Permission denied
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied
$ sudo -u guestuser touch /srv/practice/shared/memo2.txt
touch: cannot touch '/srv/practice/shared/memo2.txt': Permission denied
```

**어느 자리가 거부를 만드는가:** `drwxrws---`에서 guestuser는 소유자(student)도 아니고 그룹(devteam) 구성원도 아니다. 그래서 세 번째 자리인 **기타 `---`**가 적용되고, 거기에는 r, w, x가 하나도 없어 거부된다. devuser는 두 번째 자리인 그룹 `rws`에 해당해 허용됐다. setgid(`s`)가 걸려 있어서 새로 만든 memo.txt의 그룹도 자동으로 devteam이 됐다.

## 5. 프로세스 실행 계정

```text
$ sleep 300 &
$ sudo sleep 300 &
$ ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep'
USER                     PID    PPID COMMAND
student                  201      41 sleep
root                     205     204 sleep
$ kill 205
kill: (205) - Operation not permitted
$ kill 201
$ sudo kill 205
```

같은 `sleep`이라도 그냥 실행하면 `student`로, sudo를 붙여 실행하면 `root`로 동작한다. 프로세스는 실행한 계정의 권한을 그대로 가진다. 그래서 일반 계정은 root 프로세스를 종료할 수 없었고(`Operation not permitted`), `sudo kill`로만 종료할 수 있었다. 서비스가 root로 실행되면 어떤 파일이든 건드릴 수 있으니, 실행 계정을 확인하는 일이 곧 그 프로세스가 무엇을 할 수 있는지 확인하는 일이다. sudo는 계정 생성, /srv 하위 생성, 그룹 변경, root 프로세스 종료처럼 다른 계정이 소유한 자원을 다뤄야 할 때만 썼다.

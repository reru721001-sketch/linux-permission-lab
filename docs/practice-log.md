# 직접 실습 기록

스크립트를 쓰지 않고 명령어를 한 줄씩 직접 입력하며 진행한 기록입니다.

- 환경: Windows 11 + WSL2, Ubuntu 22.04 (`practice` 인스턴스)
- 작업 계정: `student` (sudo 가능한 일반 계정)
- 접속: PowerShell에서 `wsl -d practice`

---

## 0단계. 실습 디렉토리 만들기

```text
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ whoami
student
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ sudo mkdir /srv/practice
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ ls -ld /srv/practice
drwxr-xr-x 2 root root 4096 Dec 17 17:31 /srv/practice
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ sudo chown student:student /srv/practice
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ ls -ld /srv/practice
drwxr-xr-x 2 student student 4096 Dec 17 17:31 /srv/practice
```

**배운 점**
- `/srv`는 root 소유라서 `sudo`로 만들어야 했고, 만든 사람(root)이 자동으로 주인이 됐다.
- `chown 사용자:그룹`으로 주인과 그룹을 student로 넘겨서 이후에는 sudo 없이 작업할 수 있게 했다.
- `drwxr-xr-x`는 맨 앞 `d`(디렉토리) + 주인 `rwx` / 그룹 `r-x` / 기타 `r-x`로 읽는다.

---

## 1단계. 계정과 그룹 만들기, 계정 전환

```text
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ sudo groupadd devteam
sudo useradd -m -s /bin/bash devuser
sudo useradd -m -s /bin/bash guestuser
sudo passwd devuser
sudo passwd guestuser
sudo usermod -aG devteam devuser
id devuser
id guestuser
New password:
Retype new password:
passwd: password updated successfully
New password:
Retype new password:
passwd: password updated successfully
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```

```text
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ su - devuser
Password:
devuser@DESKTOP-5GEFHL4:~$ whoami
devuser
devuser@DESKTOP-5GEFHL4:~$ exit
logout
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$
```

**배운 점**
- `-m`은 홈 디렉토리 생성, `-s /bin/bash`는 사용할 셸 지정, `-aG`는 기존 그룹을 유지하면서 그룹에 추가하는 옵션이다.
- 계정을 만들면 같은 이름의 기본 그룹(gid)이 자동으로 생긴다.
- devuser만 `groups=`에 devteam이 있고, guestuser에는 없다.
- `su - devuser` 뒤 프롬프트와 `whoami`가 devuser로 바뀌어, 명령을 실행하는 주체가 바뀐 것을 확인했다.

---

## 2단계. 읽기 전용 파일 삭제 실험

```text
student@DESKTOP-5GEFHL4:/mnt/c/Users/PC$ cd /srv/practice
student@DESKTOP-5GEFHL4:/srv/practice$ echo hello > readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ chmod 444 readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 18:06 readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ rm -f readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ ls -l readonly.txt
ls: cannot access 'readonly.txt': No such file or directory
student@DESKTOP-5GEFHL4:/srv/practice$ echo hello > readonly.txt
chmod 444 readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ chmod u-w /srv/practice
student@DESKTOP-5GEFHL4:/srv/practice$ ls -ld /srv/practice
ls -l readonly.txt
dr-xr-xr-x 2 student student 4096 Dec 17 18:08 /srv/practice
-r--r--r-- 1 student student 6 Dec 17 18:08 readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ rm -f readonly.txt
rm: cannot remove 'readonly.txt': Permission denied
student@DESKTOP-5GEFHL4:/srv/practice$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 18:08 readonly.txt
student@DESKTOP-5GEFHL4:/srv/practice$ chmod u+w /srv/practice
```

| 시도 | 파일 권한 | 디렉토리 권한 | 결과 |
|---|---|---|---|
| 1차 | `r--r--r--` (444) | `drwxr-xr-x` | 삭제됨 |
| 2차 | `r--r--r--` (444) | `dr-xr-xr-x` (555) | `Permission denied`, 파일 남음 |

**배운 점**
- 두 시도에서 파일 권한은 같았고 바뀐 것은 디렉토리의 w뿐이었다.
- 삭제는 디렉토리에 적힌 파일 이름 목록을 고치는 작업이라, 파일 권한이 아니라 **상위 디렉토리의 w**가 결정한다.
- 숫자 권한은 r=4, w=2, x=1을 더한 값이다. 4, 2, 1은 어떻게 더해도 겹치지 않아서 숫자 하나로 조합을 알 수 있다.
- `u-w`, `u+w`처럼 누구(u/g/o/a), 넣기·빼기(+/-), 권한(r/w/x)으로 일부만 바꿀 수 있다.

---

## 3단계. 공유 디렉토리 그룹 경계

실행한 명령:
```text
mkdir /srv/practice/shared
sudo chgrp devteam /srv/practice/shared
sudo chmod 2770 /srv/practice/shared
```

devuser(devteam 소속)로 접근:
```text
devuser@DESKTOP-5GEFHL4:~$ whoami
echo memo > /srv/practice/shared/memo.txt
ls -l /srv/practice/shared
cat /srv/practice/shared/memo.txt
exit
devuser
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 18:12 memo.txt
memo
logout
```

guestuser(devteam 비소속)로 접근:
```text
guestuser@DESKTOP-5GEFHL4:~$ whoami
ls /srv/practice/shared
guestuser
ls: cannot open directory '/srv/practice/shared': Permission denied
guestuser@DESKTOP-5GEFHL4:~$ cat /srv/practice/shared/memo.txt
touch /srv/practice/shared/memo2.txt
exit
cat: /srv/practice/shared/memo.txt: Permission denied
touch: cannot touch '/srv/practice/shared/memo2.txt': Permission denied
logout
```

| 계정 | 해당 자리 | 권한 | 결과 |
|---|---|---|---|
| devuser | 그룹 (devteam) | `rws` | 만들기·목록·읽기 성공 |
| guestuser | 기타 | `---` | 목록·읽기·만들기 모두 거부 |

**배운 점**
- 권한 검사는 소유자 → 그룹 → 기타 순서로 **처음 해당하는 자리 하나만** 본다. guestuser는 주인도 팀원도 아니라서 기타 자리 `---`에 걸렸다.
- memo.txt 자체는 기타에게 `r--`였지만, 그 앞의 shared 디렉토리 기타 자리에 x가 없어서 파일까지 갈 수 없었다.
- setgid(2770의 2, 표시는 `s`) 때문에 shared 안에 새로 만든 memo.txt의 그룹이 자동으로 devteam이 됐다.
- 새 파일의 기본 권한은 666에서 umask만큼 빼서 정해진다.

---

## 4단계. 권한 거부 3종 재현과 복구

### 4-1. 읽기 거부
```text
student@DESKTOP-5GEFHL4:/srv/practice$ echo secret > /srv/practice/secret.txt
student@DESKTOP-5GEFHL4:/srv/practice$ chmod 000 /srv/practice/secret.txt
student@DESKTOP-5GEFHL4:/srv/practice$ cat /srv/practice/secret.txt
cat: /srv/practice/secret.txt: Permission denied
student@DESKTOP-5GEFHL4:/srv/practice$ ls -l /srv/practice/secret.txt
---------- 1 student student 7 Dec 17 18:16 /srv/practice/secret.txt
student@DESKTOP-5GEFHL4:/srv/practice$ chmod 644 /srv/practice/secret.txt
student@DESKTOP-5GEFHL4:/srv/practice$ cat /srv/practice/secret.txt
secret
```
- 원인: 파일의 r 없음 (`----------`). 주인이어도 r이 없으면 읽을 수 없다.
- 복구: `chmod 644`

### 4-2. 실행 거부
```text
student@DESKTOP-5GEFHL4:/srv/practice$ printf '#!/bin/bash\nwhoami\n' > /srv/practice/run.sh
student@DESKTOP-5GEFHL4:/srv/practice$ cat /srv/practice/run.sh
#!/bin/bash
whoami
student@DESKTOP-5GEFHL4:/srv/practice$ ls -l /srv/practice/run.sh
-rw-r--r-- 1 student student 19 Dec 17 18:19 /srv/practice/run.sh
student@DESKTOP-5GEFHL4:/srv/practice$ /srv/practice/run.sh
-bash: /srv/practice/run.sh: Permission denied
student@DESKTOP-5GEFHL4:/srv/practice$ echo $?
126
student@DESKTOP-5GEFHL4:/srv/practice$ chmod u+x /srv/practice/run.sh
student@DESKTOP-5GEFHL4:/srv/practice$ ls -l /srv/practice/run.sh
-rwxr--r-- 1 student student 19 Dec 17 18:19 /srv/practice/run.sh
student@DESKTOP-5GEFHL4:/srv/practice$ /srv/practice/run.sh
student
student@DESKTOP-5GEFHL4:/srv/practice$ echo $?
0
```
- 원인: 파일의 x 없음. 종료 코드 126은 "파일은 있지만 실행할 수 없음"이라는 뜻이다.
- 복구: `chmod u+x`
- `\n`은 줄바꿈이고, `#!/bin/bash`는 어떤 프로그램으로 실행할지 알려 주는 첫 줄이다. 실행하면 `whoami` 결과만 출력된다.

### 4-3. 디렉토리 진입 거부
```text
student@DESKTOP-5GEFHL4:/srv/practice$ mkdir /srv/practice/locked
student@DESKTOP-5GEFHL4:/srv/practice$ echo x > /srv/practice/locked/a.txt
student@DESKTOP-5GEFHL4:/srv/practice$ chmod 600 /srv/practice/locked
student@DESKTOP-5GEFHL4:/srv/practice$ ls -ld /srv/practice/locked
drw------- 2 student student 4096 Dec 17 18:25 /srv/practice/locked
student@DESKTOP-5GEFHL4:/srv/practice$ cat /srv/practice/locked/a.txt
cat: /srv/practice/locked/a.txt: Permission denied
student@DESKTOP-5GEFHL4:/srv/practice$ namei -l /srv/practice/locked/a.txt
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
student@DESKTOP-5GEFHL4:/srv/practice$ chmod 700 /srv/practice/locked
student@DESKTOP-5GEFHL4:/srv/practice$ cd /srv/practice/locked
pwd
/srv/practice/locked
```
- 원인: 디렉토리의 x 없음 (`drw-------`). `cd /srv/practice/locked`도 거부됐다.
- 복구: `chmod 700`

### 같은 메시지, 다른 원인
| 거부 | 메시지 | 확인 명령 | 원인 |
|---|---|---|---|
| secret.txt 읽기 | `Permission denied` | `ls -l` → `----------` | 파일의 r 없음 |
| run.sh 실행 | `Permission denied` | `ls -l`, `echo $?` → 126 | 파일의 x 없음 |
| locked/a.txt 읽기 | `Permission denied` | `namei -l` → `drw------- locked` | 상위 디렉토리의 x 없음 |
| guestuser → shared/memo.txt | `Permission denied` | `id guestuser`, 디렉토리 권한 `drwxrws---` | 기타 자리 `---` |

`namei -l`은 경로의 디렉토리를 위에서부터 하나씩 권한과 함께 보여 줘서, 어느 단계에서 막혔는지 찾을 수 있다.

---

## 5단계. 프로세스 실행 계정

```text
student@DESKTOP-5GEFHL4:/srv/practice/locked$ sleep 300 &
sudo sleep 300 &
ps -eo user:20,pid,comm | grep sleep
[3] 270
[1]   Done                    sleep 300
[2]   Done                    sudo sleep 300
[4] 271
student                  270 sleep
student@DESKTOP-5GEFHL4:/srv/practice/locked$ kill 270
student@DESKTOP-5GEFHL4:/srv/practice/locked$ kill 275
-bash: kill: (275) - Operation not permitted
[3]-  Terminated              sleep 300
student@DESKTOP-5GEFHL4:/srv/practice/locked$ sudo kill 275
[4]+  Terminated              sudo sleep 300
```

앞서 한 번 더 띄웠던 sleep 두 개에서는 실행 계정이 이렇게 나뉘어 보였다.
```text
student@DESKTOP-5GEFHL4:/srv/practice/locked$ ps -eo user:20,pid,comm | grep sleep
student                  264 sleep
root                     267 sleep
```

| PID | 실행 방법 | USER | `kill` (student) |
|---|---|---|---|
| 270 | `sleep 300 &` | student | 종료됨 |
| 275 | `sudo sleep 300 &` | root | `Operation not permitted` → `sudo kill`로만 종료 |

**배운 점**
- `ps -eo user:20,pid,comm`은 실행 중인 프로세스 전체를 계정·PID·이름으로 보여 주고, `| grep sleep`은 그중 sleep 줄만 골라낸다.
- 같은 프로그램이라도 실행한 계정의 권한으로 동작한다. 그래서 일반 계정은 root 프로세스를 종료할 수 없다.
- 처음 `ps`에서 root sleep이 안 보인 것은 sudo가 sleep을 띄우기 전에 ps가 먼저 실행됐기 때문이다. sudo 자체의 PID(271)와 실제 sleep의 PID(275)는 다르다.
- `[3]-`, `[4]+`의 `+`는 가장 최근 작업, `-`는 그 전 작업이다. `Done`은 정상 종료, `Terminated`는 kill로 종료된 것이다.
- sudo는 계정 생성, `/srv` 아래 작업, root 프로세스 종료처럼 꼭 필요할 때만 쓴다 (최소 권한 원칙).

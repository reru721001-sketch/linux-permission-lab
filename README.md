# Linux 계정·권한 실습

여러 사람이 함께 쓰는 서버에서는 **누가 무엇을 할 수 있는지** 정해 둬야 합니다. 이 실습에서는 사용자와 그룹을 만들고 파일·디렉토리 권한을 바꿔 가면서, 같은 파일이라도 계정에 따라 결과가 어떻게 달라지는지 직접 확인했습니다.

- 환경: Ubuntu 22.04.5 LTS (WSL2), 작업 계정 `student` (sudo 가능한 일반 계정)
- 실습 디렉토리: `/srv/practice`

## 문서 구성

| 파일 | 내용 |
|---|---|
| [docs/checklist.md](docs/checklist.md) | 산출물 1: 계정과 권한 점검 체크리스트 |
| [docs/failure-recovery.md](docs/failure-recovery.md) | 산출물 2: 권한 실패 3종 재현과 복구 |
| [docs/practice-log.md](docs/practice-log.md) | 명령어를 한 줄씩 직접 입력하며 진행한 실습 기록 |
| [scripts/lab.sh](scripts/lab.sh) | 실습 전체 명령어 스크립트 |
| [lab-output.txt](lab-output.txt) | 스크립트 실행 출력 원문 |

## 0. 실습 디렉토리 준비

`/srv`는 root 소유라서 `sudo`로 만든 뒤, 주인을 내 계정으로 넘깁니다.

```bash
sudo mkdir -p /srv/practice                   # 관리자 권한으로 실습 폴더 생성 (/srv는 root 소유)
sudo chown student:student /srv/practice      # 폴더 주인과 그룹을 student로 변경
ls -ld /srv/practice                          # 폴더 자체의 권한·주인 확인
```
```text
drwxr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
```

## 1. 계정과 그룹

| 계정 | 역할 | 소속 |
|---|---|---|
| `student` | 실습 진행 계정 (sudo 가능) | student, sudo, devteam |
| `devuser` | 팀 구성원 | devuser, **devteam** |
| `guestuser` | 팀 외부인 | guestuser |

```bash
sudo groupadd devteam                         # devteam 그룹(팀) 생성
sudo useradd -m -s /bin/bash devuser          # devuser 계정 생성 (-m 홈 폴더, -s 사용할 셸)
sudo useradd -m -s /bin/bash guestuser        # guestuser 계정 생성
sudo passwd devuser                           # devuser 비밀번호 설정 (su 전환용, 입력값은 화면에 안 보임)
sudo passwd guestuser                         # guestuser 비밀번호 설정
sudo usermod -aG devteam devuser              # devuser만 devteam에 추가 (-a 기존 그룹 유지, -G 추가 그룹)
id devuser                                    # devuser의 번호와 소속 그룹 확인
id guestuser                                  # guestuser의 번호와 소속 그룹 확인
```
```text
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```
- `uid`: 사용자 번호, `gid`: 기본 그룹(계정을 만들 때 같은 이름으로 자동 생성), `groups`: 속한 그룹 전부
- devuser에게만 devteam이 있습니다.

### 계정 전환과 실행 주체 확인
`su - 계정`으로 다른 계정으로 바꾸고, `whoami`로 **지금 명령을 실행하는 주체가 누구인지** 확인했습니다.

```bash
whoami                                        # 지금 명령을 실행하는 계정 확인
su - devuser                                  # devuser로 계정 전환 (비밀번호 입력)
whoami                                        # 지금 명령을 실행하는 계정 확인
exit                                          # 원래 계정(student)으로 돌아가기
```
```text
student
Password:
devuser
logout
```

- `whoami`: 지금 명령을 실행하는 계정 (누가)
- `id`: 그 계정의 번호와 속한 그룹 (어느 팀 소속인가)

권한 검사는 항상 **명령을 실행하는 계정** 기준으로 이뤄집니다. 그래서 거부가 나면 가장 먼저 `whoami`와 `id`로 실행 주체부터 확인합니다.

## 2. 권한 읽는 법

```
drwxrws---  student  devteam  shared
│└┬┘└┬┘└┬┘
│ │  │  └─ 기타(others)   : ---  아무것도 못 함
│ │  └──── 그룹(devteam)  : rws  읽기·쓰기·진입 (+setgid)
│ └─────── 소유자(student): rwx
└───────── d = 디렉토리 (파일이면 -)
```

숫자로는 r=4, w=2, x=1을 더합니다. 예: `rwx`=7, `r-x`=5, `r--`=4이므로 `444` = `r--r--r--`입니다.
글자로 일부만 바꿀 수도 있습니다: `chmod u-w`(주인의 w 빼기), `chmod u+x`(주인에게 x 넣기).

| 대상 | r | w | x |
|---|---|---|---|
| 파일 | 내용 읽기 | 내용 수정 | 실행 |
| 디렉토리 | 목록 보기 | 안에 파일 생성·**삭제** | 진입(`cd`)·안의 파일 접근 |

권한 검사는 **소유자 → 그룹 → 기타 순서로, 처음 해당하는 부류 하나만** 봅니다.

## 3. 단계별 실습과 발견

### ① 읽기 전용(444) 파일도 지워진다

```bash
cd /srv/practice                              # 실습 폴더로 이동
# 1차: 디렉토리에 w가 있는 상태
echo hello > readonly.txt                     # hello가 적힌 파일 생성
chmod 444 readonly.txt                        # 모두 읽기만 가능하게 설정 (r--r--r--)
ls -l readonly.txt                            # 파일 권한 확인 / 남아 있는지 확인
rm -f readonly.txt                            # 파일 삭제 시도 (-f 확인 질문 없이)
ls -l readonly.txt                            # 파일 권한 확인 / 남아 있는지 확인
# 2차: 디렉토리의 w를 뺀 상태
echo hello > readonly.txt                     # hello가 적힌 파일 생성
chmod 444 readonly.txt                        # 모두 읽기만 가능하게 설정 (r--r--r--)
chmod u-w /srv/practice                       # 폴더 주인의 쓰기(w) 권한 제거
ls -ld /srv/practice                          # 폴더 자체의 권한·주인 확인
rm -f readonly.txt                            # 파일 삭제 시도 (-f 확인 질문 없이)
ls -l readonly.txt                            # 파일 권한 확인 / 남아 있는지 확인
chmod u+w /srv/practice                       # 폴더 주인의 w 권한 되돌리기
```
```text
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
ls: cannot access 'readonly.txt': No such file or directory      ← 1차: 삭제됨
dr-xr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
rm: cannot remove 'readonly.txt': Permission denied              ← 2차: 거부
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt         ← 파일 남음
```

| 시도 | 디렉토리 권한 | 결과 |
|---|---|---|
| 1차 | `drwxr-xr-x` (w 있음) | 삭제됨 |
| 2차 | `dr-xr-xr-x` (w 없음) | `Permission denied` |

→ 파일을 지울 수 있는지는 **파일 권한이 아니라 상위 디렉토리의 w 권한**이 정합니다. 삭제는 디렉토리에 적힌 "이름 목록"을 고치는 일이기 때문입니다.

### ② 그룹으로 공유 디렉토리의 경계를 만든다

```bash
mkdir /srv/practice/shared                    # 공유 폴더 생성
sudo chgrp devteam /srv/practice/shared       # 폴더의 그룹을 devteam으로 변경
sudo chmod 2770 /srv/practice/shared          # 주인·그룹 rwx, 나머지 ---, 2는 새 파일을 devteam 그룹으로 (setgid)
ls -ld /srv/practice/shared                   # 공유 폴더 권한 확인
```
```text
drwxrws--- 2 student devteam 4096 Dec 17 17:16 /srv/practice/shared
```

devuser(devteam 소속)로 접근 → **성공**
```bash
su - devuser                                  # devuser로 계정 전환 (비밀번호 입력)
echo memo > /srv/practice/shared/memo.txt     # 공유 폴더에 파일 생성
ls -l /srv/practice/shared                    # 공유 폴더 목록 보기
cat /srv/practice/shared/memo.txt             # 파일 내용 읽기
exit                                          # 원래 계정(student)으로 돌아가기
```
```text
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt
memo
```

guestuser(devteam 비소속)로 접근 → **거부**
```bash
su - guestuser                                # guestuser로 계정 전환
ls /srv/practice/shared                       # 공유 폴더 목록 보기 시도
cat /srv/practice/shared/memo.txt             # 파일 읽기 시도
touch /srv/practice/shared/memo2.txt          # 빈 파일 생성 시도
exit                                          # 원래 계정(student)으로 돌아가기
```
```text
ls: cannot open directory '/srv/practice/shared': Permission denied
cat: /srv/practice/shared/memo.txt: Permission denied
touch: cannot touch '/srv/practice/shared/memo2.txt': Permission denied
```

| 계정 | 해당 자리 | 권한 | 결과 |
|---|---|---|---|
| devuser | 그룹 (devteam) | `rws` | 만들기·읽기 성공 |
| guestuser | 기타 | `---` | 모두 거부 |

→ guestuser는 주인도 팀원도 아니라서 **기타 자리 `---`**가 거부를 만듭니다. memo.txt 자체는 기타에게 `r--`지만, 앞의 shared 디렉토리에 x가 없어 파일까지 갈 수 없습니다. setgid(`s`) 덕분에 새 파일의 그룹이 자동으로 devteam이 됐습니다.

### ③ 같은 "Permission denied"라도 원인이 다르다

**읽기 거부** (파일의 r 없음)
```bash
echo secret > /srv/practice/secret.txt        # secret이 적힌 파일 생성
chmod 000 /srv/practice/secret.txt            # 모든 권한 제거 (----------)
cat /srv/practice/secret.txt                  # 파일 읽기 시도
ls -l /srv/practice/secret.txt                # 원인 확인: 권한이 ---------- 인지
chmod 644 /srv/practice/secret.txt            # 복구: 주인 rw-, 나머지 r-- 로 읽기 권한 되돌리기
cat /srv/practice/secret.txt                  # 다시 읽기 → secret 출력되면 성공
```
```text
cat: /srv/practice/secret.txt: Permission denied
---------- 1 student student 7 Dec 17 17:16 /srv/practice/secret.txt
secret
```

**실행 거부** (파일의 x 없음)
```bash
printf '#!/bin/bash\nwhoami\n' > /srv/practice/run.sh # 내 이름을 출력하는 2줄짜리 스크립트 생성 (\n은 줄바꿈)
chmod a-x /srv/practice/run.sh                # 모두에게서 실행(x) 권한 제거
/srv/practice/run.sh                          # 스크립트 실행
echo $?                                       # 바로 앞 명령의 종료 코드 확인 (0 성공, 126 실행 권한 없음)
chmod u+x /srv/practice/run.sh                # 복구: 주인에게 실행(x) 권한 넣기
/srv/practice/run.sh                          # 스크립트 실행
echo $?                                       # 바로 앞 명령의 종료 코드 확인 (0 성공, 126 실행 권한 없음)
```
```text
-bash: /srv/practice/run.sh: Permission denied
126
student
0
```

**디렉토리 진입 거부** (디렉토리의 x 없음)
```bash
mkdir /srv/practice/locked                    # 잠금 실험용 폴더 생성
echo x > /srv/practice/locked/a.txt           # 폴더 안에 파일 하나 생성
chmod 600 /srv/practice/locked                # 폴더에서 들어가기(x) 권한 제거 (rw-------)
cd /srv/practice/locked                       # 폴더 안으로 들어가기 시도
cat /srv/practice/locked/a.txt                # 폴더 안 파일 읽기 시도
namei -l /srv/practice/locked/a.txt           # 경로의 모든 폴더 권한을 한 줄씩 보여 줌 → 막힌 곳 찾기
chmod 700 /srv/practice/locked                # 복구: 주인에게 rwx (들어가기 x 포함)
cd /srv/practice/locked && pwd                # 들어간 뒤 현재 위치 출력
```
```text
lab.sh: line 7: cd: /srv/practice/locked: Permission denied      ← 스크립트 안에서 실행해 앞에 lab.sh가 붙음
cat: /srv/practice/locked/a.txt: Permission denied
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
/srv/practice/locked
```

| 상황 | 진짜 원인 | 확인 명령 | 복구 |
|---|---|---|---|
| `cat secret.txt` | 파일에 r 없음 (`000`) | `ls -l` | `chmod 644` |
| `run.sh` 실행 (종료 코드 126) | 파일에 x 없음 | `ls -l`, `echo $?` | `chmod u+x` |
| `cd locked` / `cat locked/a.txt` | 디렉토리에 x 없음 (`600`) | `namei -l` | `chmod 700` |
| guestuser `cat shared/memo.txt` | 상위 디렉토리 기타 자리 `---` | `id guestuser`, `namei -l` | 그룹에 추가 |

→ `id`로 누가 실행했는지 확인하고, `namei -l <경로>`로 경로 전체의 권한을 확인하면 원인을 구분할 수 있습니다.

### ④ 프로세스는 실행한 계정의 권한으로 돈다

```bash
sleep 300 &                                   # 5분 동안 기다리는 프로그램을 내 계정으로 뒤에서(&) 실행
sudo sleep 300 &                              # 같은 프로그램을 root 권한으로 뒤에서 실행
ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep' # 실행 중인 프로세스 중 sleep만 계정·번호와 함께 보기
kill 205                                      # root의 sleep 종료 시도
sudo kill 205                                 # 관리자 권한으로 종료 → 성공
```
```text
USER                     PID    PPID COMMAND
student                  201      41 sleep      ← 그냥 실행
root                     205     204 sleep      ← sudo로 실행
kill: (205) - Operation not permitted
```
- `ps -eo user:20,pid,comm`: 실행 중인 프로세스를 계정·번호·이름으로 보여 줌
- `| grep sleep`: 그중 sleep이 들어간 줄만 골라냄

→ 같은 프로그램이라도 실행한 계정의 권한으로 동작합니다. 일반 계정은 root 프로세스를 종료할 수 없고 `sudo kill`로만 종료됩니다. 그래서 sudo는 계정 생성이나 시스템 경로 작업처럼 꼭 필요한 곳에만 씁니다(최소 권한 원칙).

## 재현 방법

Ubuntu 22.04에서 sudo를 쓸 수 있는 일반 계정으로 실행합니다(root로 실행하면 권한 거부가 재현되지 않습니다).
```bash
bash scripts/lab.sh 2>&1 | tee lab-output.txt # 전체 실습을 실행하고 출력을 화면과 파일에 함께 저장
```
비밀번호·키 파일은 저장소에 포함하지 않습니다.

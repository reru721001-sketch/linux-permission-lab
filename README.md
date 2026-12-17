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

---

## 목표 1. 계정을 만들고 전환한 뒤, 실행 주체를 확인한다

```bash
sudo groupadd devteam                         # devteam 그룹(팀) 생성
sudo useradd -m -s /bin/bash devuser          # devuser 계정 생성 (-m 홈 폴더, -s 사용할 셸)
sudo useradd -m -s /bin/bash guestuser        # guestuser 계정 생성
sudo passwd devuser                           # su 전환용 비밀번호 설정
sudo usermod -aG devteam devuser              # devuser만 devteam에 추가
id devuser                                    # devuser의 번호와 소속 그룹 확인
id guestuser                                  # guestuser의 번호와 소속 그룹 확인
su - devuser                                  # devuser로 계정 전환
whoami                                        # 지금 명령을 실행하는 계정 확인
exit                                          # student로 돌아가기
```
```text
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
devuser
```

- `whoami`는 **누가** 실행하는지, `id`는 그 계정이 **어느 그룹 소속인지** 보여 줍니다.
- devuser에게만 devteam이 있습니다.
- 권한이 거부되면, 먼저 '지금 누가 이 명령을 쳤는지'부터 확인하라. (`whoami`, `id`)

## 목표 2. 파일과 디렉토리에서 rwx가 결정하는 것

| 대상 | r | w | x | 실습 값 |
|---|---|---|---|---|
| 파일 | 내용 읽기 | 내용 수정 | 실행 | 444 (`r--r--r--`) |
| 디렉토리 | 목록 보기 | 안에 파일 생성·**삭제** | 들어가기·안의 파일 접근 | 555 (`r-xr-xr-x`) |

숫자는 r=4, w=2, x=1을 더한 값이고, 세 자리는 **주인 / 그룹 / 나머지** 순서입니다.

**확인한 실험:** 읽기 전용(444) 파일을 두 번 지워 봤습니다.
```bash
cd /srv/practice                              # 실습 폴더로 이동
echo hello > readonly.txt                     # 파일 생성
chmod 444 readonly.txt                        # 읽기 전용으로 설정
rm -f readonly.txt                            # 1차: 디렉토리에 w 있음 → 삭제됨
echo hello > readonly.txt                     # 같은 이름으로 다시 생성
chmod 444 readonly.txt                        # 다시 읽기 전용
chmod u-w /srv/practice                       # 디렉토리의 w 제거 (555)
rm -f readonly.txt                            # 2차: 거부됨
chmod u+w /srv/practice                       # 디렉토리의 w 되돌리기
```
```text
rm: cannot remove 'readonly.txt': Permission denied
```
→ 파일 권한은 두 번 다 444였습니다. 삭제는 디렉토리의 이름 목록을 고치는 일이라, **파일이 아니라 상위 디렉토리의 w**가 결정합니다.

## 목표 3. 그룹 경계를 만들고, 어느 자리가 거부를 만드는지 설명한다

```bash
mkdir /srv/practice/shared                    # 공유 폴더 생성
sudo chgrp devteam /srv/practice/shared       # 폴더의 그룹을 devteam으로 변경
sudo chmod 2770 /srv/practice/shared          # 주인·그룹 rwx, 나머지 ---, setgid
ls -ld /srv/practice/shared                   # 권한 확인
```
```text
drwxrws--- 2 student devteam 4096 Dec 17 17:16 /srv/practice/shared
```

| 계정 | 검사 과정 | 적용 자리 | 결과 |
|---|---|---|---|
| devuser | 주인 아님 → **devteam 팀원** | 그룹 `rws` | 파일 만들기·읽기 성공 |
| guestuser | 주인 아님 → 팀원 아님 → **나머지** | 기타 `---` | `Permission denied` |

guestuser로 접근한 결과:
```text
ls: cannot open directory '/srv/practice/shared': Permission denied
cat: /srv/practice/shared/memo.txt: Permission denied
touch: cannot touch '/srv/practice/shared/memo2.txt': Permission denied
```
→ 권한 검사는 **주인 → 그룹 → 기타 순서로 처음 맞는 자리 하나만** 봅니다. guestuser는 **기타 자리 `---`**에 걸려 거부됐습니다.

## 목표 4. 같은 거부 메시지라도 원인이 다르다

네 경우 모두 메시지는 `Permission denied`였지만 원인은 달랐습니다.

| 상황 | 원인 | 구분한 명령 | 복구 |
|---|---|---|---|
| `cat secret.txt` | 파일에 r 없음 (`000`) | `ls -l` → `----------` | `chmod 644` |
| `run.sh` 실행 | 파일에 x 없음 | `ls -l`, `echo $?` → **126** | `chmod u+x` |
| `cat locked/a.txt` | 상위 디렉토리에 x 없음 (`600`) | `namei -l` → `drw------- locked` | `chmod 700` |
| guestuser `cat shared/memo.txt` | 디렉토리 기타 자리 `---` | `id guestuser`, `namei -l` | 그룹에 추가 |

```bash
namei -l /srv/practice/locked/a.txt           # 경로의 모든 폴더 권한을 한 줄씩 → 막힌 곳 찾기
```
```text
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
```
→ locked 폴더에 x가 없어서 그 아래 파일까지 가지 못했습니다. 점검 순서는 `id`로 **누가** → `namei -l`로 **경로의 어느 폴더** → `ls -l`로 **파일 자체** 권한입니다.

## 목표 5. 프로세스 실행 계정을 확인하는 이유와 sudo 범위

```bash
sleep 300 &                                   # 내 계정으로 뒤에서 실행
sudo sleep 300 &                              # root 권한으로 뒤에서 실행
ps -eo user:20,pid,ppid,comm | grep sleep     # 실행 중인 sleep의 계정과 번호 보기
kill 205                                      # 일반 계정으로 root의 sleep 종료 시도
sudo kill 205                                 # 관리자 권한으로 종료
```
```text
student                  201      41 sleep
root                     205     204 sleep
kill: (205) - Operation not permitted
```
- 같은 프로그램이라도 **실행한 계정의 권한**으로 동작합니다. 그래서 프로세스가 무엇을 할 수 있는지는 실행 계정을 봐야 압니다.
- 일반 계정은 root 프로세스를 종료할 수 없었고, `sudo kill`로만 종료됐습니다.
- sudo는 **계정·그룹 생성, `/srv` 아래 작업, root 프로세스 종료**처럼 다른 계정 소유의 자원을 다룰 때만 씁니다 (최소 권한 원칙).

---

## 재현 방법

Ubuntu 22.04에서 sudo를 쓸 수 있는 **일반 계정**으로 실행합니다 (root로 실행하면 권한 거부가 재현되지 않습니다).
```bash
bash scripts/lab.sh 2>&1 | tee lab-output.txt # 전체 실습 실행, 출력을 화면과 파일에 함께 저장
```
비밀번호·키 파일은 저장소에 포함하지 않습니다.

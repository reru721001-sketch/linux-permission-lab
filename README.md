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

> [실제 실행 로그](lab-output.txt)에서 고른 기록입니다. 함께 실행한 명령은 출력과 짝지어 나눴습니다. 출력이 없는 명령도 있습니다. `#`은 설명, `$`는 실행한 명령입니다. 명령에 출력이 있으면 그 아래에 표시했습니다.

---

## 목표 1. 계정 생성과 전환

먼저 팀원과 외부인의 권한을 비교하기 위해 그룹 하나와 계정 두 개를 만들었습니다.

```console
$ sudo groupadd -f devteam                # 그룹 생성 (-f 이미 있으면 오류 없이 넘어감)
$ sudo useradd -m -s /bin/bash devuser    # 팀원 계정 생성 (-m 홈 디렉토리 생성, -s 로그인 셸 지정)
$ sudo useradd -m -s /bin/bash guestuser  # 외부인 계정 생성 (-m 홈 디렉토리 생성, -s 로그인 셸 지정)
$ sudo usermod -aG devteam devuser        # devteam에 추가 (-a 기존 소속 유지하며 추가, -G 보조 그룹 지정)
```

두 계정 중 `devuser`만 `devteam`에 추가했습니다. `id`로 확인해 보겠습니다.

```console
$ id devuser    # 팀원의 사용자 번호와 소속 그룹 확인
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
$ id guestuser  # 외부인의 사용자 번호와 소속 그룹 확인
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```

출력 맨 뒤를 보면 `devuser`에만 `devteam`이 표시됩니다.

```console
$ whoami                       # 현재 명령을 실행하는 계정 확인
student
$ sudo su - devuser -c whoami  # 계정 확인 (- 로그인 환경으로 전환, -c 지정한 명령 실행)
devuser
```

`whoami`는 지금 명령을 실행하는 계정을 보여 줍니다. 처음에는 `student`가 나왔고, `devuser`로 같은 명령을 실행하니 `devuser`가 나왔습니다.

<details>
<summary>이 목표의 상세 실습 명령과 출력 보기</summary>

### 계정과 그룹 만들기

```console
# devteam 그룹 만들기. 이미 있으면 그대로 둠.
$ sudo groupadd -f devteam
# 홈 폴더와 Bash 셸을 갖는 devuser 계정 만들기.
$ sudo useradd -m -s /bin/bash devuser
# 같은 방식으로 guestuser 계정 만들기.
$ sudo useradd -m -s /bin/bash guestuser
# devuser의 기존 그룹은 유지하고 devteam 추가.
$ sudo usermod -aG devteam devuser
# 현재 실습 계정 student도 devteam에 추가.
$ sudo usermod -aG devteam student
```

### 계정별 소속과 실행 주체 확인

```console
# devuser의 사용자 번호와 소속 그룹 확인.
$ id devuser
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)

# guestuser가 devteam에 속하는지 확인.
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)

# devteam의 그룹 번호와 구성원 확인.
$ getent group devteam
devteam:x:1001:devuser,student

# 지금 명령을 실행하는 계정 확인.
$ whoami
student

# devuser 권한으로 whoami를 실행해 계정 확인.
$ sudo -u devuser whoami
devuser

# guestuser 권한으로 whoami를 실행해 계정 확인.
$ sudo -u guestuser whoami
guestuser
```

- `id`와 `getent group`으로 그룹 소속을 확인합니다. 실습 계정 `student`와 `devuser`는 `devteam`에 속하고, `guestuser`는 속하지 않습니다.
- `whoami`로 명령을 실행하는 계정을 확인합니다. `sudo -u devuser whoami`의 출력은 `devuser`입니다. 로그인 셸로 직접 전환한 과정은 [직접 실습 기록](docs/practice-log.md)에서 볼 수 있습니다.

</details>

## 목표 2. 파일과 디렉토리의 권한

리눅스의 기본 권한은 읽기, 쓰기, 실행입니다. 표를 보시면 같은 권한도 파일과 디렉토리에서 의미가 다릅니다.

| 권한 | 파일 | 디렉토리 |
|---|---|---|
| `r` | 내용 읽기 | 이름 목록 보기 |
| `w` | 내용 수정 | 항목 만들기·삭제·이름 바꾸기 (일반적으로 `x`도 필요) |
| `x` | 실행 | 경로를 통과하거나 안으로 들어가기 |

그럼 읽기 전용 파일도 삭제할 수 있을까요? 파일 권한을 `444`로 설정하고 삭제해 봤습니다.

```console
$ echo hello > readonly.txt  # 파일에 hello 저장
$ chmod 444 readonly.txt     # 모두에게 읽기만 허용
$ rm -f readonly.txt                                   # 파일 삭제 (-f 확인 질문 생략, 없는 파일 무시)
$ ls -l readonly.txt                                   # 삭제 여부 확인 (-l 파일 정보 자세히 표시)
ls: cannot access 'readonly.txt': No such file or directory
```

삭제 후 `ls`로 확인하니 파일이 사라졌습니다. 이번에는 같은 파일을 다시 만들고 상위 디렉토리의 쓰기 권한만 뺐습니다.

```console
$ echo hello > readonly.txt  # 파일에 hello 저장
$ chmod 444 readonly.txt     # 모두에게 읽기만 허용
$ chmod u-w /srv/practice                              # 상위 폴더의 쓰기 권한 제거 (u 소유자, -w 쓰기 권한 제거)
$ rm -f readonly.txt                                   # 삭제 재시도 (-f 확인 질문 생략, 없는 파일 무시)
rm: cannot remove 'readonly.txt': Permission denied
```

이번에는 삭제가 거부됐습니다. 파일을 삭제하려면 보통 상위 디렉토리에 쓰기와 실행 권한이 필요한데, 두 번째에는 쓰기 권한이 없었기 때문입니다.

<details>
<summary>이 목표의 상세 실습 명령과 출력 보기</summary>

| 대상 | r | w | x | 실습 값 |
|---|---|---|---|---|
| 파일 | 내용 읽기 | 내용 수정 | 실행 | 444 (`r--r--r--`) |
| 디렉토리 | 목록 보기 | 안에 파일 생성·**삭제** | 들어가기·안의 파일 접근 | 555 (`r-xr-xr-x`) |

숫자는 r=4, w=2, x=1을 더한 값이고, 세 자리는 **주인 / 그룹 / 나머지** 순서입니다.

### 시도 1. 상위 디렉토리에 쓰기 권한이 있을 때

```console
# hello를 담은 파일을 만들고 읽기 전용(444)으로 변경.
$ echo hello > readonly.txt  # 파일에 hello 저장
$ chmod 444 readonly.txt     # 모두에게 읽기만 허용
# 파일이 읽기 전용인지 확인.
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt

# 읽기 전용 파일 삭제 시도. -f는 확인을 묻지 않음.
$ rm -f readonly.txt
# 파일이 실제로 사라졌는지 확인.
$ ls -l readonly.txt
ls: cannot access 'readonly.txt': No such file or directory
```

### 시도 2. 상위 디렉토리의 쓰기 권한을 뺀 뒤

```console
# 같은 읽기 전용 파일을 다시 만들기.
$ echo hello > readonly.txt  # 파일에 hello 저장
$ chmod 444 readonly.txt     # 모두에게 읽기만 허용
# 상위 디렉토리 소유자의 쓰기 권한 제거.
$ chmod u-w /srv/practice
# 상위 디렉토리와 파일의 권한을 나란히 확인.
$ ls -ld /srv/practice  # 폴더 자체(-d)의 상세 정보(-l) 확인
dr-xr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice

$ ls -l readonly.txt  # 파일 상세 정보(-l) 확인
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt

# 상위 디렉토리의 쓰기 권한이 없는 상태에서 삭제 시도.
$ rm -f readonly.txt
rm: cannot remove 'readonly.txt': Permission denied

# 삭제가 거부돼 파일이 남았는지 확인.
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt

# 상위 디렉토리 소유자의 쓰기 권한 복구.
$ chmod u+w /srv/practice
# 디렉토리 소유자의 쓰기 권한이 돌아왔는지 확인.
$ ls -ld /srv/practice
drwxr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice

# 실습용 읽기 전용 파일 정리.
$ rm -f readonly.txt
```

두 번 모두 파일 자체는 읽기 전용(`444`)이었습니다. 차이는 **상위 디렉토리의 쓰기 권한**입니다. 첫 번째는 `rm`이 성공하고 파일이 사라졌고, 두 번째는 `Permission denied`가 나오고 파일이 남았습니다.

</details>

## 목표 3. 그룹별 접근 권한 설정

이번에는 개발팀만 사용할 공유 폴더를 만들었습니다.

```console
$ sudo chgrp devteam /srv/practice/shared  # 공유 폴더의 소유 그룹을 devteam으로 변경
$ sudo chmod 2770 /srv/practice/shared     # 그룹 상속 설정 및 소유자와 그룹만 접근 허용
```

`chgrp`로 폴더의 소유 그룹을 바꿨습니다. `2770`의 앞자리 2는 새 파일이 폴더의 그룹을 물려받게 합니다. 뒤의 770은 소유자와 그룹에 모든 권한을 주고 외부인의 접근을 막습니다.

```console
$ sudo su - devuser -c 'whoami'  # 로그인 환경(-)에서 명령 실행(-c)
devuser

$ sudo su - devuser -c 'ls -l /srv/practice/shared'  # -l 파일 권한과 소유자 확인
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt

$ sudo su - devuser -c 'cat /srv/practice/shared/memo.txt'  # 메모 내용 확인
memo

$ sudo -u guestuser cat /srv/practice/shared/memo.txt                                           # 외부인으로 메모 읽기 시도 (-u 실행할 사용자 지정)
cat: /srv/practice/shared/memo.txt: Permission denied
```

팀원인 `devuser`는 `memo`를 읽었지만, `guestuser`는 공유 폴더에 들어갈 권한이 없어 같은 파일을 읽지 못했습니다.

<details>
<summary>이 목표의 상세 실습 명령과 출력 보기</summary>

### 공유 폴더 만들고 권한 확인

```console
# 실습 경로에 shared 디렉토리 만들기.
$ mkdir -p /srv/practice/shared
# shared 디렉토리의 소유 그룹을 devteam으로 변경.
$ sudo chgrp devteam /srv/practice/shared
# 팀원에게 접근을 허용하고, 새 파일도 devteam 그룹을 상속하게 설정.
$ sudo chmod 2770 /srv/practice/shared
# 다른 계정도 상위 경로를 통과할 수 있게 허용.
$ chmod o+x /srv/practice
# 상위 디렉토리와 shared의 권한 및 소유 그룹 확인.
$ ls -ld /srv/practice /srv/practice/shared
drwxr-xr-x 3 student student 4096 Dec 17 17:16 /srv/practice
drwxrws--- 2 student devteam 4096 Dec 17 17:16 /srv/practice/shared
```

### 팀원 `devuser`: 파일 만들기·목록 보기·읽기 성공

```console
# devuser 권한으로 공유 폴더에 memo.txt 만들기.
$ sudo -u devuser bash -c 'echo memo > /srv/practice/shared/memo.txt'
# devuser 로그인 셸에서 계정·파일 목록·파일 내용 확인.
$ sudo su - devuser -c 'whoami'  # 로그인 환경(-)에서 명령 실행(-c)
devuser

$ sudo su - devuser -c 'ls -l /srv/practice/shared'  # -l 파일 권한과 소유자 확인
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt

$ sudo su - devuser -c 'cat /srv/practice/shared/memo.txt'  # 메모 내용 확인
memo
```

### 외부인 `guestuser`: 목록 보기·읽기·만들기 거부

```console
# guestuser 권한으로 공유 폴더 목록 보기 시도.
$ sudo -u guestuser ls /srv/practice/shared
ls: cannot open directory '/srv/practice/shared': Permission denied

# guestuser 권한으로 공유 파일 읽기 시도.
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied

# guestuser 권한으로 공유 폴더에 새 파일 만들기 시도.
$ sudo -u guestuser touch /srv/practice/shared/memo2.txt
touch: cannot touch '/srv/practice/shared/memo2.txt': Permission denied
```

| 계정 | 검사 과정 | 적용 자리 | 결과 |
|---|---|---|---|
| devuser | 주인 아님 → **devteam 팀원** | 그룹 `rws` | 파일 만들기·읽기 성공 |
| guestuser | 주인 아님 → 팀원 아님 → **나머지** | 기타 `---` | `Permission denied` |

권한 검사는 **주인 → 그룹 → 기타** 순서로 처음 맞는 자리 하나만 봅니다. `guestuser`에는 기타 자리 `---`가 적용됐습니다.

</details>

## 목표 4. 같은 권한 오류, 원인은 세 가지

세 번 모두 `Permission denied`, 즉 권한이 거부됐다는 메시지가 나왔습니다. 어디서 막혔는지 하나씩 보겠습니다.

### ① 파일을 읽을 수 없을 때

```console
$ cat /srv/practice/secret.txt  # 파일 읽기
cat: /srv/practice/secret.txt: Permission denied

$ ls -l /srv/practice/secret.txt  # -l 권한과 소유자 확인
---------- 1 student student 7 Dec 17 17:16 /srv/practice/secret.txt
```

맨 앞에 긴 줄표만 보입니다. **읽기 권한인 `r`이 없어서** 파일을 열 수 없었습니다.

```console
$ chmod 644 /srv/practice/secret.txt  # 소유자는 읽기·쓰기, 나머지는 읽기 허용
$ cat /srv/practice/secret.txt  # 다시 읽기
secret
```

권한을 복구하니 파일 내용인 `secret`이 보입니다.

### ② 스크립트를 실행할 수 없을 때

```console
$ /srv/practice/run.sh  # 스크립트 실행
lab.sh: line 7: /srv/practice/run.sh: Permission denied

$ ls -l /srv/practice/run.sh  # -l 권한과 소유자 확인
-rw-r--r-- 1 student student 19 Dec 17 17:16 /srv/practice/run.sh
```

이번엔 읽기 권한은 있지만 **실행 권한인 `x`가 없습니다.** 그래서 소유자에게 실행 권한을 추가했습니다.

```console
$ chmod u+x /srv/practice/run.sh  # u 소유자, +x 실행 권한 추가
$ /srv/practice/run.sh  # 다시 실행
student
```

스크립트가 정상적으로 실행돼서 현재 계정 이름인 `student`가 나왔습니다.

### ③ 폴더 안의 파일에 접근할 수 없을 때

```console
$ cat /srv/practice/locked/a.txt  # 폴더 안의 파일 읽기
cat: /srv/practice/locked/a.txt: Permission denied
```

이번에는 파일까지 가는 길에 어느 폴더에서 막혔는지 확인했습니다.

```console
$ namei -l /srv/practice/locked/a.txt  # -l 경로별 권한과 소유자 확인
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
```

위에서부터 보면 `practice`까지는 `x`가 있는데 `locked`에서 사라집니다. **폴더에서 `x`는 안으로 들어갈 수 있는 권한입니다.**

```console
$ chmod 700 /srv/practice/locked  # 소유자에게만 읽기·쓰기·진입 허용
$ cd /srv/practice/locked  # 폴더에 다시 들어가기
$ pwd  # 현재 위치 확인
/srv/practice/locked
```

현재 위치가 `/srv/practice/locked`로 나왔습니다. 이제 폴더에 들어갈 수 있습니다.

세 사례를 통해 권한 오류가 나면 파일 자체의 권한과 파일까지 가는 경로의 권한을 함께 확인해야 한다는 걸 배웠습니다.

<details>
<summary>이 목표의 상세 실습 명령과 출력 보기</summary>

네 경우 모두 메시지는 `Permission denied`였지만 원인은 달랐습니다.

| 상황 | 원인 | 구분한 명령 | 복구 |
|---|---|---|---|
| `cat secret.txt` | 파일에 r 없음 (`000`) | `ls -l` → `----------` | `chmod 644` |
| `run.sh` 실행 | 파일에 x 없음 | `ls -l`, `echo $?` → **126** | `chmod u+x` |
| `cat locked/a.txt` | 상위 디렉토리에 x 없음 (`600`) | `namei -l` → `drw------- locked` | `chmod 700` |
| guestuser `cat shared/memo.txt` | 디렉토리 기타 자리 `---` | `id guestuser`, `namei -l` | 그룹에 추가 |

### 4-1. 파일 읽기 거부 → 읽기 권한 복구

```console
# 읽기 권한을 시험할 예제 파일 만들기.
$ echo secret > /srv/practice/secret.txt
# 파일의 읽기·쓰기·실행 권한을 모두 제거.
$ chmod 000 /srv/practice/secret.txt
# 읽기 권한이 없는 상태에서 파일 읽기 시도.
$ cat /srv/practice/secret.txt
cat: /srv/practice/secret.txt: Permission denied

# 파일 권한과 소유자·그룹을 두 형식으로 확인.
$ ls -l /srv/practice/secret.txt  # 파일 상세 정보(-l) 확인
---------- 1 student student 7 Dec 17 17:16 /srv/practice/secret.txt

$ stat -c '%A %U %G' /srv/practice/secret.txt  # 권한과 소유자, 그룹만 지정해 출력(-c)
---------- student student

# 소유자의 읽기·쓰기를 복구하고, 나머지에는 읽기만 허용.
$ chmod 644 /srv/practice/secret.txt
# 권한을 복구한 뒤 파일을 다시 읽어 확인.
$ cat /srv/practice/secret.txt
secret
```

### 4-2. 파일 실행 거부 → 실행 권한 복구

```console
# 실행 파일에 어떤 명령이 들어 있는지 확인.
$ cat /srv/practice/run.sh
#!/bin/bash
whoami

# 실행 권한을 부여한 뒤 스크립트를 한 번 실행.
$ chmod 755 /srv/practice/run.sh
$ /srv/practice/run.sh
student

# 모든 계정의 실행 권한 제거.
$ chmod a-x /srv/practice/run.sh
# 실행을 시도하고 직전 명령의 종료 코드를 출력.
$ /srv/practice/run.sh
lab.sh: line 7: /srv/practice/run.sh: Permission denied

$ echo "exit code: $?"  # 직전 명령의 종료 코드 확인
exit code: 126

# 실행 권한이 제거된 파일 모드 확인.
$ ls -l /srv/practice/run.sh
-rw-r--r-- 1 student student 19 Dec 17 17:16 /srv/practice/run.sh

# 파일 소유자에게만 실행 권한 다시 부여.
$ chmod u+x /srv/practice/run.sh
# 스크립트를 다시 실행해 출력과 성공 코드 확인.
$ /srv/practice/run.sh  # 스크립트 실행
student

$ echo "exit code: $?"  # 직전 명령의 종료 코드 확인
exit code: 0
```

### 4-3. 디렉토리 진입 거부 → 디렉토리 진입 권한 복구

```console
# 진입 권한을 시험할 디렉토리와 예제 파일 만들기.
$ mkdir -p /srv/practice/locked
$ echo x > /srv/practice/locked/a.txt
# 디렉토리의 진입 권한(x)을 모두 제거.
$ chmod 600 /srv/practice/locked
# 진입 권한이 없는 디렉토리로 이동 시도.
$ cd /srv/practice/locked
lab.sh: line 7: cd: /srv/practice/locked: Permission denied

# 진입 권한이 막힌 디렉토리의 파일 읽기 시도.
$ cat /srv/practice/locked/a.txt
cat: /srv/practice/locked/a.txt: Permission denied

# 디렉토리 모드와 경로 각 단계의 접근 권한 확인.
$ ls -ld /srv/practice/locked  # 폴더 자체(-d)의 상세 정보(-l) 확인
drw------- 2 student student 4096 Dec 17 17:16 /srv/practice/locked

$ namei -l /srv/practice/locked/a.txt  # 경로별 권한과 소유자 확인(-l)
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied

# 디렉토리 소유자에게만 읽기·쓰기·진입 권한 부여.
$ chmod 700 /srv/practice/locked
# 디렉토리에 다시 들어가 현재 위치로 성공 여부 확인.
$ cd /srv/practice/locked
$ pwd
/srv/practice/locked
```

### 4-4. 외부 계정의 공유 파일 읽기 거부

```console
# 그룹에 속하지 않은 guestuser로 공유 파일 읽기 시도.
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied

# 경로를 따라가며 shared의 그룹과 권한 확인.
$ namei -l /srv/practice/shared/memo.txt
f: /srv/practice/shared/memo.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drwxrws--- student devteam shared
-rw-rw-r-- devuser devteam memo.txt

# guestuser가 devteam 소속이 아닌지 확인.
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```

> `exit code: 126`은 파일은 있지만 실행할 수 없었다는 뜻입니다. 실행 권한을 준 뒤에는 `student`가 출력되고 종료 코드는 `0`입니다.

같은 `Permission denied`라도 `id`로 **누가** 실행했는지, `namei -l`로 **경로의 어디**에서 막혔는지, `ls -l`로 **파일 자체**의 권한을 구분할 수 있습니다.

</details>

## 목표 5. 프로세스 실행 계정과 sudo

마지막으로 `ps`로 두 `sleep` 프로세스의 실행 계정과 프로세스 번호인 PID를 확인했습니다.

```console
$ ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep'  # sleep 조회 (-e 모든 프로세스, -o 출력 항목 지정, -E 확장 정규식으로 USER 또는 sleep 검색)
USER                     PID    PPID COMMAND
student                  201      41 sleep
root                     205     204 sleep
```

201은 `student`가, 205는 `root`가 실행했습니다. 먼저 일반 계정으로 205를 종료해 봤습니다.

```console
$ kill 205  # 일반 계정으로 root 프로세스 종료 시도
lab.sh: line 7: kill: (205) - Operation not permitted
```

권한이 없어 거부됐습니다. 그래서 제 프로세스는 `kill`로 종료하고, `root`의 실습용 프로세스를 종료할 때만 `sudo`를 붙였습니다.

```console
$ kill 201       # 내 실습 프로세스 종료
$ sudo kill 205  # 관리자 권한으로 root의 실습 프로세스 종료
```

다시 실습할 때는 PID가 달라질 수 있으니 `ps`로 직접 실행한 프로세스의 번호를 먼저 확인합니다.

<details>
<summary>이 목표의 상세 실습 명령과 출력 보기</summary>

아래 PID는 실행 당시 값입니다. 직접 실습할 때는 같은 숫자를 복사하지 말고, 본인이 띄운 `sleep`의 PID를 `ps`로 확인합니다.

### 실행 계정 확인

```console
# sleep 프로세스의 실행 계정·PID·부모 PID 확인.
$ ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep'
USER                     PID    PPID COMMAND
student                  201      41 sleep
root                     205     204 sleep
```

### 일반 계정과 관리자의 종료 결과 비교

```console
# 일반 계정으로 root가 실행한 실습용 sleep 종료 시도.
$ kill 205
lab.sh: line 7: kill: (205) - Operation not permitted

# 일반 계정으로 자기 실습용 sleep 종료.
$ kill 201
# 관리자 권한으로 root의 실습용 sleep 종료.
$ sudo kill 205
# 종료 후 sleep 프로세스가 남았는지 확인.
$ ps -eo user:20,pid,comm | grep sleep
```

`student`는 자기 프로세스(201)를 종료할 수 있지만, `root` 프로세스(205)를 일반 권한으로 종료하면 `Operation not permitted`가 나옵니다. 종료 후 마지막 확인 명령에는 `sleep`이 출력되지 않았습니다.

</details>

---

## 재현 방법

Ubuntu 22.04에서 sudo를 쓸 수 있는 **일반 계정**으로 실행합니다 (root로 실행하면 권한 거부가 재현되지 않습니다).
```bash
bash scripts/lab.sh 2>&1 | tee lab-output.txt # 전체 실습 실행, 출력을 화면과 파일에 함께 저장
```
비밀번호·키 파일은 저장소에 포함하지 않습니다.

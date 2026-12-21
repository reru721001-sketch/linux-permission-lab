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

> [실제 실행 로그](lab-output.txt)에서 고른 기록입니다. `#`은 설명, `$`는 실행한 명령입니다. 명령에 출력이 있으면 그 아래에 표시했습니다.

---

## 목표 1. 계정을 만들고 전환한 뒤, 실행 주체를 확인한다

### 🎤 발표 대본

먼저 같은 서버를 사용하는 두 사람이 있다고 가정해 보겠습니다. 한 명은 개발팀 직원이고, 다른 한 명은 팀 외부인입니다. 나중에 두 사람이 같은 공유 폴더에 접근했을 때 어떤 차이가 생기는지 비교하려고 합니다.

#### 1. 개발팀과 사용자 계정 만들기

```console
$ sudo groupadd -f devteam
```

먼저 `groupadd`로 개발팀을 뜻하는 `devteam` 그룹을 만들었습니다. 계정과 그룹을 관리하려면 관리자 권한이 필요해서 앞에 `sudo`를 붙였습니다. 여기서 `-f`는 같은 이름의 그룹이 이미 있으면 오류 없이 넘어가도록 하는 옵션입니다.

```console
$ sudo useradd -m -s /bin/bash devuser
$ sudo useradd -m -s /bin/bash guestuser
```

이어서 `useradd`로 두 계정을 만들었습니다. 첫 번째 계정인 `devuser`는 팀원 역할을, 두 번째 계정인 `guestuser`는 외부인 역할을 맡습니다.

두 줄에 공통으로 들어간 옵션을 보겠습니다. `-m`은 각 사용자의 홈 디렉토리를 만들어 줍니다. `-s` 뒤에는 로그인할 때 사용할 셸을 지정합니다. 여기서는 두 계정 모두 Bash를 사용하도록 설정했습니다.

#### 2. 두 계정의 그룹 소속 비교하기

```console
$ sudo usermod -aG devteam devuser
```

이제 새로 만든 두 계정 중에서 `devuser`만 개발팀에 추가했습니다. `usermod`는 기존 계정의 정보를 변경하는 명령어입니다. 대문자 `G`로 보조 그룹을 지정하고, 앞에 소문자 `a`를 붙여 기존 보조 그룹도 그대로 유지했습니다.

그럼 실제로 두 계정의 소속이 달라졌는지 `id`로 확인해 보겠습니다.

```console
$ id devuser
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```

출력에서 `uid`는 사용자 번호이고, `gid`는 기본 그룹 번호입니다. 지금 비교할 부분은 맨 뒤의 `groups`입니다.

첫 번째 결과 끝에는 `devteam`이 보입니다. 두 번째 결과에는 `guestuser`만 보입니다. 이걸로 두 계정 중 `devuser`만 개발팀에 속한다는 걸 확인했습니다.

#### 3. 명령을 실행한 계정 확인하기

그런데 지금까지 제가 명령을 입력한 계정은 어느 쪽일까요? 현재 명령을 실행하는 계정의 이름을 알려 주는 `whoami`로 확인해 보겠습니다.

```console
$ whoami
student
```

결과는 실습을 시작할 때 사용한 `student`입니다. 계정을 새로 만들어도 제가 사용 중인 계정은 그대로입니다. 이번에는 같은 명령을 `devuser`로 실행해 보겠습니다.

```console
$ sudo su - devuser -c whoami
devuser
```

여기서 `su - devuser`는 해당 사용자의 로그인 환경으로 전환하고, `-c`는 뒤에 적은 명령을 실행하도록 합니다. 이번에는 `devuser`가 출력됐습니다. 이 명령이 끝나면 다시 원래의 `student` 셸로 돌아옵니다.

정리하면 **그룹 소속은 `id`로, 지금 명령을 실행하는 계정은 `whoami`로 확인했습니다.** 이제 `student` 계정으로 돌아와서, 같은 사용자가 같은 파일을 삭제해도 결과가 달라지는 경우를 살펴보겠습니다.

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

## 목표 2. 파일과 디렉토리에서 rwx가 결정하는 것

### 🎤 발표 대본

**읽기 전용 파일도 삭제할 수 있을까요?** 이 질문에 답하기 위해 파일의 권한은 그대로 두고, 파일이 들어 있는 디렉토리의 권한만 바꿔 보겠습니다.

#### 1. 파일과 디렉토리의 권한 비교하기

먼저 표를 보시면 리눅스의 기본 권한 세 가지가 나옵니다. 위에서부터 읽기, 쓰기, 실행을 뜻하는 `r`, `w`, `x`입니다.

| 권한 | 파일 | 디렉토리 |
|---|---|---|
| `r` | 내용 읽기 | 이름 목록 보기 |
| `w` | 내용 수정 | 항목 만들기·삭제·이름 바꾸기 (일반적으로 `x`도 필요) |
| `x` | 실행 | 경로를 통과하거나 안으로 들어가기 |

첫 번째 줄부터 보겠습니다. 읽기 권한이 있으면 파일에서는 내용을 읽을 수 있고, 디렉토리에서는 안에 어떤 이름들이 있는지 볼 수 있습니다.

두 번째 줄의 쓰기 권한이 오늘 실험의 핵심입니다. 파일에 글을 쓰면 파일 내용이 바뀝니다. 반면 파일을 만들거나 삭제하면 그 파일이 들어 있는 디렉토리의 목록이 바뀝니다.

마지막으로 `x`는 파일에서는 실행을 뜻하고, 디렉토리에서는 그 경로를 통과할 수 있다는 뜻입니다. 디렉토리 안에서 파일을 만들거나 삭제하려면 일반적으로 쓰기 권한과 이 통과 권한이 함께 필요합니다.

#### 2. 첫 번째 시도 — 읽기 전용 파일 삭제하기

`/srv/practice` 디렉토리에서 파일을 하나 만들고 읽기 전용으로 설정했습니다.

```console
$ echo hello > readonly.txt && chmod 444 readonly.txt
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
```

첫 줄에서 `echo`로 출력한 hello를 `>` 기호로 파일에 저장했습니다. 가운데 `&&`는 앞의 명령이 성공하면 뒤의 명령을 실행하라는 뜻입니다. 이어서 `chmod`로 권한을 바꿨습니다.

여기서 444가 왜 읽기 전용인지 살펴보겠습니다. 읽기는 4, 쓰기는 2, 실행은 1이고, 필요한 값을 더해서 권한을 표시합니다. 세 자리는 왼쪽부터 소유자, 그룹, 기타 사용자 순서입니다. 세 자리 모두 4니까 누구에게나 읽기만 허용한 상태입니다.

바로 아래 `ls -l` 출력에서도 맨 앞의 파일 종류 표시를 빼고 보면 `r--`가 세 번 반복됩니다. 그럼 이 파일을 삭제해 보겠습니다.

```console
$ rm -f readonly.txt
$ ls -l readonly.txt
ls: cannot access 'readonly.txt': No such file or directory
```

마지막 줄에 파일을 찾을 수 없다고 나옵니다. 이 메시지는 삭제한 뒤에 파일을 다시 찾아본 `ls`에서 나온 겁니다. 즉, **첫 번째 삭제는 성공했습니다.**

여기서 `rm`의 `-f`는 삭제 확인 질문을 생략해 줍니다. 권한 검사도 건너뛸 수 있는지는 두 번째 시도에서 확인해 보겠습니다.

#### 3. 두 번째 시도 — 상위 디렉토리의 쓰기 권한 빼기

```console
$ echo hello > readonly.txt && chmod 444 readonly.txt
$ chmod u-w /srv/practice
$ ls -ld /srv/practice; ls -l readonly.txt
dr-xr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
```

먼저 같은 파일을 다시 만들고 권한도 똑같이 444로 설정했습니다. 이번에 달라진 건 두 번째 줄입니다. `u`는 소유자를 뜻하고, `-w`는 쓰기 권한을 빼라는 뜻입니다. 적용한 대상은 파일이 들어 있는 `/srv/practice` 디렉토리입니다.

`ls -ld`에서 `-d`를 붙이면 디렉토리 자체의 정보를 볼 수 있습니다. 첫 번째 출력에서 맨 앞의 `d` 다음을 보시면 `r-x`입니다. 소유자인 `student`가 디렉토리에 들어갈 수는 있지만 쓰기 권한은 빠져 있습니다. 아래쪽 파일은 여전히 읽기 전용입니다.

이 상태에서 아까와 똑같은 삭제 명령을 실행해 보겠습니다.

```console
$ rm -f readonly.txt
rm: cannot remove 'readonly.txt': Permission denied
$ ls -l readonly.txt
-r--r--r-- 1 student student 6 Dec 17 17:16 readonly.txt
```

이번에는 `rm`에서 바로 권한이 거부됐습니다. 아래에 파일 정보도 그대로 남아 있습니다. 같은 `-f` 옵션을 사용해도 필요한 권한이 없으면 삭제할 수 없다는 걸 확인했습니다.

#### 4. 권한 복구하고 결과 정리하기

```console
$ chmod u+w /srv/practice
$ ls -ld /srv/practice
drwxr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
$ rm -f readonly.txt
```

마지막으로 `u+w`로 디렉토리 소유자에게 쓰기 권한을 돌려줬습니다. 출력에서 소유자 권한이 `r-x`에서 `rwx`로 바뀐 걸 확인하고 실습 파일을 삭제했습니다.

처음 질문으로 돌아가 보겠습니다. **읽기 전용 파일도 삭제할 수 있습니다.** 두 번 모두 파일은 444였고, 상위 디렉토리의 통과 권한도 있었습니다. 이번 실험에서 삭제 성공과 실패를 가른 건 상위 디렉토리의 쓰기 권한이었습니다.

다음으로는 첫 번째 실습에서 만든 두 계정을 사용해 보겠습니다. 같은 공유 폴더에 팀원과 외부인이 각각 접근하면 어떤 차이가 생기는지 확인해 보겠습니다.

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
$ echo hello > readonly.txt && chmod 444 readonly.txt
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
$ echo hello > readonly.txt && chmod 444 readonly.txt
# 상위 디렉토리 소유자의 쓰기 권한 제거.
$ chmod u-w /srv/practice
# 상위 디렉토리와 파일의 권한을 나란히 확인.
$ ls -ld /srv/practice; ls -l readonly.txt
dr-xr-xr-x 2 student student 4096 Dec 17 17:16 /srv/practice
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

## 목표 3. 그룹 경계를 만들고, 어느 자리가 거부를 만드는지 설명한다

**설명 포인트.** `2770`에서 앞의 `2`는 새 파일이 디렉토리의 그룹을 상속하게 하는 setgid예요. 뒤의 `770`은 **소유자 `rwx` / 그룹 `rwx` / 기타 `---`**예요. 이 실습에서 `devuser`는 소유자가 아니지만 `devteam` 소속이라 그룹 권한을 받아요. `guestuser`는 소유자도 그룹원도 아니라 **기타의 `---`**가 적용돼 거부돼요.

```console
# 공유 폴더의 그룹을 바꾸고 권한 지정
$ sudo chgrp devteam /srv/practice/shared
$ sudo chmod 2770 /srv/practice/shared

# 팀원은 파일을 읽을 수 있음
$ sudo su - devuser -c 'whoami; ls -l /srv/practice/shared; cat /srv/practice/shared/memo.txt'
devuser
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt
memo

# 그룹 외부인은 같은 파일 읽기가 거부됨
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied
```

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
$ sudo su - devuser -c 'whoami; ls -l /srv/practice/shared; cat /srv/practice/shared/memo.txt'
devuser
total 4
-rw-rw-r-- 1 devuser devteam 5 Dec 17 17:16 memo.txt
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

## 목표 4. 같은 거부 메시지라도 원인이 다르다

**설명 포인트.** `Permission denied`만 보고 원인을 단정하면 안 돼요. `id`로 **실행 계정과 소속 그룹**, `namei -l`로 **경로에 있는 디렉토리들의 권한**, `ls -l`로 **파일 자체의 권한**을 확인해요.

| 거부된 동작 | 확인 방법 | 실제 원인 |
|---|---|---|
| `secret.txt` 읽기 | `ls -l` | 파일에 읽기 권한 `r`이 없음 |
| `run.sh` 실행 | `ls -l`, `echo $?` | 파일에 실행 권한 `x`가 없음. 종료 코드 `126` |
| `locked/a.txt` 읽기 | `namei -l` | 상위 디렉토리 `locked`에 진입 권한 `x`가 없음 |
| `guestuser`의 공유 파일 읽기 | `id guestuser`, `namei -l` | 공유 디렉토리에서 적용되는 기타 권한이 `---` |

```console
# 파일을 읽으려다 거부됨
$ cat /srv/practice/locked/a.txt
cat: /srv/practice/locked/a.txt: Permission denied

# 파일까지 가는 도중 locked에서 막혔는지 확인
$ ls -ld /srv/practice/locked; namei -l /srv/practice/locked/a.txt
drw------- 2 student student 4096 Dec 17 17:16 /srv/practice/locked
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
```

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
$ ls -l /srv/practice/secret.txt; stat -c '%A %U %G' /srv/practice/secret.txt
---------- 1 student student 7 Dec 17 17:16 /srv/practice/secret.txt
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
$ chmod 755 /srv/practice/run.sh && /srv/practice/run.sh
student

# 모든 계정의 실행 권한 제거.
$ chmod a-x /srv/practice/run.sh
# 실행을 시도하고 직전 명령의 종료 코드를 출력.
$ /srv/practice/run.sh; echo "exit code: $?"
lab.sh: line 7: /srv/practice/run.sh: Permission denied
exit code: 126

# 실행 권한이 제거된 파일 모드 확인.
$ ls -l /srv/practice/run.sh
-rw-r--r-- 1 student student 19 Dec 17 17:16 /srv/practice/run.sh

# 파일 소유자에게만 실행 권한 다시 부여.
$ chmod u+x /srv/practice/run.sh
# 스크립트를 다시 실행해 출력과 성공 코드 확인.
$ /srv/practice/run.sh; echo "exit code: $?"
student
exit code: 0
```

### 4-3. 디렉토리 진입 거부 → 디렉토리 진입 권한 복구

```console
# 진입 권한을 시험할 디렉토리와 예제 파일 만들기.
$ mkdir -p /srv/practice/locked && echo x > /srv/practice/locked/a.txt
# 디렉토리의 진입 권한(x)을 모두 제거.
$ chmod 600 /srv/practice/locked
# 진입 권한이 없는 디렉토리로 이동 시도.
$ cd /srv/practice/locked
lab.sh: line 7: cd: /srv/practice/locked: Permission denied

# 진입 권한이 막힌 디렉토리의 파일 읽기 시도.
$ cat /srv/practice/locked/a.txt
cat: /srv/practice/locked/a.txt: Permission denied

# 디렉토리 모드와 경로 각 단계의 접근 권한 확인.
$ ls -ld /srv/practice/locked; namei -l /srv/practice/locked/a.txt
drw------- 2 student student 4096 Dec 17 17:16 /srv/practice/locked
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied

# 디렉토리 소유자에게만 읽기·쓰기·진입 권한 부여.
$ chmod 700 /srv/practice/locked
# 디렉토리에 다시 들어가 현재 위치로 성공 여부 확인.
$ cd /srv/practice/locked && pwd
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

## 목표 5. 프로세스 실행 계정을 확인하는 이유와 sudo 범위

**설명 포인트.** 같은 `sleep`을 실행해도, **어느 계정이 실행했느냐**에 따라 다른 계정이 그 프로세스를 종료할 수 있는지가 달라져요. `ps`에서 USER와 PID를 확인한 뒤, 내 프로세스는 일반 권한으로 종료해요. 이 실습에서 `sudo`는 계정·그룹 관리, 시스템 경로에 실습 폴더를 만드는 등 관리자 권한이 필요한 단계와 root 소유 실습 프로세스를 종료할 때만 써요. 모든 명령에 붙이는 게 아니에요.

```console
# 같은 sleep이라도 실행 계정이 다름
$ ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep'
USER                     PID    PPID COMMAND
student                  201      41 sleep
root                     205     204 sleep

# root 소유 프로세스는 일반 계정으로 종료할 수 없음
$ kill 205
lab.sh: line 7: kill: (205) - Operation not permitted

# 내 실습용 프로세스는 일반 권한, root의 것은 관리자 권한
$ kill 201
$ sudo kill 205
```

> PID 숫자는 그때의 출력입니다. 다시 실습할 땐 숫자를 복사하지 말고 본인이 띄운 프로세스의 PID를 확인하세요.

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

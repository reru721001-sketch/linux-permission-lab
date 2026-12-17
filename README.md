# Linux 계정·권한 실습

여러 사람이 함께 쓰는 서버에서는 **누가 무엇을 할 수 있는지** 정해 둬야 합니다. 이 실습에서는 사용자와 그룹을 만들고 파일·디렉토리 권한을 바꿔 가면서, 같은 파일이라도 계정에 따라 결과가 어떻게 달라지는지 직접 확인했습니다.

- 환경: Ubuntu 22.04.5 LTS (WSL2), 작업 계정 `student` (sudo 가능한 일반 계정)
- 실습 디렉토리: `/srv/practice`

## 문서 구성

| 파일 | 내용 |
|---|---|
| [docs/checklist.md](docs/checklist.md) | 산출물 1: 계정과 권한 점검 체크리스트 |
| [docs/failure-recovery.md](docs/failure-recovery.md) | 산출물 2: 권한 실패 3종 재현과 복구 |
| [docs/bonus.md](docs/bonus.md) | 보너스: 계정별 접근 범위 표 |
| [scripts/lab.sh](scripts/lab.sh) | 실습 전체 명령어 스크립트 |
| [lab-output.txt](lab-output.txt) | 스크립트 실행 출력 원문 |

## 1. 계정과 그룹

| 계정 | 역할 | 소속 |
|---|---|---|
| `student` | 실습 진행 계정 (sudo 가능) | student, sudo, devteam |
| `devuser` | 팀 구성원 | devuser, **devteam** |
| `guestuser` | 팀 외부인 | guestuser |

```text
$ id devuser
uid=1001(devuser) gid=1002(devuser) groups=1002(devuser),1001(devteam)
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```

### 계정 전환과 실행 주체 확인
`su - 계정`으로 다른 계정으로 바꾸고, `whoami`로 **지금 명령을 실행하는 주체가 누구인지** 확인했습니다.

```text
$ whoami
student
$ su - devuser
Password:
$ whoami
devuser
$ exit
logout
$ whoami
student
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
└───────── d = 디렉토리
```

숫자로는 r=4, w=2, x=1을 더합니다. 예: `rwx`=7, `r-x`=5, `r--`=4이므로 `444` = `r--r--r--`입니다.

| 대상 | r | w | x |
|---|---|---|---|
| 파일 | 내용 읽기 | 내용 수정 | 실행 |
| 디렉토리 | 목록 보기 | 안에 파일 생성·**삭제** | 진입(`cd`)·안의 파일 접근 |

권한 검사는 **소유자 → 그룹 → 기타 순서로, 처음 해당하는 부류 하나만** 봅니다.

## 3. 핵심 발견

### ① 읽기 전용(444) 파일도 지워진다
| 시도 | 디렉토리 권한 | 결과 |
|---|---|---|
| 1차 | `drwxr-xr-x` (w 있음) | 삭제됨 |
| 2차 | `dr-xr-xr-x` (w 없음) | `rm: cannot remove 'readonly.txt': Permission denied` |

→ 파일을 지울 수 있는지는 **파일 권한이 아니라 상위 디렉토리의 w 권한**이 정합니다. 삭제는 디렉토리에 적힌 "이름 목록"을 고치는 일이기 때문입니다.

### ② 그룹으로 공유 디렉토리의 경계를 만든다
`/srv/practice/shared`를 `2770`(`drwxrws---`, 그룹 devteam)으로 설정했습니다.
- devuser(그룹 자리 `rws`): 읽기·쓰기 성공
- guestuser(기타 자리 `---`): `Permission denied`

### ③ 같은 "Permission denied"라도 원인이 다르다
| 상황 | 진짜 원인 | 복구 |
|---|---|---|
| `cat secret.txt` | 파일에 r 없음 (`000`) | `chmod 644` |
| `./run.sh` (종료 코드 126) | 파일에 x 없음 | `chmod u+x` |
| `cd locked` | 디렉토리에 x 없음 (`600`) | `chmod 700` |
| guestuser `cat shared/memo.txt` | 상위 디렉토리 기타 자리 `---` | 그룹에 추가 |

→ `id`로 누가 실행했는지 확인하고, `namei -l <경로>`로 경로 전체의 권한을 확인하면 원인을 구분할 수 있습니다.

### ④ 프로세스는 실행한 계정의 권한으로 돈다
```text
USER                     PID    PPID COMMAND
student                  201      41 sleep      ← 그냥 실행
root                     205     204 sleep      ← sudo로 실행
$ kill 205
kill: (205) - Operation not permitted
```
→ 일반 계정은 root 프로세스를 종료할 수 없습니다. 그래서 sudo는 계정 생성이나 시스템 경로 작업처럼 꼭 필요한 곳에만 씁니다(최소 권한 원칙).

## 4. 계정별 접근 범위 (보너스 요약)

| 계정 | /srv/practice | /srv/practice/shared |
|---|---|---|
| student | 목록·생성·진입 모두 됨 | 모두 됨 |
| devuser | 목록·진입만 됨 (생성 거부) | 모두 됨 |
| guestuser | 목록·진입만 됨 (생성 거부) | 모두 거부 |

## 재현 방법

Ubuntu 22.04에서 sudo를 쓸 수 있는 일반 계정으로 실행합니다(root로 실행하면 권한 거부가 재현되지 않습니다).
```bash
bash scripts/lab.sh 2>&1 | tee lab-output.txt
```
비밀번호·키 파일은 저장소에 포함하지 않습니다.

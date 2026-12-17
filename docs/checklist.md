# 계정과 권한 점검 체크리스트

> 결과 칸의 `<붙여넣기>` 는 `scripts/lab.sh` 실행 결과(lab-output.txt)의 해당 출력 원문으로 바꾼다.

| 항목 | 확인 명령어 | 결과 |
|---|---|---|
| 실습 디렉토리 소유자 | `ls -ld /srv/practice` | `<붙여넣기>` |
| devuser 그룹 소속 | `id devuser` | `<붙여넣기>` (groups= 에 devteam 포함) |
| guestuser 그룹 소속 | `id guestuser` | `<붙여넣기>` (devteam 없음) |
| devteam 구성원 | `getent group devteam` | `<붙여넣기>` |
| 계정 전환 확인 | `su - devuser` → `whoami` | `devuser` |
| 읽기 전용 파일 삭제 1차 | `chmod 444 readonly.txt; rm -f readonly.txt; ls -l readonly.txt` | 삭제됨 (`No such file or directory`) |
| 읽기 전용 파일 삭제 2차 | `chmod u-w /srv/practice; rm -f readonly.txt` | `rm: cannot remove 'readonly.txt': Permission denied`, 파일 남음 |
| 공유 디렉토리 권한 | `ls -ld /srv/practice/shared` | `drwxrws--- ... devteam ...` |
| devuser 접근 (성공) | `su - devuser` → `ls -l /srv/practice/shared`, `cat memo.txt` | `<붙여넣기>` |
| guestuser 접근 (거부) | `sudo -u guestuser cat /srv/practice/shared/memo.txt` | `<붙여넣기>` |
| 프로세스 실행 계정 | `ps -eo user:20,pid,comm \| grep sleep` | `<붙여넣기>` |
| sudo 프로세스 kill | `kill <root sleep PID>` | `<붙여넣기>` (Operation not permitted) |

## 1. 계정과 그룹 생성

```bash
sudo groupadd devteam
sudo useradd -m -s /bin/bash devuser
sudo useradd -m -s /bin/bash guestuser
sudo passwd devuser        # su 전환용
sudo passwd guestuser
sudo usermod -aG devteam devuser
```

```text
$ id devuser
<붙여넣기>
$ id guestuser
<붙여넣기>
$ su - devuser
$ whoami
devuser
```

## 2. 읽기 전용 파일 삭제 실험

| 시도 | 결과 |
|---|---|
| 실습 디렉토리에 444 파일을 만들고 삭제 | `<붙여넣기>` – 삭제됨, 파일 없음 |
| 같은 444 파일 재생성 후 `/srv/practice` 쓰기 권한 제거, 삭제 | `<붙여넣기>` – Permission denied, 파일 남음 |

```text
<lab-output.txt 의 "2. 읽기 전용 파일 삭제 실험" 구간 붙여넣기>
```

**결과가 달라진 이유 (직접 다시 써서 제출):**
파일 삭제는 파일 내용을 바꾸는 작업이 아니라, **디렉토리 안의 "이름 → inode" 항목을 지우는 작업**이다. 따라서 삭제 가능 여부는 파일 자체의 권한(444)이 아니라 **상위 디렉토리의 w(+x) 권한**이 결정한다. 1차 시도에서는 `/srv/practice` 에 쓰기 권한이 있어 444 파일도 지워졌고, 2차 시도에서는 디렉토리의 w를 뺐기 때문에 디렉토리 항목을 수정할 수 없어 `Permission denied` 가 났다. (root는 권한 검사를 우회하므로 반드시 일반 계정으로 실험했다.)

## 3. rwx 대응표

| 대상 | r로 할 수 있던 것 | w로 할 수 있던 것 | x로 할 수 있던 것 | 숫자 표기 |
|---|---|---|---|---|
| 파일 | 내용 읽기 (`cat`) | 내용 수정 (`echo >>`) – 삭제와는 무관 | 프로그램/스크립트 실행 (`./run.sh`) | 444 (r--r--r--) |
| 디렉토리 | 목록 보기 (`ls`) | 안에 파일 생성·삭제·이름 변경 (x 필요) | 진입(`cd`)·안의 파일 접근 | 555 (r-xr-xr-x) |

## 4. 공유 디렉토리 그룹 경계

```bash
mkdir /srv/practice/shared
sudo chgrp devteam /srv/practice/shared
chmod 2770 /srv/practice/shared   # 소유자 rwx, 그룹 rwx(+setgid), 기타 ---
```

```text
<"3. 공유 디렉토리" 구간 붙여넣기: devuser 성공 / guestuser Permission denied>
```

거부를 만드는 자리: guestuser는 소유자도 아니고 devteam 구성원도 아니므로 **기타(others) 자리 `---`** 가 적용되어 거부된다. 권한 검사는 소유자 → 그룹 → 기타 중 처음 맞는 하나만 본다.

## 5. 프로세스 실행 계정

```text
<"5. 프로세스 실행 계정" 구간 붙여넣기>
```

자기 계정으로 띄운 sleep은 USER가 내 계정, `sudo sleep` 은 root로 표시된다. 프로세스는 실행 계정의 권한으로 동작하므로, 일반 계정은 root 소유 프로세스를 `kill` 할 수 없다(`Operation not permitted`). sudo는 이렇게 다른 계정 소유 자원을 다뤄야 할 때(계정 생성, /srv 하위 생성, root 프로세스 종료)에만 사용한다.

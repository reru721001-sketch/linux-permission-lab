# 권한 관련 실패 3종 재현과 복구

모두 일반 계정 `student`로 `/srv/practice` 안에서 수행했다. 스크립트(`lab.sh`) 안에서 실행했기 때문에 셸 내장 명령의 오류 앞에 `bash:` 대신 `lab.sh: line 7:`이 붙어 있다.

## 1. 읽기 거부

```text
$ echo secret > /srv/practice/secret.txt
$ chmod 000 /srv/practice/secret.txt
$ cat /srv/practice/secret.txt
cat: /srv/practice/secret.txt: Permission denied
$ ls -l /srv/practice/secret.txt; stat -c '%A %U %G' /srv/practice/secret.txt
---------- 1 student student 7 Dec 17 17:16 /srv/practice/secret.txt
---------- student student
$ chmod 644 /srv/practice/secret.txt
$ cat /srv/practice/secret.txt
secret
```
- 원인: 소유자 자리에 r가 없음 (`----------`)
- 복구: `chmod 644 /srv/practice/secret.txt`

## 2. 실행 거부

```text
$ cat /srv/practice/run.sh
#!/bin/bash
whoami
$ chmod 755 /srv/practice/run.sh && /srv/practice/run.sh
student
$ chmod a-x /srv/practice/run.sh
$ /srv/practice/run.sh; echo "exit code: $?"
lab.sh: line 7: /srv/practice/run.sh: Permission denied
exit code: 126
$ ls -l /srv/practice/run.sh
-rw-r--r-- 1 student student 19 Dec 17 17:16 /srv/practice/run.sh
$ chmod u+x /srv/practice/run.sh
$ /srv/practice/run.sh; echo "exit code: $?"
student
exit code: 0
```
- 원인: 파일에 x가 없음 (`-rw-r--r--`). 종료 코드 126은 "파일은 찾았지만 실행할 수 없음"을 뜻함
- 복구: `chmod u+x /srv/practice/run.sh`

## 3. 디렉토리 진입 거부

```text
$ mkdir -p /srv/practice/locked && echo x > /srv/practice/locked/a.txt
$ chmod 600 /srv/practice/locked
$ cd /srv/practice/locked
lab.sh: line 7: cd: /srv/practice/locked: Permission denied
$ cat /srv/practice/locked/a.txt
cat: /srv/practice/locked/a.txt: Permission denied
$ ls -ld /srv/practice/locked; namei -l /srv/practice/locked/a.txt
drw------- 2 student student 4096 Dec 17 17:16 /srv/practice/locked
f: /srv/practice/locked/a.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drw------- student student locked
                           a.txt - Permission denied
$ chmod 700 /srv/practice/locked
$ cd /srv/practice/locked && pwd
/srv/practice/locked
```
- 원인: 디렉토리에 r은 있지만 x가 없음 (`drw-------`). 그래서 진입할 수 없고, 안에 있는 파일에도 접근할 수 없다
- 복구: `chmod 700 /srv/practice/locked`

## 같은 메시지 "Permission denied"의 원인 구분

`cat ... Permission denied`는 세 번 나왔다. 읽기 거부(secret.txt), 진입 거부(locked/a.txt), 그룹 밖 계정의 거부(guestuser → shared/memo.txt)다. 메시지가 같아서 메시지만으로는 원인을 알 수 없다.

```text
$ sudo -u guestuser cat /srv/practice/shared/memo.txt
cat: /srv/practice/shared/memo.txt: Permission denied
$ namei -l /srv/practice/shared/memo.txt
f: /srv/practice/shared/memo.txt
drwxr-xr-x root    root    /
drwxr-xr-x root    root    srv
drwxr-xr-x student student practice
drwxrws--- student devteam shared
-rw-rw-r-- devuser devteam memo.txt
$ id guestuser
uid=1002(guestuser) gid=1003(guestuser) groups=1003(guestuser)
```

점검 절차:
1. `whoami` / `id <계정>`: 누가 실행했는지, 어떤 그룹에 속하는지 확인한다.
2. `namei -l <경로>`: 경로상의 모든 디렉토리 권한을 한 번에 본다. 상위 디렉토리 중 하나라도 x가 없으면 진입 거부다.
3. `ls -l` / `stat -c '%A %U %G'`: 대상 파일 자체의 권한을 본다.
4. 소유자 → 그룹 → 기타 중 **처음 맞는 부류 하나**의 자리만 보고, 필요한 비트가 있는지 판정한다.

| 거부 | 적용 부류 | 빠진 비트 | 구분한 명령 |
|---|---|---|---|
| secret.txt 읽기 | 소유자 | 파일의 r | `ls -l` → `----------` |
| run.sh 실행 | 소유자 | 파일의 x | `ls -l` → `-rw-r--r--`, `echo $?` → 126 |
| locked/a.txt | 소유자 | 상위 디렉토리의 x | `namei -l` → `drw------- locked` |
| guestuser → shared/memo.txt | 기타 | 상위 디렉토리의 x (`---`) | `id guestuser`(devteam 없음) + `namei -l` → `drwxrws---` |

memo.txt 자체는 `-rw-rw-r--`라서 기타에게도 r이 있다. 그런데도 guestuser가 거부된 이유는 파일 권한 때문이 아니다. 상위 디렉토리 `shared`의 기타 자리 `---` 때문이다. 이 차이는 `namei -l`을 실행하고서야 확인할 수 있었다.

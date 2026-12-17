#!/usr/bin/env bash
# 리눅스 권한 실습 스크립트 (sudo 가능한 "일반 계정"으로 실행, root로 실행 금지)
# 사용법: bash scripts/lab.sh 2>&1 | tee lab-output.txt
# 출력된 lab-output.txt 의 내용을 docs/*.md 의 코드 블록에 붙여 넣는다.
set -u
ME=$(whoami)
run() { echo; echo "\$ $*"; eval "$@"; echo "[exit=$?]"; }

if [ "$ME" = "root" ]; then echo "root 말고 일반 계정으로 실행하세요"; exit 1; fi

echo "########## 0. 실습 디렉토리 ##########"
run "sudo mkdir -p /srv/practice"
run "sudo chown $ME:$ME /srv/practice"
run "ls -ld /srv/practice"

echo "########## 1. 계정과 그룹 ##########"
run "sudo groupadd -f devteam"
id devuser   >/dev/null 2>&1 || run "sudo useradd -m -s /bin/bash devuser"
id guestuser >/dev/null 2>&1 || run "sudo useradd -m -s /bin/bash guestuser"
run "sudo usermod -aG devteam devuser"
run "sudo usermod -aG devteam $ME"   # 자기 계정도 그룹에 넣어 공유 디렉토리 그룹 지정 가능하게
run "id devuser"
run "id guestuser"
run "getent group devteam"
run "whoami"
run "sudo -u devuser whoami"
run "sudo -u guestuser whoami"
run "sudo su - devuser -c whoami"
run "sudo su - guestuser -c whoami"

echo "########## 2. 읽기 전용 파일 삭제 실험 ##########"
cd /srv/practice
echo "# 시도 1"
run "echo hello > readonly.txt && chmod 444 readonly.txt"
run "ls -l readonly.txt"
run "rm -f readonly.txt"
run "ls -l readonly.txt"
echo "# 시도 2"
run "echo hello > readonly.txt && chmod 444 readonly.txt"
run "chmod u-w /srv/practice"
run "ls -ld /srv/practice; ls -l readonly.txt"
run "rm -f readonly.txt"
run "ls -l readonly.txt"
run "chmod u+w /srv/practice"
run "ls -ld /srv/practice"
run "rm -f readonly.txt"

echo "########## 3. 공유 디렉토리 ##########"
run "mkdir -p /srv/practice/shared"
run "sudo chgrp devteam /srv/practice/shared"
# 현재 셸에는 devteam 소속이 아직 반영되지 않아(재로그인 전) 일반 chmod로는 setgid가 지워지므로 sudo 사용
run "sudo chmod 2770 /srv/practice/shared"
run "chmod o+x /srv/practice"   # 다른 계정이 /srv/practice 를 통과할 수 있게
run "ls -ld /srv/practice /srv/practice/shared"
run "sudo -u devuser bash -c 'echo memo > /srv/practice/shared/memo.txt'"
run "sudo su - devuser -c 'whoami; ls -l /srv/practice/shared; cat /srv/practice/shared/memo.txt'"
run "sudo -u guestuser ls /srv/practice/shared"
run "sudo -u guestuser cat /srv/practice/shared/memo.txt"
run "sudo -u guestuser touch /srv/practice/shared/memo2.txt"
run "sudo -u devuser ls -l /srv/practice/shared"

echo "########## 4. 권한 거부 재현과 복구 (자기 계정) ##########"
echo "# 4-1 읽기 거부"
run "echo secret > /srv/practice/secret.txt"
run "chmod 000 /srv/practice/secret.txt"
run "cat /srv/practice/secret.txt"
run "ls -l /srv/practice/secret.txt; stat -c '%A %U %G' /srv/practice/secret.txt"
run "chmod 644 /srv/practice/secret.txt"
run "cat /srv/practice/secret.txt"
echo "# 4-2 실행 거부"
printf '#!/bin/bash\nwhoami\n' > /srv/practice/run.sh
run "cat /srv/practice/run.sh"
run "chmod 755 /srv/practice/run.sh && /srv/practice/run.sh"
run "chmod a-x /srv/practice/run.sh"
run "/srv/practice/run.sh; echo \"exit code: \$?\""
run "ls -l /srv/practice/run.sh"
run "chmod u+x /srv/practice/run.sh"
run "/srv/practice/run.sh; echo \"exit code: \$?\""
echo "# 4-3 디렉토리 진입 거부"
run "mkdir -p /srv/practice/locked && echo x > /srv/practice/locked/a.txt"
run "chmod 600 /srv/practice/locked"
run "cd /srv/practice/locked"
run "cat /srv/practice/locked/a.txt"
run "ls -ld /srv/practice/locked; namei -l /srv/practice/locked/a.txt"
run "chmod 700 /srv/practice/locked"
run "cd /srv/practice/locked && pwd"
echo "# 4-4 같은 메시지, 다른 원인: guestuser 의 shared 거부 (소유자 아님 -> 그룹 아님 -> 기타 --- )"
run "sudo -u guestuser cat /srv/practice/shared/memo.txt"
run "namei -l /srv/practice/shared/memo.txt"
run "id guestuser"
cd /srv/practice

echo "########## 5. 프로세스 실행 계정 ##########"
sleep 300 & MYPID=$!
sudo sleep 300 & sleep 1
run "ps -eo user:20,pid,ppid,comm | grep -E 'USER|sleep'"
ROOTPID=$(pgrep -u root -x sleep | head -n1)
run "kill $ROOTPID"
run "kill $MYPID"
run "sudo kill $ROOTPID"
run "ps -eo user:20,pid,comm | grep sleep"

echo "########## 6. 보너스: 계정별 접근 범위 ##########"
for U in "$ME" devuser guestuser; do
  for D in /srv/practice /srv/practice/shared; do
    echo "--- $U @ $D"
    run "sudo -u $U ls $D >/dev/null"
    run "sudo -u $U touch $D/test_$U"
    run "sudo -u $U bash -c 'cd $D && pwd'"
  done
done
run "sudo rm -f /srv/practice/test_* /srv/practice/shared/test_*"
echo "완료"

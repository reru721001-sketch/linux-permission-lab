# 보너스: 계정별 접근 범위

- `/srv/practice` = `drwxr-xr-x student student`
- `/srv/practice/shared` = `drwxrws--- student devteam`
- 자기 계정 `student`는 devteam 소속이다.

| 계정 | 디렉토리 | 목록 읽기 | 파일 만들기 | 진입 |
|---|---|---|---|---|
| 자기 계정 | /srv/practice | 됨 | 됨 | 됨 |
| 자기 계정 | /srv/practice/shared | 됨 | 됨 | 됨 |
| devuser | /srv/practice | 됨 | touch: cannot touch '/srv/practice/test_devuser': Permission denied | 됨 |
| devuser | /srv/practice/shared | 됨 | 됨 | 됨 |
| guestuser | /srv/practice | 됨 | touch: cannot touch '/srv/practice/test_guestuser': Permission denied | 됨 |
| guestuser | /srv/practice/shared | ls: cannot open directory '/srv/practice/shared': Permission denied | touch: cannot touch '/srv/practice/shared/test_guestuser': Permission denied | bash: line 1: cd: /srv/practice/shared: Permission denied |

`/srv/practice`에서 devuser와 guestuser는 둘 다 기타 자리 `r-x`에 해당한다. 그래서 목록 읽기와 진입은 되지만 파일은 만들 수 없다. `shared`에서는 devteam 구성원인 student와 devuser가 그룹 자리 `rws`로 모든 동작을 할 수 있다. guestuser는 기타 자리 `---`에 걸려 전부 거부된다.

실행 로그는 [`lab-output.txt`](../lab-output.txt)의 "6. 보너스" 구간에 있다.

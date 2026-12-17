# 보너스: 계정별 접근 범위

`/srv/practice` = 755(내 계정 소유), `/srv/practice/shared` = 2770(그룹 devteam). 내 계정도 devteam 에 추가했다.
칸은 lab-output.txt "6." 구간의 실제 결과로 확인 후 수정한다.

| 계정 | 디렉토리 | 목록 읽기 | 파일 만들기 | 진입 |
|---|---|---|---|---|
| 자기 계정 | /srv/practice | 됨 | 됨 | 됨 |
| 자기 계정 | /srv/practice/shared | 됨 | 됨 | 됨 |
| devuser | /srv/practice | 됨 | touch: cannot touch '/srv/practice/test_devuser': Permission denied | 됨 |
| devuser | /srv/practice/shared | 됨 | 됨 | 됨 |
| guestuser | /srv/practice | 됨 | touch: cannot touch '/srv/practice/test_guestuser': Permission denied | 됨 |
| guestuser | /srv/practice/shared | ls: cannot open directory '/srv/practice/shared': Permission denied | touch: cannot touch '/srv/practice/shared/test_guestuser': Permission denied | bash: line 1: cd: /srv/practice/shared: Permission denied |

```text
<lab-output.txt "6." 구간 붙여넣기>
```

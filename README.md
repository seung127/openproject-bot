# openproject-bot

OpenProject 작업 패키지(WP)에 step1 / step2 안내 댓글을 자동으로 다는 봇.

## 동작 흐름

- 5분마다 [cron-job.org](https://cron-job.org)가 GitHub Actions(`workflow_dispatch`)를 트리거
- GitHub Actions가 `bot.ps1` 실행
- `bot.ps1`이 OpenProject REST API로 WP를 조회하고, 마커가 없는 WP에 step1 / step2 댓글 등록

## 파일 구성

- `bot.ps1` — 봇 본체 (PowerShell)
- `step1.md` — 모든 WP에 처음 한 번 다는 안내 문구
- `step2.md` — 상태가 "진행 중"으로 바뀐 WP에 다는 안내 문구
- `.github/workflows/bot.yml` — GitHub Actions 워크플로우

## 셋업 가이드

상세 가이드는 노션 페이지 참고:
https://www.notion.so/35e960abf2a6814fab77d22f790da45b

---

## Keepalive

GitHub Actions의 `schedule:` cron은 repository에 60일 동안 활동이 없으면
자동으로 비활성화된다. 이를 방지하기 위해 아래 날짜를 한 달에 한 번 갱신한다.

마지막 keepalive: 2026-05-13

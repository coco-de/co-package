# coarc — self-hosted 러너 관리 TUI

co-arc 러너를 터미널에서 한눈에 보고 관리하는 Dart TUI입니다.
[`dart_tui`](https://pub.dev/packages/dart_tui) (Bubble Tea 스타일 Model–Update–View) 기반이며,
GitHub 조회는 `gh` CLI, 등록/정리는 이 패키지의 [`scripts/`](../scripts/)를 그대로 사용합니다.

```
 co-arc runners   org coco-de · 3대 (온라인 2) · 14:02:31 갱신

 ST    │ NAME                       │ JOB   │ OS     │ SCOPE / LABELS
 ──────┼────────────────────────────┼───────┼────────┼──────────────────────
›● on  │ cody-macbook-local         │ busy  │ macos  │ org coco-de · self-hosted,macos,flutter
 ● on  │ mini-runner-01             │ idle  │ macos  │ repo coco-de/app · self-hosted,macos,flutter
 ○ off │ old-laptop                 │ idle  │ macos  │ repo coco-de/web · self-hosted,macos

 로컬: cody-macbook-local · listener 실행 중 · launchd 등록됨 · _work 3.2G
 ────────────────────────────────────────────────────────────────────────
 (로그 없음)

 ↑↓ 이동 · g 조직선택 · a 등록 · A 이름지정등록 · l 라벨 · d 해제 · s 서비스 · c/C 정리 · r 갱신 · ? 도움말 · q 종료
```

`l`을 누르면 라벨 피커가 열립니다. 스코프의 러너들이 이미 쓰는 라벨이 모두 올라오므로,
CSV를 손으로 다시 타이핑하지 않고 체크만 하면 됩니다.

```
 라벨 편집 — cody-macbook-local
 read-only(편집 불가): self-hosted, macos, ARM64

›[x] flutter
 [x] ios
 [ ] serverpod
 [ ] web

 2/4 선택됨
 ────────────────────────────────────────────────────────────────────────
 ↑↓ 이동 · space 토글 · a 전체 토글 · n 새 라벨 · Enter 적용 · Esc 취소
```

## 설치

레포를 clone하지 않고 git 소스에서 바로 전역 설치하는 게 가장 빠릅니다:

```bash
dart pub global activate --source git https://github.com/coco-de/co-package.git --git-path packages/co_arc
coarc
```

`~/.pub-cache/bin`이 `PATH`에 있어야 `coarc` 명령이 바로 실행됩니다 (Dart SDK 설치 시 보통 자동으로 잡힙니다). 최신 버전으로 갱신하려면 같은 `activate` 명령을 다시 실행하세요 — git 소스는 자동 업데이트되지 않습니다.

이미 co-package를 clone해뒀다면 로컬 경로로 설치해도 됩니다:

```bash
cd packages/co_arc
dart pub global activate --source path .
coarc
```

## 실행

```bash
coarc                        # 마지막 스코프 기억 (기본: org coco-de)
coarc --org coco-de          # org 스코프
coarc --repo coco-de/<repo>  # repo 스코프
coarc --root <path>          # 러너 설치 루트 지정 (기본: ~/actions)
coarc --dir <path>           # 추적할 러너 디렉토리 지정 (기본: <root>)
coarc list                   # TUI 없이 목록만 출력
```

모노레포 안에서 설치 없이 바로 실행하려면(개발 중 등):

```bash
cd packages/co_arc
dart pub get
dart run co_arc:coarc
```

조직 화면과 `coarc list --org <조직>`은 조직 러너와 현재 계정이 접근 가능한 조직 저장소의 러너를 함께 표시합니다. `org`와 `repo`는 각 러너의 등록 위치입니다. 일부 조회가 거부되면 성공한 목록과 조회 범위를 표시합니다.

## 사전 준비

- **gh CLI** 로그인 필수. 조직 자체에 등록된 러너를 관리하려면 `admin:org`가 필요합니다:
  `gh auth refresh -h github.com -s admin:org`
- repo 스코프는 해당 레포 admin 권한(`repo` 스코프)이면 됩니다.

## 키

| 키 | 동작 |
|---|---|
| `↑`/`↓`, `j`/`k` | 러너 선택 |
| `r` | 즉시 새로고침 (자동 갱신은 저장소 15초, 조직 1분 이상이며 저장소 수에 따라 조정) |
| `a` | 등록할 조직을 선택하거나, 조직에 커서를 두고 `Tab`을 눌러 그 조직의 저장소를 엽니다. 저장소 하나는 `Enter`, 여러 곳은 `Space`로 체크한 뒤 `Enter`로 등록합니다. 저장소를 고르지 않고 검색칸이 빈 상태에서 `Enter`를 누르면 조직 전체에서 쓰는 러너로 등록합니다(`admin:org` 필요). 검색 중에도 체크를 유지합니다. 탭 전환·취소 시 체크가 초기화됩니다. 각 저장소에 별도 러너를 순서대로 설치하며, 실패하면 중단하고 남은 저장소를 표시합니다. 조직 러너 조회가 403이면 해당 조직의 저장소 탭에서 시작합니다. |
| `A` | 이름/라벨을 직접 입력해 등록 — `이름 라벨1,라벨2,...` 형식 (빈 입력은 현재 대상에 자동 이름으로 등록). 같은 스코프에 이름이 이미 있으면 `-2`, `-3` ...으로 자동 회피 |
| `l` | 선택 러너의 커스텀 라벨 편집 — **라벨 피커**를 연다. 스코프의 러너들이 이미 쓰는 라벨이 체크박스로 뜨고, 대상 러너의 라벨은 체크된 채로 시작한다. `↑↓`/`jk` 이동, `space`/`x` 토글, `a` 전체 토글, `n` 새 라벨 입력(CSV로 여러 개 한 번에), `Enter` 적용, `Esc` 취소. 체크한 집합이 그대로 커스텀 라벨이 된다. `self-hosted` 등 read-only 라벨은 편집 불가라 목록에 뜨지 않는다 |
| `d` | 선택 러너를 GitHub에서 해제 (오프라인만 가능, `y` 확인) |
| `s` | **선택 러너**의 서비스 시작/중지 (`svc.sh`) — 이 머신에 설치된 러너만. 실행 중이면(launchd·포그라운드 무관) `stop`, 안 떠 있고 서비스 미설치(재부팅 등으로 launchd 등록이 사라졌거나 애초에 등록한 적 없음)면 `install` 후 자동으로 `start`까지 이어서 실행, 이미 설치돼 있으면 `start`. **`start` 직전에 plist에 `KeepAlive`를 심어** 러너가 비정상 종료돼도 launchd가 되살리게 하고, `start` 후에는 재부팅 자동 복귀를 막는 머신 설정(자동 로그인·FileVault·절전)을 점검해 경고를 로그에 남긴다. 다른 머신의 러너를 선택했으면 아무 명령도 실행하지 않고 그 사실만 로그로 남김 |
| `c` / `C` | **선택 러너**의 `_work` 정리 — `c` dry-run, `C` 실제 삭제 (`scripts/cleanup-work.sh`, 이 머신에 설치된 러너만) |
| `g` | 조회할 조직을 선택합니다. 조직명을 직접 입력하거나 목록에서 `↑↓`와 `Enter`로 선택합니다. `Esc`로 취소합니다. |
| `?` | 도움말 |
| `q` | 종료 |

## 자동으로 하는 일

등록 토큰을 먼저 발급받으므로 권한이 거부되면 에이전트 다운로드나 폴더 생성 전에 종료합니다. 다운로드 중 실패하거나 취소하면 임시 파일을 지웁니다. Python 3를 사용할 수 있으면 이번에 만든 설치 폴더도 정리하며, 등록 정보·서비스·작업 공간이 생긴 경우에는 보존합니다.

TUI를 열면 설치 루트 바로 아래에서 이 호스트 이름으로 시작하는 미등록 러너 사본을 확인합니다. 폴더의 마지막 항목 변경으로부터 1시간 이상 지났고, 파일 구성과 내용이 등록된 로컬 러너의 배포 파일과 일치하며, 열린 파일이 없을 때 정리합니다. `_work`, 공유 캐시, 사용자 파일이 있는 폴더는 보존합니다. 이 검사는 Python 3와 `lsof`를 사용합니다.

TUI를 켤 때(그리고 등록/해제 스크립트가 끝날 때), 이 머신에 설치된 러너 전부의 launchd
plist를 훑어 **크래시 자동 복구(`KeepAlive: {SuccessfulExit: false}`)가 빠진 것에 자동으로
심습니다.** 이미 적용된 러너는 건드리지 않고, 바뀐 게 없으면 로그도 남기지 않습니다.

**지금 잡을 돌리고 있는 러너도 안전합니다** — 서비스를 껐다 켜지 않고 plist 파일만 고칩니다.
launchd는 plist를 로드 시점에 읽으므로 실행 중인 러너는 그대로 돌고, 심어둔 설정은 다음
로드(재부팅·로그인·`s` 재시작)부터 유효합니다.

하단 `로컬:` 줄에 노란 `KeepAlive 없음`이 보이면 자동 적용이 실패한 것입니다 (정상이라면
보일 일이 없습니다). 자세한 배경은
[self-hosted-runner.md](self-hosted-runner.md#재부팅-후에도-백그라운드로-유지하기).

## 설정

마지막 스코프·러너 설치 루트·추적 중인 러너 디렉토리는 `~/.config/co-arc/tui.json`에
저장됩니다. 설치 루트 기본값은 `~/actions`이며(`--root`로 변경), 새 러너는
`~/actions/{러너이름}`처럼 이름별 하위 디렉토리에 독립 설치됩니다.

로컬 패널과 로컬 전용 조작(`s`·`c`/`C`·`d`)의 대상은 **커서가 가리키는 러너**입니다.
설치 경로는 이름별 디렉토리(`~/actions/{러너이름}`)에서 찾고, 거기 없으면 설정에
저장된 추적 디렉토리(`--dir`로 지정했거나 이름별 설치 규칙 이전에 등록한 러너)도
확인합니다. 목록에는 다른 머신의 러너도 함께 뜨므로, 이 머신에 설치돼 있지 않은
러너를 선택하면 로컬 조작은 실행되지 않습니다.

## 개발

```bash
dart analyze
dart test
```

- `lib/src/app.dart` — TUI 모델 (Model–Update–View)
- `lib/src/gh.dart` — `gh api` 래퍼 (러너 목록/해제/라벨 변경)
- `lib/src/labels.dart` — 라벨 피커 후보 수집(스코프 전체 커스텀 라벨 합집합) + read-only 라벨 필터
- `lib/src/layout.dart` — 터미널 크기별 세로·가로 예산 + ANSI 인식 클리핑. 프레임이 화면을 넘지 않고(래핑·스크롤 금지), 창을 키웠을 때 내용이 줄지 않도록 보장한다
- `lib/src/local.dart` — 로컬 에이전트 상태 (`.runner`, listener 프로세스, launchd, `_work` 용량)
- `lib/src/register.dart` — 등록 입력 파싱 + `register-runner.sh` 인자 구성
- `lib/src/scope.dart` — org/repo 스코프 + 설정 저장

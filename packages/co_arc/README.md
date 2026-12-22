# co_arc

**Cocode Actions Runner Cluster** — coco-de 조직의 Flutter · Dart 풀스택 서비스(Flutter / Jaspr / Serverpod)를 배포·테스트하기 위한 self-hosted 러너 인프라 패키지입니다. ([co-package](../../README.md) 모노레포의 `packages/co_arc`)

서비스 코드는 각자의 레포에 두고, 이 패키지는 다음만 담당합니다.

| 영역 | 내용 | 위치 |
|---|---|---|
| 러너 등록 | 로컬 머신(macOS)을 self-hosted 러너로 등록/해제하는 스크립트 | [`scripts/`](scripts/) |
| 러너 TUI | 러너 상태 조회·등록·해제·서비스 제어를 한 화면에서 (Dart, `coarc`) | [`bin/`](bin/) · [`lib/`](lib/) · [doc/tui.md](doc/tui.md) |
| ARC | Kubernetes 기반 러너 오토스케일링 (Actions Runner Controller) | [`arc/`](arc/) |
| 재사용 워크플로우 | 서비스 레포들이 `workflow_call`로 가져다 쓰는 공용 CI | [`.github/workflows/`](../../.github/workflows/) (모노레포 루트) |
| 문서 | 러너 세팅 런북 | [`doc/`](doc/) |

## 빠른 시작

### 1. 내 Mac을 러너로 등록

`coarc`에서 `g`로 조회할 조직을 선택하면 조직 러너와 저장소 전용 러너가 함께 표시됩니다. 조직 러너 조회 권한이 없어도 접근 가능한 저장소의 러너를 볼 수 있습니다. `a`를 눌러 조직 단위 러너를 등록하거나, `Tab`으로 해당 조직의 저장소 목록을 여세요. 저장소 하나는 `↓`와 `Enter`로 등록합니다. 저장소를 고르지 않고 `Enter`를 누르면 조직 전체에서 쓰는 러너로 등록합니다. 여러 곳에 등록하려면 각 저장소에서 `Space`로 체크한 뒤 `Enter`를 누르세요. 저장소마다 별도 러너가 설치됩니다.

```bash
# repo 레벨 러너 (특정 레포 전용)
./scripts/register-runner.sh --repo coco-de/<repo>

# org 레벨 러너 (coco-de 전체 레포 공용, admin:org 스코프 필요)
./scripts/register-runner.sh --org coco-de

# 상시 백그라운드로 (launchd 서비스 + 크래시 자동 복구 + 재부팅 복귀 점검)
./scripts/register-runner.sh --org coco-de --service
```

사전 준비물과 상세 절차는 [doc/self-hosted-runner.md](doc/self-hosted-runner.md) 런북을 따르세요.

> `--service`는 launchd 등록에 더해 plist에 `KeepAlive`를 심어 **러너가 죽어도 되살아나게** 합니다.
> 다만 launchd의 LaunchAgent는 "부팅 시"가 아니라 **"로그인 시"** 로드되므로, 재부팅 후에는 로그인
> 세션이 생겨야 러너가 돌아옵니다. **FileVault는 켠 채로 유지**하고 계획된 재부팅은
> `sudo fdesetup authrestart`로 합니다 — 서비스를 켤 때 무엇이 빠졌는지 점검 결과가 출력됩니다.
> 자세한 내용은
> [재부팅 후에도 백그라운드로 유지하기](doc/self-hosted-runner.md#재부팅-후에도-백그라운드로-유지하기).

### 2. (선택) TUI로 관리하기

레포를 clone하지 않고 바로 전역 설치할 수 있습니다:

```bash
dart pub global activate co_arc
coarc --org YOUR_ORG
coarc list --repo OWNER/REPO
```

`~/.pub-cache/bin`을 `PATH`에 추가하면 `coarc`를 실행할 수 있습니다. 설치할 버전을 고정하려면 `dart pub global activate co_arc 0.1.0`처럼 버전을 지정합니다. 자세한 키와 옵션은 [TUI 사용법](doc/tui.md)을 참고하세요.

### 3. GitHub 표준 러너 환경 확인

co-package 레포의 **Actions → Runner Smoke Test → Run workflow**에서 `ubuntu-latest` 또는 `macos-latest`를 선택합니다. Ubuntu는 Dart 컨테이너를, macOS는 Flutter SDK와 iOS 툴체인을 확인합니다.

### 4. 서비스 레포에서 공용 CI 사용

서비스 레포의 `.github/workflows/ci.yml`:

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  ci:
    # `@main` 같은 이동 ref 대신 태그 또는 검토한 커밋 SHA 로 고정해 호출한다
    uses: coco-de/co-package/.github/workflows/melos-ci.yml@<커밋 SHA>
```

전체 예시는 [`templates/caller-example.yml`](templates/caller-example.yml) 참고.

> **호출은 태그 또는 커밋 SHA로 고정하세요.** `@main`처럼 움직이는 ref로 부르면 호출 대상이 바뀌는 시점을
> 호출하는 쪽이 정할 수 없습니다. 고정하면 올릴 때 변경을 직접 확인하고 올리게 됩니다. SHA는
> `gh api repos/coco-de/co-package/commits/main --jq .sha`로 구하되 검토한 커밋을 고르세요.
> 재사용 워크플로우의 `GITHUB_TOKEN`은 호출자가 준 권한을 올릴 수 없으므로(같거나 낮추기만 함) 호출 쪽에도
> `permissions: contents: read`를 둡니다.

> **참고** — co-package는 public 레포라 재사용 워크플로우를 별도 설정 없이 호출할 수 있습니다. (private 레포로 바꿀 경우
> `Settings → Actions → General → Access → "Accessible from repositories in the coco-de organization"` 허용이 필요합니다.)

## 재사용 워크플로우 목록

| 워크플로우 | 용도 | 기본 러너 | 주요 입력 |
|---|---|---|---|
| [`melos-ci.yml`](../../.github/workflows/melos-ci.yml) | melos 모노레포 공용 CI (bootstrap → analyze → test) | `ubuntu-latest` | `runs-on`, `analyze-script`, `test-script` |
| [`flutter-ci.yml`](../../.github/workflows/flutter-ci.yml) | 단일 Flutter 앱 CI + 선택적 빌드(apk/ios/web) | `macos-latest` | `runs-on`, `build-targets` |
| [`serverpod-ci.yml`](../../.github/workflows/serverpod-ci.yml) | Serverpod 서버 테스트 (Postgres·Redis 서비스 컨테이너) | `ubuntu-latest` | `runs-on`, `server-directory` |
| [`jaspr-ci.yml`](../../.github/workflows/jaspr-ci.yml) | Jaspr 웹 빌드/테스트 | `ubuntu-latest` | `runs-on`, `project-directory` |
| [`runner-smoke.yml`](../../.github/workflows/runner-smoke.yml) | 표준 러너 환경 확인 (수동 실행) | `ubuntu-latest` | `target` |

## 러너 전략

`runs-on` 입력을 생략하면 표의 기본 러너를 사용합니다. 단일 라벨은 `runs-on: '"ubuntu-latest"'`처럼 JSON 문자열로, 여러 라벨은 JSON 배열로 전달합니다. Flutter와 Melos CI는 GitHub-hosted 러너에서 Flutter stable SDK를 설치합니다.

비공개 레포에서 자체 러너가 필요하면 macOS 러너는 [`scripts/`](scripts/)로, Docker를 지원하는 Linux 러너는 [`arc/`](arc/)로 구성한 뒤 `runs-on`을 지정할 수 있습니다. Melos와 Flutter CI에 사용할 자체 러너에는 Flutter SDK를 미리 설치합니다.

## 보안 수칙

- self-hosted 러너는 **coco-de의 private 레포에만** 연결합니다. 퍼블릭 레포는 외부 PR이 러너에서 임의 코드를 실행할 수 있습니다.
- 등록 토큰은 1시간만 유효하며 스크립트가 매번 새로 발급합니다. 토큰을 파일/채팅에 남기지 마세요.
- `_work` 디렉토리는 주기적으로 정리하세요: `./scripts/cleanup-work.sh`
- 러너를 해제할 때는 `./scripts/remove-runner.sh --purge` 로 폴더까지 지우세요 — 해제만 하면 도구 캐시가 수십 GB 남습니다. 러너를 여러 개 돌리면 SDK 사본이 러너 수만큼 쌓이니 `register-runner.sh --seed-from <기존 러너 폴더>` 로 새 러너를 복제해서 시작하고, 사본은 [복제 중복 제거](docs/self-hosted-runner.md#러너-사본과-디스크-격리를-유지하면서-사본-줄이기)로 합치세요.

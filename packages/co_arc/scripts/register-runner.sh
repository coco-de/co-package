#!/usr/bin/env bash
#
# register-runner.sh — 이 머신을 GitHub Actions self-hosted 러너로 등록
#
# 사용법:
#   ./register-runner.sh --repo coco-de/<repo>   # repo 레벨 러너
#   ./register-runner.sh --org coco-de           # org 레벨 러너 (admin:org 필요)
#
# 옵션:
#   --labels <csv>        러너 라벨 (기본: self-hosted,macOS,flutter). macOS는
#                          GitHub가 실제 실행 바이너리 아키텍처를 보고 자동으로
#                          ARM64/X64 라벨도 붙여주지만, 터미널이 Rosetta로 떠
#                          있으면 arm64 맥인데도 x64로 등록될 수 있으니 실행 후
#                          반드시 아래 "아키텍처 확인" 출력을 확인하세요.
#   --name <name>          러너 이름 (기본: {컴퓨터이름}-{랜덤 공룡}, 예:
#                          cocode-m2-ultra-raptor). 같은 스코프에 동일 이름이
#                          이미 등록돼 있으면(config.sh --unattended는 이름 충돌
#                          시 프롬프트 없이 실패) -2, -3 ... 접미사를 자동으로
#                          붙여 고유한 이름으로 등록합니다.
#   --dir <path>           러너 설치 경로 (기본: ~/actions/{러너이름}). 러너마다
#                          이름별 하위 디렉토리에 독립 설치됩니다.
#   --runner-group <name>  러너 그룹 (기본: 조직 기본 그룹)
#   --tool-cache <path>    여러 인스턴스가 Flutter/JDK 등 tool-cache를 공유하도록
#                          .env에 RUNNER_TOOL_CACHE=<path>를 설정. 한 머신에
#                          여러 러너를 띄울 때 매 인스턴스가 SDK를 중복 캐싱하는
#                          걸 막아줍니다 (자세한 배경은 doc/self-hosted-runner.md
#                          "공유 tool-cache" 절 참고).
#   --seed-from <dir>      같은 맥의 기존 러너 폴더(예: ~/actions/<기존 러너>)에서 도구 캐시
#                          (_work/_tool 의 Flutter SDK·Dart·Node·JDK 등)를 APFS 복제로 가져와
#                          시작합니다. 새 러너가 SDK 를 처음부터 받지 않고(5~25분) 디스크도 한 벌
#                          크기 그대로입니다. 이미 _work/_tool 이 채워진 러너와 --tool-cache 를 쓰는
#                          러너에는 적용하지 않습니다 (자세한 내용: scripts/seed-runner-tools.sh ·
#                          docs/self-hosted-runner.md "러너 사본과 디스크" 절).
#   --service              구성 후 launchd 서비스로 바로 등록/시작
#
# 여러 인스턴스를 한 머신에 띄우려면 --dir/--name을 인스턴스별로 다르게 지정해
# 반복 실행하세요 (예: --dir ~/actions-runner-01 --name action-01).
#
# Idempotent: $RUNNER_DIR/.runner가 이미 있으면(=이미 등록됨) 재등록을 건너뛰고
# --service 지정 시 서비스 설치/시작만 수행합니다. 그 디렉토리에서 수동으로
# ./run.sh를 포그라운드 실행 중이던 러너도 이 방식으로 안전하게 launchd
# 서비스로 전환할 수 있습니다 (전환 전 기존 run.sh 프로세스를 종료합니다).
# 이미 launchd 서비스로 돌고 있던 러너에 --service를 다시 실행해도 안전합니다
# (설치를 건너뛰고 재적용 후 재시작).
#
# --service로 서비스를 켤 때 launchd plist에 KeepAlive를 자동으로 심고
# (=크래시 시 자동 복구), 재부팅 후 무인 복귀를 막는 머신 설정을 점검해
# 안내합니다. 자세한 배경은 doc/self-hosted-runner.md "재부팅 후에도
# 백그라운드로 유지하기" 참고.
#
# 러너 에이전트는 공식 릴리스가 게시한 SHA-256(릴리스 자산의 digest, 없으면 릴리스 노트의
# 값)과 일치할 때만 풀립니다. 값을 구하지 못하면 내려받지 않고, 다르면 폐기하고 중단합니다.
#
set -euo pipefail

SCOPE_TYPE="" SCOPE=""
LABELS="self-hosted,macOS,flutter"
# 이름/설치 경로는 미지정 시 아래에서 파생한다 (빈 문자열 = 미지정).
RUNNER_NAME=""
RUNNER_DIR=""
RUNNER_GROUP=""
TOOL_CACHE=""
SEED_FROM=""
AS_SERVICE=false

# 이름 미지정 등록 시 붙일 영어 공룡 이름 풀 (lib/src/naming.dart와 동일).
DINOS=(raptor trex stego triceratops brachio ankylo velociraptor diplodocus \
  allosaurus spinosaurus pterodactyl brontosaurus compsognathus gallimimus \
  iguanodon megalosaurus ornithomimus parasaurolophus protoceratops utahraptor \
  carnotaurus dilophosaurus giganotosaurus maiasaura pachycephalosaurus \
  plateosaurus therizinosaurus troodon archaeopteryx baryonyx coelophysis \
  deinonychus edmontosaurus kentrosaurus ceratosaurus oviraptor styracosaurus \
  apatosaurus nodosaurus gorgosaurus)

# 컴퓨터 이름을 러너/디렉토리 이름에 쓸 수 있게 정규화 (소문자·.local 제거·영숫자만).
host_slug() {
  hostname | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/\.local$//; s/[^a-z0-9]+/-/g; s/^-+//; s/-+$//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)          SCOPE_TYPE="repo"; SCOPE="$2"; shift 2 ;;
    --org)           SCOPE_TYPE="org";  SCOPE="$2"; shift 2 ;;
    --labels)        LABELS="$2"; shift 2 ;;
    --name)          RUNNER_NAME="$2"; shift 2 ;;
    --dir)           RUNNER_DIR="$2"; shift 2 ;;
    --runner-group)  RUNNER_GROUP="$2"; shift 2 ;;
    --tool-cache)    TOOL_CACHE="$2"; shift 2 ;;
    --seed-from)     SEED_FROM="$2"; shift 2 ;;
    --service)       AS_SERVICE=true; shift ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$SCOPE_TYPE" ]]; then
  echo "usage: $0 --repo coco-de/<repo> | --org coco-de [--labels ...] [--name ...] [--seed-from <기존 러너 폴더>] [--service]" >&2
  exit 1
fi

command -v gh >/dev/null || { echo "error: gh CLI가 필요합니다 (brew install gh && gh auth login)" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "error: gh auth login 먼저 실행하세요" >&2; exit 1; }

# 이름 미지정이면 {컴퓨터이름}-{랜덤 공룡}으로 만든다. 설치 경로 미지정이면
# 러너 이름별 하위 디렉토리(~/actions/{러너이름})에 설치한다 — 한 머신에 여러
# 러너를 겹치지 않게 두기 위함. (이름은 아래 등록 단계에서 GitHub 러너 목록과
# 충돌 시 -2, -3 접미사로 최종 유일화된다.)
if [[ -z "$RUNNER_NAME" ]]; then
  RUNNER_NAME="$(host_slug)-${DINOS[$((RANDOM % ${#DINOS[@]}))]}"
fi
if [[ -z "$RUNNER_DIR" ]]; then
  RUNNER_DIR="${HOME}/actions/${RUNNER_NAME}"
fi

# 파일의 SHA-256 — 소문자 hex 64자리 (macOS 는 shasum, 그 밖에는 sha256sum).
sha256_file() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    echo "error: shasum 또는 sha256sum 이 필요합니다 (러너 에이전트 체크섬 검증용)" >&2
    return 1
  fi
}

# 공식 릴리스가 게시한 러너 패키지의 SHA-256 을 가져온다.
#   1순위: 릴리스 자산의 digest ("sha256:<64자리>")
#   2순위: 릴리스 노트 "SHA-256 Checksums" 절의
#          `<!-- BEGIN SHA osx-arm64 -->…<!-- END SHA osx-arm64 -->` 표식 (digest 가 없는 릴리스 대비)
# 64자리 소문자 hex 로 확인된 값만 출력한다. 못 구하면 빈 문자열을 돌려주고, 호출하는 쪽이
# 검증 없이 설치하지 않고 멈춘다.
# 사용법: runner_package_sha256 <버전> <패키지 파일명> <os-arch>   (os-arch 예: osx-arm64)
runner_package_sha256() {
  local ver="$1" pkg="$2" os_arch="$3" release sha
  release="repos/actions/runner/releases/tags/v${ver}"

  sha="$(gh api "$release" --jq ".assets[] | select(.name == \"${pkg}\") | .digest" 2>/dev/null \
    | sed 's/^sha256://' | head -n 1 || true)"
  if [[ "$sha" =~ ^[0-9a-f]{64}$ ]]; then
    printf '%s' "$sha"
    return 0
  fi

  sha="$(gh api "$release" --jq '.body' 2>/dev/null \
    | tr -d '\r' \
    | sed -n "s/.*<!-- BEGIN SHA ${os_arch} -->\([0-9a-f]\{64\}\)<!-- END SHA ${os_arch} -->.*/\1/p" \
    | head -n 1 || true)"
  if [[ "$sha" =~ ^[0-9a-f]{64}$ ]]; then
    printf '%s' "$sha"
  fi
  return 0
}

# 등록 권한이 없으면 설치 디렉토리나 다운로드를 만들기 전에 중단한다.
URL="https://github.com/${SCOPE}"
if [[ "$SCOPE_TYPE" == "repo" ]]; then
  LIST_API="repos/${SCOPE}/actions/runners"
else
  LIST_API="orgs/${SCOPE}/actions/runners"
fi
if [[ ! -f "$RUNNER_DIR/.runner" ]]; then
  echo "==> 등록 토큰 발급 (${SCOPE_TYPE}: ${SCOPE})"
  TOKEN="$(gh api -X POST "$LIST_API/registration-token" --jq .token)"
  [[ -n "$TOKEN" && "$TOKEN" != null ]] || { echo "error: 등록 토큰이 비어 있습니다" >&2; exit 1; }
fi

mkdir -p "$(dirname "$RUNNER_DIR")"
created=false
if mkdir "$RUNNER_DIR" 2>/dev/null; then created=true; fi
cd "$RUNNER_DIR"
RUNNER_DIR="$(pwd -P)"

# 같은 디렉토리에 등록/정리가 겹치지 않도록 열린 디렉토리 자체를 잠근다.
# 자식 프로세스가 끝나도 셸의 fd 9가 같은 open file description을 유지한다.
exec 9< .
locked=false
if command -v python3 >/dev/null; then
  python3 -c 'import fcntl; fcntl.flock(9, fcntl.LOCK_EX | fcntl.LOCK_NB)' || {
    echo "error: 다른 작업이 러너 경로를 사용 중입니다: $RUNNER_DIR" >&2
    exit 1
  }
  [[ . -ef "$RUNNER_DIR" ]] || { echo "error: 설치 경로가 변경되었습니다" >&2; exit 1; }
  locked=true
fi
download_dir=""
cleanup_install() {
  local status=$? entry
  if [[ -n "$download_dir" ]]; then rm -rf -- "$download_dir"; fi
  # 이 호출이 새로 만든 경로에 한해서만 되돌린다. config.sh가 이미
  # 등록/인증 정보나 작업 공간을 만들었으면 복구할 수 있게 보존한다.
  if [[ $status != 0 ]] && $created && $locked &&
      [[ . -ef "$RUNNER_DIR" && ! -e .runner && ! -e .credentials &&
         ! -e .credentials_rsaparams && ! -e .service && ! -e _work ]]; then
    shopt -s nullglob dotglob
    for entry in *; do
      case "$entry" in
        bin|externals|config.sh|env.sh|run.sh|safe_sleep.sh|run-helper.*.template|_diag|.env|.path) ;;
        *) return "$status" ;;
      esac
    done
    cd / && rm -rf -- "$RUNNER_DIR"
  fi
  return "$status"
}
trap cleanup_install EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

OS="osx"; [[ "$(uname -s)" == "Linux" ]] && OS="linux"
ARCH="x64"; [[ "$(uname -m)" == "arm64" || "$(uname -m)" == "aarch64" ]] && ARCH="arm64"

if [[ ! -x ./config.sh ]]; then
  VER="$(gh api repos/actions/runner/releases/latest --jq '.tag_name' | sed 's/^v//')"
  PKG="actions-runner-${OS}-${ARCH}-${VER}.tar.gz"
  # 공식 릴리스가 게시한 SHA-256 으로 검증한 뒤에만 푼다. 값을 못 구하면 내려받지도 않는다.
  EXPECTED_SHA256="$(runner_package_sha256 "$VER" "$PKG" "${OS}-${ARCH}")"
  if [[ -z "$EXPECTED_SHA256" ]]; then
    echo "error: 릴리스 v${VER} 에서 ${PKG} 의 공식 SHA-256 을 찾지 못했습니다 — 검증 없이 설치하지 않습니다" >&2
    exit 1
  fi

  echo "==> 러너 에이전트 v${VER} 다운로드 (${OS}-${ARCH})"
  download_dir="$(mktemp -d "${TMPDIR:-/tmp}/coarc-download.XXXXXXXX")"
  archive="$download_dir/runner.tar.gz"
  curl -fSL -o "$archive" \
    "https://github.com/actions/runner/releases/download/v${VER}/${PKG}"

  ACTUAL_SHA256="$(sha256_file "$archive")"
  if [[ "$ACTUAL_SHA256" != "$EXPECTED_SHA256" ]]; then
    echo "error: ${PKG} 의 SHA-256 이 공식 릴리스 값과 다릅니다 — 다운로드를 폐기하고 중단합니다" >&2
    echo "       공식 릴리스 : ${EXPECTED_SHA256}" >&2
    echo "       받은 파일   : ${ACTUAL_SHA256}" >&2
    exit 1
  fi
  echo "==> SHA-256 일치 (공식 릴리스 값)"

  tar xzf "$archive"
  rm -rf -- "$download_dir"
  download_dir=""
else
  echo "==> 기존 러너 에이전트 사용 ($RUNNER_DIR)"
fi

# 아키텍처 확인 — uname -m은 Rosetta로 뜬 터미널에서 x86_64를 반환할 수 있어
# 실제 다운로드된 바이너리를 직접 확인한다 (arm64 맥인데 x64 러너가 등록되는
# 사고를 예방).
if command -v lipo >/dev/null; then
  ACTUAL_ARCH="$(lipo -archs ./bin/Runner.Listener 2>/dev/null || echo unknown)"
  echo "==> 다운로드된 바이너리 아키텍처: ${ACTUAL_ARCH} (요청: ${ARCH})"
fi

# ---- 2~3. 등록 토큰 발급 및 러너 구성 (이미 등록된 러너면 건너뜀) -----------
if [[ -f "${RUNNER_DIR}/.runner" ]]; then
  echo "==> 이미 등록된 러너입니다 (${RUNNER_DIR}/.runner 존재) — 재등록 없이 다음 단계로 진행"
else
  # 이름 충돌 자동 회피: 같은 스코프에 동일 이름의 러너가 이미 있으면
  # config.sh --unattended가 프롬프트 없이 그냥 실패한다. 기존 이름 목록을
  # 조회해 충돌하면 -2, -3 ... 접미사를 붙여 고유한 이름을 찾는다.
  EXISTING_NAMES="$(gh api "${LIST_API}?per_page=100" --jq '.runners[].name' 2>/dev/null || true)"
  if [[ -n "$EXISTING_NAMES" ]] && grep -qxF "$RUNNER_NAME" <<<"$EXISTING_NAMES"; then
    BASE_NAME="$RUNNER_NAME"
    n=2
    while grep -qxF "${BASE_NAME}-${n}" <<<"$EXISTING_NAMES"; do
      n=$((n + 1))
    done
    RUNNER_NAME="${BASE_NAME}-${n}"
    echo "==> 이름 충돌 감지 (${SCOPE_TYPE} ${SCOPE}에 '${BASE_NAME}' 이미 존재) → '${RUNNER_NAME}'로 자동 지정"
  fi

  echo "==> 러너 구성: name=${RUNNER_NAME} labels=${LABELS}${RUNNER_GROUP:+ group=$RUNNER_GROUP}"
  CONFIG_ARGS=(--url "$URL" --token "$TOKEN" --name "$RUNNER_NAME" --labels "$LABELS" --unattended)
  [[ -n "$RUNNER_GROUP" ]] && CONFIG_ARGS+=(--runnergroup "$RUNNER_GROUP")
  ./config.sh "${CONFIG_ARGS[@]}"
fi

created=false
exec 9<&-
# 공유 tool-cache 설정 (.env에 RUNNER_TOOL_CACHE 기록)
if [[ -n "$TOOL_CACHE" ]]; then
  mkdir -p "$TOOL_CACHE"
  if grep -q "^RUNNER_TOOL_CACHE=" .env 2>/dev/null; then
    echo "==> .env에 RUNNER_TOOL_CACHE 이미 설정됨, 건너뜀"
  else
    echo "RUNNER_TOOL_CACHE=${TOOL_CACHE}" >> .env
    echo "==> .env에 RUNNER_TOOL_CACHE=${TOOL_CACHE} 추가"
  fi
fi

# 도구 캐시 시드 (--seed-from) — 새 러너가 같은 맥의 기존 러너 도구 폴더를 복제해 시작한다.
# 이미 _work/_tool 이 채워진 러너(재실행 · 서비스 전환)와 공유 tool-cache 를 쓰는 러너에는 손대지 않는다.
# 실패해도 러너는 빈 캐시로 정상 시작하므로 등록은 계속 진행한다.
if [[ -n "$SEED_FROM" ]]; then
  if [[ -n "$TOOL_CACHE" ]]; then
    echo "==> 공유 tool-cache(${TOOL_CACHE})를 쓰므로 도구 캐시 시드를 건너뜁니다"
  elif [[ -n "$(ls -A "${RUNNER_DIR}/_work/_tool" 2>/dev/null)" ]]; then
    echo "==> ${RUNNER_DIR}/_work/_tool 이 이미 있어 도구 캐시 시드를 건너뜁니다"
  else
    echo "==> 도구 캐시 시드: ${SEED_FROM} → ${RUNNER_DIR}"
    "$(cd "$(dirname "$0")" && pwd)/seed-runner-tools.sh" --from "$SEED_FROM" --to "$RUNNER_DIR" \
      || echo "warn: 도구 캐시 시드에 실패했습니다 — 러너는 빈 캐시로 시작합니다" >&2
  fi
fi

# ---- 4. 실행 -----------------------------------------------------------------

# 이 러너의 launchd plist 경로. svc.sh install이 설치 시점의 정확한 경로를
# `<러너디렉토리>/.service`에 남기므로 그 기록을 그대로 쓴다 (플래그가 아니라
# 파일에서 읽어야 이름/스코프 조합을 다시 조립하지 않는다). 미설치면 빈 문자열.
runner_plist_path() {
  local dir="$1" path
  [[ -f "${dir}/.service" ]] || return 0
  path="$(cat "${dir}/.service")"
  [[ -n "$path" && -f "$path" ]] || return 0
  printf '%s' "$path"
}

# launchd plist에 KeepAlive를 심는다 (멱등 — 이미 적용돼 있으면 건드리지 않음).
#
# 평범한 `KeepAlive: true`가 아니라 `{SuccessfulExit: false}`인 이유: 러너의
# bin/RunnerService.js는 listener 종료코드를 직접 해석해서 2(retryable)·3·4
# (자체 업데이트)는 스스로 5초 뒤 재기동하고, 0(정상)·1(terminated)·5(세션
# 충돌)는 `stopping = true`로 서비스를 내리며 exit 0으로 끝낸다. `true`로 걸면
# 러너가 "멈춰야 한다"고 판단한 상황 — 특히 같은 등록을 두 프로세스가 잡은
# 세션 충돌 — 에서 launchd가 무한 재기동시켜 정면 충돌한다.
# `SuccessfulExit: false`는 비정상 종료(크래시·OOM·강제 kill)만 되살린다.
#
# 반드시 svc.sh start(=launchctl load) '전에' 실행해야 한다. launchd는 로드
# 시점에 plist를 읽으므로, 이미 로드된 뒤에 파일만 고치면 다음 로드까지
# 적용되지 않는다.
harden_service_plist() {
  local plist="$1"
  local pb=/usr/libexec/PlistBuddy

  [[ -n "$plist" ]] || { echo "warn: launchd plist를 찾지 못해 KeepAlive 설정을 건너뜁니다" >&2; return 0; }
  [[ -x "$pb" ]] || { echo "warn: PlistBuddy가 없어 KeepAlive 설정을 건너뜁니다" >&2; return 0; }

  if [[ "$("$pb" -c 'Print :KeepAlive:SuccessfulExit' "$plist" 2>/dev/null)" == "false" ]]; then
    echo "==> KeepAlive 이미 적용됨 — 그대로 둡니다"
    return 0
  fi

  # Add는 키가 이미 있으면 실패하므로 Delete를 먼저 낸다 (키가 없을 때의
  # Delete 실패는 정상 경로라 무시).
  "$pb" -c 'Delete :KeepAlive' "$plist" >/dev/null 2>&1 || true
  if "$pb" -c 'Add :KeepAlive dict' \
           -c 'Add :KeepAlive:SuccessfulExit bool false' "$plist"; then
    echo "==> KeepAlive(SuccessfulExit=false) 적용 — 비정상 종료 시 launchd가 러너를 되살립니다"
  else
    echo "warn: KeepAlive 설정 실패 (${plist}) — 크래시 자동 복구 없이 진행합니다" >&2
  fi
}

# `pmset -g custom` 출력에서 AC 전원 구간의 설정값을 읽는다. 배터리 구간에도
# 같은 키가 있어서 구간을 구분해야 한다 — 러너는 전원이 연결된 상태를
# 전제하므로 AC 값만 본다. 기종이 지원하지 않는 키는 빈 문자열.
#
# 설정 줄은 `키 값` 두 토큰이다(NF == 2). `Sleep On Power Button 1`처럼 이름에
# 공백이 들어간 줄을 값으로 잘못 읽지 않도록 토큰 수까지 본다.
# (같은 판정을 lib/src/local.dart의 `pmsetAcValue`가 TUI 경로에서 수행한다.)
pmset_ac_value() {
  awk -v key="$1" '
    /^[^ ]/ { in_ac = ($0 ~ /^AC Power/); next }
    in_ac && NF == 2 && $1 == key { print $2; exit }
  ' <<<"$2"
}

# 서비스는 켰지만 "재부팅하면 알아서 돌아온다"를 막는 머신 레벨 조건을 점검한다.
#
# 여기서 자동으로 고치지 않는 이유: 전부 sudo가 필요하고, FileVault 해제는
# 디스크 전체 복호화라는 비가역 작업이다. 러너 하나 서비스로 켜는 부수효과로
# 머신 정책을 바꿀 일이 아니라서, 무엇이 막고 있는지와 명령만 알려준다.
boot_readiness_report() {
  local warned=false auto_login filevault pmset_out value

  auto_login="$(defaults read /Library/Preferences/com.apple.loginwindow autoLoginUser 2>/dev/null || true)"
  filevault="$(fdesetup status 2>/dev/null || true)"
  pmset_out="$(pmset -g custom 2>/dev/null || true)"

  echo
  echo "==> 재부팅 자동 복귀 점검"

  # LaunchAgent는 '부팅 시'가 아니라 'GUI 로그인 시' 로드된다 — 로그인 세션이
  # 자동으로 생기지 않으면 재부팅 후 러너는 계속 오프라인이다.
  if [[ -z "$auto_login" ]]; then
    warned=true
    if [[ "$filevault" == *"FileVault is On"* ]]; then
      echo "  ⚠️  자동 로그인 꺼짐 + FileVault On — 재부팅 후 디스크 잠금해제(=로그인) 전까지 러너가 뜨지 않습니다"
      echo "      · 계획된 재부팅 : sudo fdesetup authrestart   (FileVault 사용자 암호를 입력하면 이번 부팅 1회만 잠금해제를 건너뜀)"
      echo "      · 정전 등 예기치 않은 재부팅은 사람이 잠금해제해야 합니다 — FileVault는 끄지 말고 유지하세요"
    else
      echo "  ⚠️  자동 로그인 꺼짐 — 재부팅 후 로그인해야 러너가 뜹니다 (LaunchAgent는 GUI 로그인 시 로드)"
      echo "      · 시스템 설정 > 사용자 및 그룹 > 자동 로그인에서 이 계정을 지정하세요"
      echo "      · FileVault(디스크 암호화)가 꺼져 있다면 먼저 켜세요 — 켜면 자동 로그인은 쓸 수 없으니 계획된 재부팅은 sudo fdesetup authrestart 로 합니다"
    fi
  fi

  value="$(pmset_ac_value sleep "$pmset_out")"
  if [[ -n "$value" && "$value" != "0" ]]; then
    warned=true
    echo "  ⚠️  전원 연결 상태에서 ${value}분 뒤 잠듭니다 — 잠들면 잡이 배정되지 않고 대기합니다"
    echo "      · sudo pmset -c sleep 0 disksleep 0"
  fi

  # autorestart를 지원하지 않는 기종에서는 키 자체가 없다 — 없으면 경고하지 않는다.
  value="$(pmset_ac_value autorestart "$pmset_out")"
  if [[ -n "$value" && "$value" != "1" ]]; then
    warned=true
    echo "  ⚠️  정전 후 자동 부팅 꺼짐 — sudo pmset -c autorestart 1"
  fi

  $warned || echo "  ✅ 로그인 세션·전원 설정 모두 자동 복귀에 문제 없습니다"
}

if $AS_SERVICE; then
  PLIST="$(runner_plist_path "$RUNNER_DIR")"

  if [[ -n "$PLIST" ]]; then
    # 이미 서비스로 등록된 러너. svc.sh install은 plist가 있으면 그대로
    # 실패하므로(`error: exists`) 건너뛴다. 새 설정을 반영하려면 언로드가
    # 필요해서 먼저 내린다 — 이미 멈춰 있으면 unload가 실패하지만 정상 경로다.
    echo "==> 기존 launchd 서비스 감지 — 중지 후 재적용 (${PLIST})"
    ./svc.sh stop || true
  fi

  # 같은 디렉토리에서 ./run.sh로 수동(포그라운드) 실행 중이면 서비스와 충돌하므로
  # 정리한다 (수동 러너 → launchd 서비스 전환 경로). 위 stop 다음에 두는 이유:
  # 서비스로 떠 있던 listener는 unload가 이미 정리했으므로 여기 남아 있는 건
  # launchd가 모르는 포그라운드 프로세스뿐이다.
  # macOS 기본 bash는 3.2라 mapfile(bash 4+)을 쓸 수 없다 — 명령 치환의 단어
  # 분리로 배열을 만든다 (pid는 공백을 포함하지 않아 안전).
  # shellcheck disable=SC2207
  RUNNING_PIDS=($(pgrep -f "${RUNNER_DIR}/bin/Runner.Listener" || true))
  if [[ ${#RUNNING_PIDS[@]} -gt 0 ]]; then
    echo "==> 남아 있는 Runner.Listener 종료: pid=${RUNNING_PIDS[*]}"
    kill "${RUNNING_PIDS[@]}"
    sleep 2
  fi

  if [[ -z "$PLIST" ]]; then
    echo "==> launchd 서비스 등록"
    ./svc.sh install
    PLIST="$(runner_plist_path "$RUNNER_DIR")"
  fi

  harden_service_plist "$PLIST"

  echo "==> launchd 서비스 시작"
  ./svc.sh start
  ./svc.sh status
  boot_readiness_report
else
  cat <<EOF

등록 완료. 실행 방법:

  포그라운드 테스트 :  cd ${RUNNER_DIR} && ./run.sh
  상시 서비스       :  $0 ${SCOPE_TYPE:+--$SCOPE_TYPE $SCOPE} --dir ${RUNNER_DIR} --service

상시 서비스는 svc.sh를 직접 부르지 말고 위 명령(--service)을 쓰세요. svc.sh만
실행하면 크래시 자동 복구(KeepAlive)가 빠지고, 재부팅 자동 복귀 점검도 건너뜁니다.

EOF
fi

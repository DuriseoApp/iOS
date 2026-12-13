#!/usr/bin/env bash
# 앱을 빌드 3종(Debug, NoAdsDebug, Release)으로 시뮬레이터용으로 빌드해요. 서명하지 않아요.
# 맥과 CI가 같이 써요. 사용법: bash scripts/build.sh [구성...]   (예: bash scripts/build.sh Debug)
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d Duriseo.xcodeproj ] || [ project.yml -nt Duriseo.xcodeproj ]; then
  command -v xcodegen >/dev/null || { echo "xcodegen이 없어요: brew install xcodegen"; exit 1; }
  xcodegen generate --quiet
fi

configs=("$@")
[ ${#configs[@]} -eq 0 ] && configs=(Debug NoAdsDebug Release)

mkdir -p build
for config in "${configs[@]}"; do
  echo "::group::빌드 $config"
  log="build/xcodebuild-build-$config.log"
  set +e
  xcodebuild build \
    -project Duriseo.xcodeproj \
    -scheme Duriseo \
    -configuration "$config" \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath build/DerivedData \
    CODE_SIGNING_ALLOWED=NO > "$log" 2>&1
  status=$?
  set -e
  grep -E "error:|warning: |\*\* BUILD" "$log" | sort -u | tail -60 || true
  echo "::endgroup::"
  if [ "$status" -ne 0 ]; then
    # 링크 실패는 위 요약에 원인이 안 보여서 주변 줄을 같이 보여 줘요
    grep -E -A8 "Undefined symbols|duplicate symbol|ld: error|ld: symbol" "$log" | head -80 || true
    echo "::error title=빌드 실패::$config 빌드가 실패했어요 ($log)"
    exit "$status"
  fi
done
echo "빌드 통과: ${configs[*]}"

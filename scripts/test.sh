#!/usr/bin/env bash
# SPM 패키지 4개(Domain, Core, Data, Feature)의 단위 테스트를 iOS 시뮬레이터에서 돌려요.
# 맥과 CI가 같이 써요. 사용법: bash scripts/test.sh [패키지...]   (예: bash scripts/test.sh Domain)
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build

# 설치된 가장 새 iOS 런타임의 iPhone 시뮬레이터를 고른다
SIM_ID="$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
best = None
for runtime, items in devices.items():
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not m:
        continue
    version = (int(m.group(1)), int(m.group(2)))
    for d in items:
        if d.get("isAvailable") and d["name"].startswith("iPhone"):
            if best is None or version > best[0]:
                best = (version, d["udid"], d["name"])
print(best[1] if best else "")
')"
if [ -z "$SIM_ID" ]; then
  echo "::error title=시뮬레이터 없음::쓸 수 있는 iPhone 시뮬레이터가 없어요 (xcrun simctl list devices)"
  exit 1
fi
echo "시뮬레이터: $SIM_ID"

packages=("$@")
[ ${#packages[@]} -eq 0 ] && packages=(Domain Core Data Feature)

failed=()
for pkg in "${packages[@]}"; do
  echo "::group::테스트 $pkg"
  dir="Packages/$pkg"
  # 제품이 여러 개인 패키지는 "<이름>-Package", 하나인 패키지는 "<이름>" 스킴이 생긴다
  scheme="$(cd "$dir" && xcodebuild -list -json 2>/dev/null | python3 -c '
import json, sys
name = sys.argv[1]
schemes = json.load(sys.stdin).get("workspace", {}).get("schemes", [])
print(next((s for s in schemes if s == name + "-Package"), name if name in schemes else (schemes[0] if schemes else "")))
' "$pkg")"
  echo "스킴: $scheme"
  set +e
  (cd "$dir" && xcodebuild test \
    -scheme "$scheme" \
    -destination "id=$SIM_ID" \
    -derivedDataPath "../../build/DerivedData-$pkg" \
    -resultBundlePath "../../build/test-$pkg.xcresult" \
    CODE_SIGNING_ALLOWED=NO) > "build/xcodebuild-test-$pkg.log" 2>&1
  status=$?
  set -e
  grep -E "error:|✘|Test run with|Executed|TEST (SUCCEEDED|FAILED)|\*\* " "build/xcodebuild-test-$pkg.log" | tail -40 || true
  echo "::endgroup::"
  if [ "$status" -ne 0 ]; then
    echo "::error title=테스트 실패::$pkg 테스트가 실패했어요 (build/xcodebuild-test-$pkg.log)"
    failed+=("$pkg")
  fi
done

if [ ${#failed[@]} -ne 0 ]; then
  echo "실패한 패키지: ${failed[*]}"
  exit 1
fi
echo "테스트 통과: ${packages[*]}"

#!/bin/bash
# 시뮬레이터에서 가져오기, 키보드 켜기, 글자 입력, 복사, iMessage 삽입까지 해 본다. 화면은 shots/ui 에 남는다.
# 주의: 시뮬레이터 하나의 말을 한국어로 바꾸고 사진에 시험용 움짤을 넣는다.
cd "$(dirname "$0")/.."
mkdir -p build shots/ui
[ -d Jjal.xcodeproj ] || ./setup.sh --no-open || exit 1
UDID=$(xcrun simctl list devices available -j | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
print([x["udid"] for k,v in sorted(d.items()) if "iOS" in k for x in v if x["name"].startswith("iPhone")][-1])')
# 맥 자판이 연결된 것으로 잡히면 화면 자판이 안 뜬다. GitHub 맥에서만 바꾼다.
[ -n "$CI" ] && defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool NO
(
  xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b
  xcrun simctl spawn "$UDID" defaults write .GlobalPreferences AppleLanguages -array ko-KR
  xcrun simctl spawn "$UDID" defaults write .GlobalPreferences AppleLocale ko_KR
  xcrun simctl shutdown "$UDID"; xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b
  xcrun simctl addmedia "$UDID" UITests/sample.gif
) > build/uitest-sim.log 2>&1 &
xcodebuild -project Jjal.xcodeproj -scheme Jjal -configuration Debug -destination "id=$UDID" -derivedDataPath build/ui \
  CODE_SIGN_IDENTITY=- build-for-testing > build/uitest-build.log 2>&1 || { grep -E "error:" build/uitest-build.log | sort -u | head -40; exit 1; }
wait
rm -rf build/ui.xcresult
status=0
xcodebuild -project Jjal.xcodeproj -scheme Jjal -destination "id=$UDID" -derivedDataPath build/ui -resultBundlePath build/ui.xcresult \
  -parallel-testing-enabled NO test-without-building > build/uitest.log 2>&1 || status=$?
xcrun xcresulttool export attachments --path build/ui.xcresult --output-path shots/ui > /dev/null 2>&1
# 파일 이름을 붙인 이름으로 바꾼다.
python3 - <<'PY'
import json, os
d = "shots/ui"
m = os.path.join(d, "manifest.json")
if os.path.exists(m):
    for t in json.load(open(m)):
        for a in t.get("attachments", []):
            src, name = os.path.join(d, a["exportedFileName"]), a.get("suggestedHumanReadableName", "")
            if os.path.exists(src) and name.endswith(".png"):
                os.rename(src, os.path.join(d, name.split("_0_")[0] + ".png"))
PY
grep -E "Test Case.*(passed|failed)" build/uitest.log
grep -E "error:" build/uitest.log | cut -c1-300 | sort -u | head -20
exit $status

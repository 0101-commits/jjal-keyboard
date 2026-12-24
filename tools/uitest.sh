#!/bin/bash
# 시뮬레이터에 진짜 키보드를 더해 글자 입력을 확인한다. 화면은 shots/ui 에 남는다.
set -e
cd "$(dirname "$0")/.."
mkdir -p build shots/ui
[ -d Jjal.xcodeproj ] || ./setup.sh --no-open
UDID=$(xcrun simctl list devices available -j | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
print([x["udid"] for k,v in sorted(d.items()) if "iOS" in k for x in v if x["name"].startswith("iPhone")][-1])')
xcodebuild -project Jjal.xcodeproj -scheme Jjal -configuration Debug -destination "id=$UDID" -derivedDataPath build/ui \
  CODE_SIGN_IDENTITY=- build-for-testing > build/uitest-build.log 2>&1 || { grep -E "error:" build/uitest-build.log | sort -u | head -30; exit 1; }
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl install "$UDID" build/ui/Build/Products/Debug-iphonesimulator/Jjal.app
xcrun simctl spawn "$UDID" defaults write .GlobalPreferences AppleKeyboards -array com.ecom0101.jjal.keyboard "en_US@sw=QWERTY;hw=Automatic"
xcrun simctl spawn "$UDID" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl shutdown "$UDID"
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b >/dev/null
rm -rf build/ui.xcresult
status=0
xcodebuild -project Jjal.xcodeproj -scheme Jjal -destination "id=$UDID" -derivedDataPath build/ui -resultBundlePath build/ui.xcresult \
  test-without-building > build/uitest.log 2>&1 || status=$?
xcrun xcresulttool export attachments --path build/ui.xcresult --output-path shots/ui >/dev/null 2>&1 || true
grep -E "error:|Test Case.*(passed|failed)" build/uitest.log | cut -c1-600 | head -20
exit $status

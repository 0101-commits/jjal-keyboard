#!/bin/bash
# 서명하기 전의 Jjal.ipa 를 만든다. 쓰는 법: tools/ipa.sh [버전] [빌드 번호]
# SideStore 와 Impactor 는 앱 파일에 적힌 권한(공용 저장소)을 읽어 다시 서명하므로, 임시 서명으로 권한을 적어 둔다.
set -e
cd "$(dirname "$0")/.."
VERSION=${1:-0.1.0}; BUILD=${2:-1}
rm -rf build/ipa; mkdir -p build/ipa/Payload
[ -d Jjal.xcodeproj ] || ./setup.sh --no-open
xcodebuild -project Jjal.xcodeproj -scheme Jjal -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -archivePath build/ipa/Jjal.xcarchive archive CODE_SIGNING_ALLOWED=NO \
  MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD" > build/ipa/build.log 2>&1 \
  || { grep -E "error:" build/ipa/build.log | sort -u | head -40; tail -20 build/ipa/build.log; exit 1; }
cp -R build/ipa/Jjal.xcarchive/Products/Applications/Jjal.app build/ipa/Payload/
APP=build/ipa/Payload/Jjal.app
for b in "$APP/PlugIns/JjalKeyboard.appex" "$APP/PlugIns/JjalMessages.appex" "$APP"; do
  test -d "$b" || { echo "$b 가 없습니다"; ls -R "$APP" | head -40; exit 1; }
  codesign --force --sign - --entitlements Config/Box.entitlements --generate-entitlement-der "$b"
  codesign -d --entitlements - --xml "$b" 2>/dev/null | grep -q "group.com.ecom0101.jjal.box" || { echo "$b 에 공용 저장소 권한이 없습니다"; exit 1; }
  /usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" -c "Print CFBundleShortVersionString" -c "Print CFBundleVersion" "$b/Info.plist"
done
if strings "$APP/Jjal" | grep -q "demo-klipy"; then echo "견본 자료가 배포판에 들어 있습니다"; exit 1; fi
rm -f Jjal.ipa
(cd build/ipa && zip -qry ../../Jjal.ipa Payload)
ls -la Jjal.ipa

#!/bin/bash
# 시뮬레이터에 견본 자료로 앱을 띄워 화면을 찍는다 → shots/*.png. 로그인이나 서버 없이 된다.
# 쓰는 법: tools/shots.sh [화면 이름 ...]
set -e
cd "$(dirname "$0")/.."
SCREENS=("$@"); [ $# -eq 0 ] && SCREENS=(library empty setup fresh detail settings kb-gifs kb-found kb-search kb-type kb-numbers kb-noaccess messages)
mkdir -p build shots
[ -d Jjal.xcodeproj ] || ./setup.sh --no-open
UDID=$(xcrun simctl list devices available -j | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
c=[(k,x) for k,v in sorted(d.items()) if "iOS" in k for x in v if x["name"].startswith("iPhone")]
b=[x for k,x in c if x["state"]=="Booted"]
print((b or [c[-1][1]])[0]["udid"])')
# 빌드하는 동안 시뮬레이터가 켜지게 먼저 켜 둔다.
xcrun simctl boot "$UDID" 2>/dev/null || true
if ! xcodebuild -project Jjal.xcodeproj -scheme Jjal -configuration Debug -destination "id=$UDID" \
  -derivedDataPath build CODE_SIGN_IDENTITY=- build > build/build.log 2>&1; then
  grep -E "error:" build/build.log | sort -u | head -40; tail -5 build/build.log; exit 1
fi
grep -E "warning:.*(Shared|Core|App|Keyboard|Messages)/" build/build.log | sort -u | head -20 || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 9:41 2>/dev/null || true
xcrun simctl install "$UDID" build/Build/Products/Debug-iphonesimulator/Jjal.app
show() { xcrun simctl launch --terminate-running-process "$UDID" com.ecom0101.jjal -demo YES -screen "$1" -AppleLanguages "(ko-KR)" -AppleLocale ko_KR >/dev/null; }
# 처음 여는 앱은 오래 걸려 빈 화면이 찍힌다. 한 번 열어 두고 시작한다.
show library || true; sleep 15
status=0
for s in "${SCREENS[@]}"; do
  show "$s" || true
  sleep 5
  xcrun simctl io "$UDID" screenshot "shots/$s.png" >/dev/null 2>&1
  if xcrun simctl spawn "$UDID" launchctl list | grep "com.ecom0101.jjal" >/dev/null; then echo "shots/$s.png"; else echo "$s 화면에서 앱이 꺼졌습니다"; status=1; fi
done
if [ $status -ne 0 ]; then
  for f in $(ls -t ~/Library/Logs/DiagnosticReports/Jjal*.ips 2>/dev/null | head -3); do cp "$f" "build/crash-$(basename "$f" .ips).log"; done
fi
exit $status

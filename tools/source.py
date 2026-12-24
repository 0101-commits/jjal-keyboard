"""SideStore 앱 목록(source.json). 쓰는 법: python3 tools/source.py 버전 빌드번호 저장소 바뀐내용"""
import datetime, json, os, sys

version, build, repo, note = sys.argv[1:5]
rel = f"https://github.com/{repo}/releases/download/latest"
json.dump({
    "name": "움짤 키보드",
    "identifier": "com.ecom0101.jjal.source",
    "sourceURL": f"{rel}/source.json",
    "apps": [{
        "name": "움짤 키보드",
        "bundleIdentifier": "com.ecom0101.jjal",
        "developerName": "ecom0101",
        "subtitle": "내 움짤을 태그로 찾아 보내기",
        "localizedDescription": "모아 둔 움짤에 태그를 달고 키보드와 iMessage에서 찾아 보냅니다.",
        "iconURL": f"https://raw.githubusercontent.com/{repo}/main/App/Assets.xcassets/AppIcon.appiconset/icon-1024x1024.png",
        "tintColor": "1F66E5",
        "versions": [{
            "version": version,
            "buildVersion": build,
            "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "localizedDescription": note.splitlines()[0][:200],
            "downloadURL": f"{rel}/Jjal.ipa",
            "size": os.path.getsize("Jjal.ipa"),
            "minOSVersion": "17.0",
        }],
        "appPermissions": {
            "entitlements": ["com.apple.security.application-groups"],
            "privacy": {"NSPhotoLibraryAddUsageDescription": "고른 움짤을 사진 앱에 저장할 때 써요."},
        },
    }],
    "news": [],
}, open("source.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)

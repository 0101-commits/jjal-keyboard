import Foundation

/// 세 화면이 함께 쓰는 저장 공간 찾기.
/// 무료 Apple ID 로 서명하면 SideStore, Impactor 가 이름 뒤에 팀 번호를 붙인다(group.…box.TEAMID).
/// 그래서 이름을 코드에 못 박지 않고, 설치된 앱에 든 서명 정보에서 실제 이름을 읽는다.
public enum Box {
    public static let base = "group.com.ecom0101.jjal.box"

    public static func groups(inProfile data: Data) -> [String] {
        guard let a = data.range(of: Data("<?xml".utf8)),
              let b = data.range(of: Data("</plist>".utf8), in: a.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: data[a.lowerBound..<b.upperBound], format: nil) as? [String: Any],
              let ent = plist["Entitlements"] as? [String: Any]
        else { return [] }
        return ent["com.apple.security.application-groups"] as? [String] ?? []
    }

    public static func find(_ bundle: Bundle = .main) -> (id: String, url: URL)? {
        var names: [String] = []
        if let p = bundle.url(forResource: "embedded", withExtension: "mobileprovision"), let d = try? Data(contentsOf: p) {
            names = groups(inProfile: d).filter { $0.hasPrefix(base) }
        }
        names += (bundle.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []).filter { $0.hasPrefix(base) }
        for id in names + [base] {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) {
                return (id, url.appendingPathComponent("Box"))
            }
        }
        return nil
    }
}

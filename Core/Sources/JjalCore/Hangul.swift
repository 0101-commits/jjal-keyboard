import Foundation

/// 두벌식 한글 조합. 누른 자모를 순서대로 받아 글자로 만든다.
public enum Hangul {
    static let cho = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    static let jung = Array("ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ")
    /// 0번은 받침 없음
    static let jong = Array(" ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ")

    static let pairs: [String: Character] = [
        "ㅗㅏ": "ㅘ", "ㅗㅐ": "ㅙ", "ㅗㅣ": "ㅚ", "ㅜㅓ": "ㅝ", "ㅜㅔ": "ㅞ", "ㅜㅣ": "ㅟ", "ㅡㅣ": "ㅢ",
        "ㄱㅅ": "ㄳ", "ㄴㅈ": "ㄵ", "ㄴㅎ": "ㄶ", "ㄹㄱ": "ㄺ", "ㄹㅁ": "ㄻ", "ㄹㅂ": "ㄼ",
        "ㄹㅅ": "ㄽ", "ㄹㅌ": "ㄾ", "ㄹㅍ": "ㄿ", "ㄹㅎ": "ㅀ", "ㅂㅅ": "ㅄ",
    ]
    static let split: [Character: String] = Dictionary(uniqueKeysWithValues: pairs.map { ($1, $0) })

    public static func isJamo(_ c: Character) -> Bool { cho.contains(c) || jung.contains(c) || split[c] != nil }

    public static func compose(_ keys: [Character]) -> String {
        var out = ""
        var c: Character?, v: Character?, t: Character?

        func flush() {
            if let c, let v, let ci = cho.firstIndex(of: c), let vi = jung.firstIndex(of: v) {
                let ti = t.flatMap { jong.firstIndex(of: $0) } ?? 0
                out.unicodeScalars.append(Unicode.Scalar(0xAC00 + UInt32((ci * 21 + vi) * 28 + ti))!)
            } else if let one = c ?? v {
                out.append(one)
            }
            c = nil; v = nil; t = nil
        }

        for k in keys {
            if jung.contains(k) {
                if let tail = t {
                    // 받침이 다음 글자의 첫소리로 넘어간다. 겹받침은 뒤쪽만 넘어간다.
                    if let two = split[tail] {
                        t = two.first
                        flush()
                        c = two.last
                    } else {
                        t = nil
                        flush()
                        c = tail
                    }
                    v = k
                } else if let old = v {
                    if let both = pairs[String([old, k])] { v = both } else { flush(); v = k }
                } else {
                    v = k
                }
            } else if cho.contains(k) {
                if let tail = t {
                    if let both = pairs[String([tail, k])] { t = both } else { flush(); c = k }
                } else if c != nil, v != nil, jong.contains(k) {
                    t = k
                } else {
                    flush()
                    c = k
                }
            } else {
                flush()
                out.append(k)
            }
        }
        flush()
        return out
    }

    /// 글자를 누른 자모 순서로 푼다. 「퇴근」은 ㅌㅗㅣㄱㅡㄴ. 치는 도중의 「퇴그」로도 찾기 위한 것이다.
    public static func keys(_ s: String) -> String {
        var out = ""
        func put(_ c: Character) { if let two = split[c] { out += two } else { out.append(c) } }
        for ch in s.precomposedStringWithCanonicalMapping.lowercased() {
            if let u = ch.unicodeScalars.first?.value, (0xAC00...0xD7A3).contains(u) {
                let i = Int(u - 0xAC00)
                put(cho[i / 588])
                put(jung[i % 588 / 28])
                if i % 28 > 0 { put(jong[i % 28]) }
            } else if !ch.isWhitespace {
                put(ch)
            }
        }
        return out
    }
}

/// 입력창에 반영할 변화: 뒤에서 몇 글자를 지우고 무엇을 넣는지
public struct TextEdit: Equatable {
    public let delete: Int
    public let insert: String
}

/// 지금 조합하고 있는 글자 묶음. 띄어쓰기나 커서 이동이 있으면 reset 한다.
public struct Composer {
    private var keys: [Character] = []
    public private(set) var text = ""
    public init() {}

    public var isEmpty: Bool { keys.isEmpty }

    public mutating func type(_ key: Character) -> TextEdit {
        keys.append(key)
        return refresh()
    }

    /// 자모 하나를 지운다. 조합 중인 글자가 없으면 nil 이고, 입력창에서 한 글자를 지우면 된다.
    public mutating func deleteLast() -> TextEdit? {
        guard !keys.isEmpty else { return nil }
        keys.removeLast()
        return refresh()
    }

    public mutating func reset() { keys = []; text = "" }

    private mutating func refresh() -> TextEdit {
        let old = Array(text)
        text = Hangul.compose(keys)
        let new = Array(text)
        var same = 0
        while same < min(old.count, new.count), old[same] == new[same] { same += 1 }
        return TextEdit(delete: old.count - same, insert: String(new[same...]))
    }
}

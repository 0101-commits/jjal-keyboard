#if DEBUG
import JjalCore
import SwiftUI
import UIKit

/// 화면 촬영용 견본. 움짤은 코드로 그린 그림이고 배포판에는 들어가지 않는다.
/// 실행 인자: -demo YES -screen 이름
enum Demo {
    static var on: Bool { UserDefaults.standard.bool(forKey: "demo") }
    static var screen: String? { on ? UserDefaults.standard.string(forKey: "screen") : nil }
    static func isScreenOnly(_ s: String) -> Bool { s.hasPrefix("kb-") || s == "messages" }

    static let faces: [(String, UIColor)] = [
        ("퇴근", .systemBlue), ("신남", .systemIndigo), ("월요일", .systemGray), ("미안", .systemTeal),
        ("축하", .systemOrange), ("고마워", .systemPink), ("야근", .darkGray),
    ]

    static func store() -> LibraryStore {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("demo")
        try? FileManager.default.removeItem(at: root)
        let s = LibraryStore(root: root, writer: .app)
        guard screen != "empty" else { return s }
        for (i, f) in faces.enumerated().reversed() { _ = try? s.add(gif(i, f.1), tags: i < 2 ? ["퇴근", f.0] : [f.0]) }
        if screen != "setup" { s.save(KeyboardStatus(time: Date(), memoryMB: 31)) }
        return s
    }

    static func gif(_ kind: Int, _ color: UIColor) -> Data {
        let size = CGSize(width: 240, height: 200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let r = UIGraphicsImageRenderer(size: size, format: format)
        return Gif.encode((0..<12).map { n in
            let img = r.image { c in
                UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: size))
                color.withAlphaComponent(0.18).setFill(); c.fill(CGRect(origin: .zero, size: size))
                let t = Double(n) / 12 * 2 * .pi
                let at = CGPoint(x: 120 + 26 * sin(t + Double(kind)), y: 104 - 16 * abs(sin(t)))
                color.setFill()
                UIBezierPath(ovalIn: CGRect(x: at.x - 55, y: at.y - 58, width: 110, height: 116)).fill()
                UIColor.white.setFill()
                for dx in [-20.0, 20.0] { UIBezierPath(ovalIn: CGRect(x: at.x + dx - 6, y: at.y - 16, width: 12, height: 15)).fill() }
                UIBezierPath(ovalIn: CGRect(x: at.x - 14, y: at.y + 14, width: 28, height: kind % 2 == 0 ? 20 : 8)).fill()
            }
            return (img.cgImage!, 0.08)
        }) ?? Data()
    }

    static func found() -> [KlipyGif] {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("demo-klipy")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return (0..<9).map { i in
            let url = dir.appendingPathComponent("\(i).gif")
            try? gif(i + 3, [.systemPurple, .systemRed, .systemGreen][i % 3]).write(to: url)
            return KlipyGif(id: "\(i)", title: "견본", preview: url, full: url)
        }
    }
}

/// 키보드와 iMessage 화면은 다른 앱 안에서만 열리므로 여기에 그대로 얹어 촬영한다.
struct DemoScreen: View {
    let name: String
    @StateObject private var browse: Browse
    @StateObject private var typing: Typing
    @StateObject private var field: Field

    final class Field: ObservableObject { @Published var text = "" }

    init(name: String, lib: Library) {
        self.name = name
        if name == "kb-found" || name == "messages" {
            var s = AppSettings()
            s.klipyKey = "demo"
            try? lib.store.save(s)
        }
        let field = Field()
        let b = Browse(store: lib.store, doneText: name == "messages" ? "삽입됨" : "복사됨",
                       doneNotice: name == "messages" ? nil : "입력창을 길게 눌러 붙여넣기",
                       search: { _, _ in Demo.found() }, send: { g, _ in
                           // 화면 시험(test0)이 무엇을 골랐는지 읽는다. 다른 견본 화면의 입력칸은 비워 둔다.
                           if name == "kb-gifs" { field.text += field.text.isEmpty ? g.label : " / " + g.label }
                           return true
                       })
        let t = Typing(browse: b, insert: { field.text += $0 }, delete: { _ = field.text.popLast() })
        _browse = StateObject(wrappedValue: b)
        _typing = StateObject(wrappedValue: t)
        _field = StateObject(wrappedValue: field)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading) {
                Text("오늘도 야근이야?").padding(12).background(Theme.board, in: RoundedRectangle(cornerRadius: 16))
                Spacer()
                Text(field.text.isEmpty ? " " : field.text).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(9).overlay(Capsule().stroke(Theme.line)).accessibilityIdentifier("typed")
            }
            .padding()
            if name == "messages" {
                MessagesScreen(browse: browse).frame(height: 460)
            } else {
                KeyboardScreen(browse: browse, typing: typing, globe: AnyView(Key(symbol: "globe", name: "다음 키보드", dark: true) {}))
            }
        }
        .task {
            browse.reload(canSend: name != "kb-noaccess")
            switch name {
            case "kb-search":
                typing.open(.search)
                "ㅌㅗㅣㄱㅡ".forEach { typing.key(String($0)) }
            case "kb-type":
                typing.open(.host)
                "ㅇㅏㄴㅎㅇㅏㅆㅇㅓ".forEach { typing.key(String($0)) }
            case "kb-numbers":
                typing.open(.host)
                typing.layer = .numbers
            case "kb-found", "messages":
                browse.pickTag("퇴근")
                try? await Task.sleep(for: .seconds(4))
                if let g = browse.mine.first { browse.pick(g) }
            default: break
            }
        }
    }
}
#endif

import JjalCore
import SwiftUI
import UIKit

/// 키보드의 글자 입력 상태. 글자는 지금 쓰는 앱의 입력창(host)이나 움짤 검색칸(search)으로 간다.
@MainActor
final class Typing: ObservableObject {
    enum Target { case host, search }
    enum Page { case gifs, letters }
    enum Layer { case hangul, shift, numbers }

    @Published var page: Page = .gifs
    @Published private(set) var target: Target = .host
    @Published var layer: Layer = .hangul

    private let browse: Browse
    private let insert: (String) -> Void
    private let delete: () -> Void
    private var host = Composer()
    private var search = Composer()
    private var fixed = ""
    private(set) var lastEdit = Date.distantPast

    init(browse: Browse, insert: @escaping (String) -> Void, delete: @escaping () -> Void) {
        self.browse = browse
        self.insert = insert
        self.delete = delete
    }

    /// 커서가 옮겨지거나 입력창이 바뀌면 조합을 끝낸다.
    func hostMoved() { host.reset() }
    var composing: String { host.text }

    func open(_ t: Target) {
        host.reset()
        search.reset()
        fixed = browse.query
        target = t
        layer = .hangul
        page = .letters
    }

    func showGifs() {
        host.reset()
        page = .gifs
        browse.runSearch()
    }

    func pickTag(_ t: String) {
        browse.pickTag(t)
        showGifs()
    }

    func clear() {
        search.reset()
        fixed = ""
        browse.setQuery("")
    }

    func key(_ s: String) {
        lastEdit = Date()
        let c = Character(s)
        let jamo = Hangul.isJamo(c)
        if page == .letters, target == .search {
            if jamo {
                _ = search.type(c)
            } else {
                fixed += search.text + s
                search.reset()
            }
            browse.setQuery(fixed + search.text)
        } else if jamo {
            apply(host.type(c))
        } else {
            host.reset()
            insert(s)
        }
        if layer == .shift { layer = .hangul }
    }

    func backspace() {
        lastEdit = Date()
        if page == .letters, target == .search {
            if search.deleteLast() == nil, !fixed.isEmpty { fixed.removeLast() }
            browse.setQuery(fixed + search.text)
        } else if let e = host.deleteLast() {
            apply(e)
        } else {
            delete()
        }
    }

    private func apply(_ e: TextEdit) {
        for _ in 0..<e.delete { delete() }
        if !e.insert.isEmpty { insert(e.insert) }
    }
}

struct KeyboardScreen: View {
    static let height: CGFloat = 316

    @ObservedObject var browse: Browse
    @ObservedObject var typing: Typing
    /// 다음 키보드로 넘기는 버튼. 아이폰이 직접 보여 주는 기종에서는 nil
    var globe: AnyView?
    @State private var howTo = false

    var body: some View {
        VStack(spacing: 7) {
            searchBar
            if typing.page == .gifs { gifs } else { letters }
        }
        .padding(.horizontal, 4).padding(.top, 8).padding(.bottom, 4)
        .frame(height: Self.height)
        .background(Theme.board)
        .environment(\.colorScheme, .light)
    }

    private var searching: Bool { typing.page == .letters && typing.target == .search }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Button { typing.open(.search) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.sub)
                    if browse.query.isEmpty && !searching {
                        Text(browse.placeholder).foregroundStyle(Theme.sub)
                    } else {
                        HStack(spacing: 1) {
                            Text(browse.query).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.head)
                            if searching { Rectangle().fill(Theme.blue).frame(width: 2, height: 18) }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .font(.system(size: 15))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(browse.query.isEmpty ? browse.placeholder : "검색어 \(browse.query)")
            .accessibilityIdentifier("search")
            if !browse.query.isEmpty {
                Button(action: typing.clear) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dark).frame(width: 30, height: 36)
                }
                .buttonStyle(.plain).accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.leading, 10).padding(.trailing, 4).frame(height: 36)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.blue, lineWidth: searching ? 2 : 0))
        .padding(.horizontal, 3)
    }

    // MARK: 움짤 보기

    private var gifs: some View {
        VStack(spacing: 7) {
            if browse.canSend {
                ChipRow(tags: browse.tags, picked: browse.query, tap: typing.pickTag).padding(.horizontal, 3)
            } else {
                accessCard
            }
            if let n = browse.notice {
                Text(n).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.blue).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                    .accessibilityIdentifier("notice")
            }
            if !howTo || browse.canSend { GifGrid(model: browse) } else { Spacer(minLength: 0) }
            // 지구본은 글자판과 같은 자리(왼쪽에서 둘째). 첫 글쇠 너비와 사이도 글자판과 같아야 자리가 어긋나지 않는다
            HStack(spacing: 5) {
                Key("가나다", dark: true) { typing.open(.host) }.frame(width: 58)
                if let globe { globe.frame(width: 44) }
                Key("띄어쓰기") { typing.key(" ") }
                Key(symbol: "delete.left", name: "지우기", dark: true, repeats: true) { typing.backspace() }.frame(width: 56)
            }
            .frame(height: 42)
        }
    }

    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("전체 접근을 켜면 움짤을 보낼 수 있어요").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.ink)
            Text("검색어만 KLIPY로 보내고, 입력한 글자는 저장하지 않아요").font(.system(size: 12.5)).foregroundStyle(Theme.sub)
            if howTo {
                Text("1. 아이폰 설정에서 앱, 움짤 키보드를 차례로 열기\n2. 키보드 누르기\n3. 「전체 접근 허용」 켜기\n4. 이 키보드를 다시 열기")
                    .font(.system(size: 13.5)).foregroundStyle(Theme.ink).lineSpacing(3).padding(.vertical, 4)
            }
            Button(howTo ? "접기" : "켜는 방법 보기") { howTo.toggle() }
                .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.blue).frame(minHeight: 26)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.white, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 3)
    }

    // MARK: 글자 입력

    private static func rows(_ layer: Typing.Layer) -> [[String]] {
        let lines: [String]
        switch layer {
        case .hangul: lines = ["ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
        case .shift: lines = ["ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
        case .numbers: lines = ["1234567890", "-/:;()₩&@\"", ".,?!~^#"]
        }
        return lines.map { line in line.map { String($0) } }
    }

    private var letters: some View {
        let rows = Self.rows(typing.layer)
        return VStack(spacing: 7) {
            strip.frame(height: 56)
            keys(rows[0])
            keys(rows[1]).padding(.horizontal, rows[1].count == 9 ? 16 : 0)
            HStack(spacing: 5) {
                if typing.layer == .numbers {
                    Key(symbol: "return", name: typing.target == .host ? "줄바꿈" : "찾기", dark: true) {
                        typing.target == .host ? typing.key("\n") : typing.showGifs()
                    }.frame(width: 46)
                } else {
                    Key(symbol: typing.layer == .shift ? "shift.fill" : "shift", name: "쌍자음", dark: true) {
                        typing.layer = typing.layer == .shift ? .hangul : .shift
                    }.frame(width: 46)
                }
                keys(rows[2])
                Key(symbol: "delete.left", name: "지우기", dark: true, repeats: true) { typing.backspace() }.frame(width: 46)
            }
            HStack(spacing: 5) {
                Key(typing.layer == .numbers ? "가나다" : "123", dark: true) {
                    typing.layer = typing.layer == .numbers ? .hangul : .numbers
                }.frame(width: 58)
                if let globe { globe.frame(width: 44) }
                Key("띄어쓰기") { typing.key(" ") }
                Key("움짤 보기", blue: true) { typing.showGifs() }.frame(width: 92)
            }
        }
    }

    /// 검색 중에는 내 보관함 결과를, 글을 쓸 때는 태그를 자판 위에 보인다.
    @ViewBuilder private var strip: some View {
        if typing.target == .search, !browse.query.isEmpty {
            if browse.mine.isEmpty {
                Text(browse.hasKlipy ? "내 보관함에는 없어요. 「움짤 보기」를 누르면 KLIPY에서 찾아요" : "내 보관함에 없어요")
                    .font(.system(size: 13)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 6) {
                    ForEach(browse.mine.prefix(4)) { g in
                        Button { browse.pick(g); typing.showGifs() } label: {
                            GifPlayer(url: g.preview).allowsHitTesting(false)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityLabel(g.label)
                    }
                    ForEach(0..<max(0, 4 - browse.mine.count), id: \.self) { _ in Color.clear }
                }
                .padding(.horizontal, 3)
            }
        } else {
            ChipRow(tags: browse.tags, picked: browse.query, tap: typing.pickTag).padding(.horizontal, 3)
        }
    }

    private func keys(_ row: [String]) -> some View {
        HStack(spacing: 5) { ForEach(row, id: \.self) { k in Key(k, big: true) { typing.key(k) } } }
    }
}

/// 자판 버튼. 손가락이 닿는 순간 입력돼 빠르게 쳐도 빠지지 않는다.
struct Key: UIViewRepresentable {
    var text: String?
    var symbol: String?
    var name: String
    var dark = false, blue = false, big = false, repeats = false
    let action: () -> Void

    init(_ text: String, dark: Bool = false, blue: Bool = false, big: Bool = false, action: @escaping () -> Void) {
        self.text = text
        name = text
        (self.dark, self.blue, self.big, self.action) = (dark, blue, big, action)
    }
    init(symbol: String, name: String, dark: Bool = false, repeats: Bool = false, action: @escaping () -> Void) {
        self.symbol = symbol
        self.name = name
        (self.dark, self.repeats, self.action) = (dark, repeats, action)
    }

    func makeUIView(context: Context) -> KeyControl { KeyControl() }

    func updateUIView(_ v: KeyControl, context: Context) {
        v.action = action
        v.repeats = repeats
        v.base = UIColor(blue ? Theme.blue : dark ? Theme.dark : .white)
        v.label.text = text
        v.label.font = .systemFont(ofSize: big ? 20 : 14, weight: blue ? .bold : .medium)
        v.label.textColor = UIColor(blue ? .white : Theme.ink)
        v.icon.image = symbol.flatMap { UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: 17)) }
        v.accessibilityLabel = name
    }

    func sizeThatFits(_ p: ProposedViewSize, uiView: KeyControl, context: Context) -> CGSize? {
        CGSize(width: p.width ?? 32, height: p.height ?? 42)
    }
}

final class KeyControl: UIControl {
    var action: () -> Void = {}
    var repeats = false
    var base = UIColor.white { didSet { backgroundColor = base } }
    let label = UILabel(), icon = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 6
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        icon.contentMode = .center
        icon.tintColor = UIColor(Theme.ink)
        addSubview(label)
        addSubview(icon)
        isAccessibilityElement = true
        accessibilityTraits = [.button, .keyboardKey]
        addTarget(self, action: #selector(down), for: .touchDown)
        addTarget(self, action: #selector(up), for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 2, dy: 0)
        icon.frame = bounds
    }

    /// 버튼 사이 틈을 눌러도 가까운 버튼이 눌린다.
    override func point(inside p: CGPoint, with event: UIEvent?) -> Bool { bounds.insetBy(dx: -2.5, dy: -3.5).contains(p) }

    override func accessibilityActivate() -> Bool { action(); return true }

    @objc private func down() {
        alpha = 0.55
        action()
        if repeats { perform(#selector(again), with: nil, afterDelay: 0.45) }
    }

    @objc private func again() {
        action()
        perform(#selector(again), with: nil, afterDelay: 0.08)
    }

    @objc private func up() {
        alpha = 1
        NSObject.cancelPreviousPerformRequests(withTarget: self)
    }

    override func willMove(toWindow w: UIWindow?) {
        super.willMove(toWindow: w)
        if w == nil { up() }
    }
}

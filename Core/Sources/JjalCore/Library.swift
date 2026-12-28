import Foundation

public struct StoredGif: Codable, Identifiable, Hashable {
    public let id: String
    public var tags: [String]
    public let added: Date
    public let width: Int, height: Int, bytes: Int
}

public struct AppSettings: Codable, Equatable {
    public var klipyKey = ""
    public init() {}
}

/// 키보드가 마지막으로 열렸을 때의 상태. 전체 접근이 꺼져 있으면 키보드가 적을 수 없다.
public struct KeyboardStatus: Codable, Equatable {
    public let time: Date
    public let memoryMB: Double
    public init(time: Date, memoryMB: Double) { self.time = time; self.memoryMB = memoryMB }
}

public enum ImportError: Error, Equatable, LocalizedError {
    case notGif, still, tooBig, broken, duplicate
    public var errorDescription: String? {
        switch self {
        case .notGif: "GIF 파일이 아니에요"
        case .still: "움직이지 않는 사진이에요"
        case .tooBig: "20MB가 넘어 키보드에서 쓸 수 없어요"
        case .broken: "파일을 읽을 수 없어요"
        case .duplicate: "이미 보관함에 있어요"
        }
    }
}

/// 본체 앱, 키보드, iMessage 화면이 함께 읽는 보관함.
/// library.json 은 본체 앱만 쓴다. 쓴 기록은 화면마다 다른 파일에 적어 서로 덮어쓰지 않는다.
public final class LibraryStore: Sendable {
    public enum Writer: String, CaseIterable, Sendable { case app, keyboard, messages }

    private struct Usage: Codable {
        var items: [String: Date] = [:]
        var tags: [String: Int] = [:]
    }

    public static let defaultTags = ["퇴근", "축하", "미안", "고마워", "월요일"]
    public static let maxBytes = 20 * 1024 * 1024

    public let root: URL
    private let writer: Writer
    private var gifs: URL { root.appendingPathComponent("gifs") }

    public init(root: URL, writer: Writer) {
        self.root = root
        self.writer = writer
    }

    public func original(_ id: String) -> URL { gifs.appendingPathComponent("\(id).gif") }
    public func preview(_ id: String) -> URL { gifs.appendingPathComponent("\(id).small.gif") }

    // MARK: 읽기

    /// 최근에 쓴 것이 먼저, 쓴 적이 없으면 최근에 넣은 것이 먼저
    public func items() throws -> [StoredGif] {
        let used = usage().items
        return try raw().sorted { (used[$0.id] ?? $0.added) > (used[$1.id] ?? $1.added) }
    }

    public static func filter(_ items: [StoredGif], _ query: String) -> [StoredGif] {
        let q = Hangul.keys(query)
        return q.isEmpty ? items : items.filter { $0.tags.contains { Hangul.keys($0).contains(q) } }
    }

    /// 자주 쓰는 태그. 모자라면 기본 태그로 채운다.
    public func topTags(_ items: [StoredGif], count: Int = 5) -> [String] {
        let used = usage().tags
        var score: [String: Int] = [:]
        for t in items.flatMap(\.tags) { score[t, default: 0] += 1 }
        for t in score.keys { score[t]! += 3 * (used[t] ?? 0) }
        let mine = score.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map(\.key)
        return Array((mine + Self.defaultTags.filter { score[$0] == nil }).prefix(count))
    }

    // MARK: 보관함 고치기(본체 앱)

    @discardableResult
    public func add(_ data: Data, tags: [String] = []) throws -> StoredGif {
        guard let info = Gif.info(data) else { throw ImportError.notGif }
        guard info.frames > 1 else { throw ImportError.still }
        guard data.count <= Self.maxBytes else { throw ImportError.tooBig }
        var all = try raw()
        if all.contains(where: { $0.bytes == data.count && (try? Data(contentsOf: original($0.id))) == data }) {
            throw ImportError.duplicate
        }
        guard let small = Gif.preview(data) else { throw ImportError.broken }
        let item = StoredGif(id: UUID().uuidString, tags: Self.clean(tags), added: Date(),
                               width: info.width, height: info.height, bytes: data.count)
        try FileManager.default.createDirectory(at: gifs, withIntermediateDirectories: true)
        try data.write(to: original(item.id), options: .atomic)
        try small.write(to: preview(item.id), options: .atomic)
        all.append(item)
        try save(all, "library.json")
        return item
    }

    public func setTags(_ id: String, _ tags: [String]) throws {
        var all = try raw()
        guard let i = all.firstIndex(where: { $0.id == id }) else { return }
        all[i].tags = Self.clean(tags)
        try save(all, "library.json")
    }

    public func remove(_ id: String) throws {
        try save(raw().filter { $0.id != id }, "library.json")
        try? FileManager.default.removeItem(at: original(id))
        try? FileManager.default.removeItem(at: preview(id))
    }

    /// 빈칸과 # 을 떼고 같은 태그를 하나로 합친다.
    public static func clean(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        return tags.map { $0.precomposedStringWithCanonicalMapping.trimmingCharacters(in: CharacterSet(charactersIn: "# \n\t,")) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    // MARK: 쓴 기록, 설정, 상태

    /// 전체 접근이 꺼진 키보드에서는 적히지 않는다. 보내기에는 영향이 없다.
    public func recordUse(item: String? = nil, tag: String? = nil) {
        let name = "usage-\(writer.rawValue).json"
        var u: Usage = (try? load(name)) ?? Usage()
        if let item { u.items[item] = Date() }
        if let tag { u.tags[tag, default: 0] += 1 }
        try? save(u, name)
    }

    public var settings: AppSettings { (try? load("settings.json")) ?? AppSettings() }
    /// KLIPY 키가 들어 있어 폰 백업에 넣지 않는다. 저장할 때마다 파일이 새로 생기므로 매번 표시한다.
    public func save(_ s: AppSettings) throws {
        try save(s, "settings.json")
        var file = root.appendingPathComponent("settings.json")
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? file.setResourceValues(values)
    }

    public var keyboardStatus: KeyboardStatus? { try? load("keyboard.json") }
    public func save(_ s: KeyboardStatus) { try? save(s, "keyboard.json") }

    // MARK: 파일

    private func raw() throws -> [StoredGif] {
        // 파일이 있는데 못 읽으면 오류로 알린다. 빈 목록으로 보고 덮어쓰면 보관함을 잃는다.
        FileManager.default.fileExists(atPath: root.appendingPathComponent("library.json").path) ? try load("library.json") : []
    }

    private func usage() -> Usage {
        Writer.allCases.reduce(into: Usage()) { sum, w in
            guard let u: Usage = try? load("usage-\(w.rawValue).json") else { return }
            sum.items.merge(u.items) { max($0, $1) }
            sum.tags.merge(u.tags, uniquingKeysWith: +)
        }
    }

    private func load<T: Decodable>(_ name: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(contentsOf: root.appendingPathComponent(name)))
    }

    private func save<T: Encodable>(_ value: T, _ name: String) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: root.appendingPathComponent(name), options: .atomic)
    }
}

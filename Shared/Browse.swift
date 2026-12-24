import JjalCore
import SwiftUI

/// 목록에 보이는 움짤 하나. 내 보관함 것이거나 KLIPY 것이다.
struct Shown: Identifiable, Equatable {
    let id: String
    let label: String
    let preview: URL
    let full: URL
    let mine: Bool
}

/// 키보드와 iMessage 화면이 함께 쓰는 찾기와 보내기
@MainActor
final class Browse: ObservableObject {
    enum Remote: Equatable { case off, idle, loading, found([Shown]), failed(String) }
    enum Mark: Equatable { case busy, done }

    @Published private(set) var query = ""
    @Published private(set) var tags: [String] = LibraryStore.defaultTags
    @Published private(set) var mine: [Shown] = []
    @Published private(set) var remote: Remote = .off
    @Published private(set) var marks: [String: Mark] = [:]
    @Published private(set) var notice: String?
    @Published private(set) var canSend = true
    @Published private(set) var libraryEmpty = true

    let doneText: String
    private let store: LibraryStore?
    private let search: (String, String) async throws -> [KlipyGif]
    /// 움짤을 복사하거나 입력창에 넣는다. 됐으면 true
    private let send: (Shown, Data) async -> Bool
    private let doneNotice: String?
    private var items: [StoredGif] = []
    private var key = ""
    private var job: Task<Void, Never>?
    private var busy = false

    init(store: LibraryStore?, doneText: String, doneNotice: String? = nil,
         search: @escaping (String, String) async throws -> [KlipyGif] = { try await Klipy(key: $0).search($1) },
         send: @escaping (Shown, Data) async -> Bool) {
        self.store = store
        self.doneText = doneText
        self.doneNotice = doneNotice
        self.search = search
        self.send = send
    }

    var hasKlipy: Bool { !key.isEmpty && canSend }
    /// 「Search KLIPY」는 KLIPY 이용 조건에 있는 문구라 영어 그대로 쓴다.
    var placeholder: String { hasKlipy ? "Search KLIPY" : "내 보관함에서 찾기" }

    func reload(canSend: Bool = true) {
        self.canSend = canSend
        notice = nil
        marks = [:]
        busy = false
        guard let store else {
            notice = "보관함을 열지 못했어요. 움짤 키보드 앱을 열어 상태를 확인해 주세요"
            return
        }
        key = store.settings.klipyKey
        do { items = try store.items() } catch { notice = "보관함 파일을 읽지 못했어요" }
        tags = store.topTags(items)
        if !hasKlipy { remote = .off } else if remote == .off { remote = .idle }
        show()
    }

    /// 치는 동안에는 내 보관함만 찾는다. KLIPY 는 runSearch 에서 한 번만 묻는다.
    func setQuery(_ q: String) {
        guard q != query else { return }
        query = q
        notice = nil
        job?.cancel()
        remote = hasKlipy ? .idle : .off
        show()
    }

    func pickTag(_ t: String) {
        setQuery(t == query ? "" : t)
        if !query.isEmpty { store?.recordUse(tag: t) }
        runSearch()
    }

    func runSearch() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard hasKlipy, !q.isEmpty, remote == .idle || isFailed else { return }
        remote = .loading
        job?.cancel()
        job = Task { [key, search] in
            do {
                let r = try await search(key, q)
                guard !Task.isCancelled else { return }
                remote = .found(r.map { Shown(id: "k-" + $0.id, label: $0.title, preview: $0.preview, full: $0.full, mine: false) })
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                remote = .failed((error as? KlipyError ?? .server).localizedDescription)
            }
        }
    }

    private var isFailed: Bool { if case .failed = remote { return true }; return false }

    func pick(_ g: Shown) {
        guard canSend else { notice = "전체 접근을 켜면 보낼 수 있어요"; return }
        // 연달아 두 번 눌러도 한 번만 보낸다.
        guard !busy, marks[g.id] == nil else { return }
        busy = true
        notice = nil
        marks = [g.id: .busy]
        Task {
            let data: Data?
            if g.full.isFileURL {
                data = try? Data(contentsOf: g.full, options: .mappedIfSafe)
            } else if let (d, r) = try? await Klipy.session.data(from: g.full), (r as? HTTPURLResponse)?.statusCode == 200 {
                data = d
            } else {
                data = nil
            }
            var ok = false
            if let data, Gif.info(data) != nil { ok = await send(g, data) }
            busy = false
            guard ok else {
                marks = [:]
                notice = g.mine ? "움짤을 읽지 못했어요" : "움짤을 받지 못했어요. 다시 눌러 주세요"
                return
            }
            marks = [g.id: .done]
            notice = doneNotice
            if g.mine { store?.recordUse(item: String(g.id.dropFirst(2))) }
            try? await Task.sleep(for: .seconds(2.5))
            if marks[g.id] == .done { marks = [:] }
        }
    }

    private func show() {
        libraryEmpty = items.isEmpty
        guard let store else { return }
        mine = LibraryStore.filter(items, query).map {
            Shown(id: "m-" + $0.id, label: $0.tags.isEmpty ? "태그 없는 움짤" : $0.tags.joined(separator: ", "),
                  preview: store.preview($0.id), full: store.original($0.id), mine: true)
        }
    }

    var mineNote: String? {
        if !mine.isEmpty { return nil }
        if libraryEmpty { return canSend ? "움짤 키보드 앱에서 움짤을 가져오면 여기에 보여요" : "전체 접근을 켜면 보관함이 보여요" }
        return "「\(query)」 태그가 달린 움짤이 없어요"
    }

    var remoteNote: String? {
        switch remote {
        case .off: nil
        case .idle: query.isEmpty ? "검색어를 넣거나 태그를 누르면 찾아요" : "「움짤 보기」를 누르면 찾아요"
        case .loading: "찾는 중"
        case .found(let r): r.isEmpty ? "검색 결과가 없어요" : nil
        case .failed(let why): why
        }
    }

    var remoteShown: [Shown] { if case .found(let r) = remote { return r }; return [] }
}

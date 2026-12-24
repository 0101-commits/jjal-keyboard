import JjalCore
import SwiftUI

@main
struct JjalApp: App {
    @StateObject private var lib = Library()
    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if let s = Demo.screen, Demo.isScreenOnly(s) { DemoScreen(name: s, lib: lib) } else { HomeView().environmentObject(lib) }
                #else
                HomeView().environmentObject(lib)
                #endif
            }
            .tint(Theme.blue)
            .preferredColorScheme(.light)
        }
    }
}

/// 보관함 화면의 자료
@MainActor
final class Library: ObservableObject {
    @Published private(set) var items: [StoredGif] = []
    @Published private(set) var tags: [String] = []
    @Published private(set) var keyboard: KeyboardStatus?
    @Published private(set) var keyboardAdded = false
    @Published var settings = AppSettings()
    @Published var alert: String?

    let store: LibraryStore
    /// 공용 저장소 이름. nil 이면 키보드와 나눠 쓰지 못한다.
    let groupID: String?

    init() {
        #if DEBUG
        if Demo.on {
            store = Demo.store()
            groupID = Box.base
            reload()
            return
        }
        #endif
        let box = Box.find()
        groupID = box?.id
        store = LibraryStore(root: box?.url ?? URL.applicationSupportDirectory.appendingPathComponent("Box"), writer: .app)
        reload()
    }

    func reload() {
        do { items = try store.items() } catch { alert = "보관함 파일을 읽지 못했어요. \(error.localizedDescription)" }
        tags = store.topTags(items, count: 12)
        settings = store.settings
        keyboard = store.keyboardStatus
        let id = (Bundle.main.bundleIdentifier ?? "") + ".keyboard"
        keyboardAdded = (UserDefaults.standard.array(forKey: "AppleKeyboards") as? [String])?.contains(id) ?? false
        #if DEBUG
        if Demo.on { keyboardAdded = Demo.screen != "setup" }
        #endif
    }

    /// 가져온 움짤 번호와, 못 가져온 까닭
    func add(_ files: [Data?]) async -> (added: [String], failed: [String]) {
        let store = store
        let r = await Task.detached(priority: .userInitiated) {
            var added: [String] = [], failed: [String] = []
            for f in files {
                do {
                    guard let f else { throw ImportError.broken }
                    added.append(try store.add(f).id)
                } catch { failed.append(error.localizedDescription) }
            }
            return (added, failed)
        }.value
        reload()
        return r
    }

    func setTags(_ id: String, _ tags: [String]) { attempt { try store.setTags(id, tags) } }
    func remove(_ id: String) { attempt { try store.remove(id) } }
    func saveKey(_ k: String) {
        var s = settings
        s.klipyKey = k.trimmingCharacters(in: .whitespacesAndNewlines)
        attempt { try store.save(s) }
    }

    private func attempt(_ work: () throws -> Void) {
        do { try work() } catch { alert = "저장하지 못했어요. \(error.localizedDescription)" }
        reload()
    }
}

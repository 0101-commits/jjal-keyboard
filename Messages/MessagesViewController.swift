import JjalCore
import Messages
import SwiftUI
import UIKit

final class MessagesViewController: MSMessagesAppViewController {
    private var browse: Browse!

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        Self.emptyTemp()
        let store = Box.find().map { LibraryStore(root: $0.url, writer: .messages) }
        browse = Browse(store: store, doneText: "삽입됨", send: { [weak self] _, data in
            await self?.insert(data) ?? false
        })
        let host = UIHostingController(rootView: MessagesScreen(browse: browse) { [weak self] in
            self?.requestPresentationStyle(.expanded)
        })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    override func willBecomeActive(with conversation: MSConversation) {
        super.willBecomeActive(with: conversation)
        browse.reload()
    }

    private static let temp = FileManager.default.temporaryDirectory.appendingPathComponent("send")
    private static func emptyTemp() { try? FileManager.default.removeItem(at: temp) }

    /// 입력창에 넣기만 한다. 전송은 사용자가 누른다.
    private func insert(_ data: Data) async -> Bool {
        guard let talk = activeConversation else { return false }
        let folder = Self.temp.appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("jjal.gif")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
            try await talk.insertAttachment(file, withAlternateFilename: nil)
        } catch { return false }
        // 메시지 앱이 파일을 다 읽은 뒤 지운다. 남은 것은 다음에 열 때 지운다.
        Task { try? await Task.sleep(for: .seconds(30)); try? FileManager.default.removeItem(at: folder) }
        if presentationStyle == .expanded { requestPresentationStyle(.compact) }
        return true
    }
}

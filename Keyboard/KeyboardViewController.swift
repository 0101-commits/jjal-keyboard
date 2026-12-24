import JjalCore
import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private let store = Box.find().map { LibraryStore(root: $0.url, writer: .keyboard) }
    private var browse: Browse!
    private var typing: Typing!
    private var host: UIHostingController<KeyboardScreen>!

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        browse = Browse(store: store, doneText: "복사됨", doneNotice: "입력창을 길게 눌러 붙여넣기", send: { _, data in
            // 멈춘 사진으로 붙지 않도록 GIF 하나만 넣는다.
            UIPasteboard.general.setData(data, forPasteboardType: Gif.type)
            return UIPasteboard.general.contains(pasteboardTypes: [Gif.type])
        })
        typing = Typing(browse: browse,
                        insert: { [weak self] in self?.textDocumentProxy.insertText($0) },
                        delete: { [weak self] in self?.textDocumentProxy.deleteBackward() })
        host = UIHostingController(rootView: screen(globe: true))
        host.safeAreaRegions = []
        host.view.backgroundColor = UIColor(Theme.board)
        addChild(host)
        view.addSubview(host.view)
        host.didMove(toParent: self)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        let height = view.heightAnchor.constraint(equalToConstant: KeyboardScreen.height)
        height.priority = .init(999)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor), host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor), host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            height,
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        typing.hostMoved()
        browse.reload(canSend: hasFullAccess)
        host.rootView = screen(globe: needsInputModeSwitchKey)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard hasFullAccess else { return }
        // 움짤이 재생되기 시작한 뒤의 메모리를 적어 본체 앱의 상태 점검에 보인다.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.store?.save(KeyboardStatus(time: Date(), memoryMB: memoryMB()))
        }
    }

    /// 사용자가 커서를 옮기면 조합을 끝낸다. 내가 방금 넣은 글자 때문에 온 알림은 넘긴다.
    override func selectionDidChange(_ textInput: UITextInput?) { checkCursor() }
    override func textDidChange(_ textInput: UITextInput?) { checkCursor() }

    private func checkCursor() {
        guard let typing, !typing.composing.isEmpty, Date().timeIntervalSince(typing.lastEdit) > 0.4 else { return }
        if textDocumentProxy.documentContextBeforeInput?.hasSuffix(typing.composing) != true { typing.hostMoved() }
    }

    private func screen(globe: Bool) -> KeyboardScreen {
        KeyboardScreen(browse: browse, typing: typing, globe: globe ? AnyView(GlobeKey(controller: self)) : nil)
    }
}

private struct GlobeKey: UIViewRepresentable {
    weak var controller: UIInputViewController?

    func makeUIView(context: Context) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: "globe"), for: .normal)
        b.tintColor = UIColor(Theme.ink)
        b.backgroundColor = UIColor(Theme.dark)
        b.layer.cornerRadius = 6
        b.accessibilityLabel = "다음 키보드"
        if let controller {
            b.addTarget(controller, action: #selector(UIInputViewController.handleInputModeList(from:with:)), for: .allTouchEvents)
        }
        return b
    }
    func updateUIView(_ v: UIButton, context: Context) {}
    func sizeThatFits(_ p: ProposedViewSize, uiView: UIButton, context: Context) -> CGSize? {
        CGSize(width: p.width ?? 44, height: p.height ?? 42)
    }
}

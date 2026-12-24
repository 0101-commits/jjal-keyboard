import ImageIO
import JjalCore
import SwiftUI
import UIKit

/// 움짤 재생. 장면을 모두 펼치지 않고 한 장면씩 풀어 키보드의 작은 메모리 안에서 돈다.
/// 화면에서 사라지면 멈추고, 다시 보이면 이어 돈다.
final class GifPlayerView: UIImageView {
    private var data: Data?
    private var source: URL?
    private var turn = 0
    private var loading: Task<Void, Never>?

    func play(_ url: URL?) {
        guard url != source else { return }
        source = url
        loading?.cancel()
        stop()
        data = nil
        image = nil
        guard let url else { return }
        loading = Task { [weak self] in
            let got: Data?
            if url.isFileURL {
                got = try? Data(contentsOf: url, options: .mappedIfSafe)
            } else {
                got = try? await Klipy.session.data(from: url).0
            }
            guard let self, !Task.isCancelled, self.source == url else { return }
            self.data = got
            self.start()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stop() } else { start() }
    }

    private func stop() { turn += 1 }

    private func start() {
        guard let data, window != nil else { return }
        turn += 1
        let mine = turn
        let options = [kCGImageAnimationLoopCount: kCFNumberPositiveInfinity as CFNumber] as CFDictionary
        CGAnimateImageDataWithBlock(data as CFData, options) { [weak self] _, frame, end in
            guard let self, self.turn == mine else { end.pointee = true; return }
            self.image = UIImage(cgImage: frame)
        }
    }
}

struct GifPlayer: UIViewRepresentable {
    let url: URL
    var mode: UIView.ContentMode = .scaleAspectFill
    func makeUIView(context: Context) -> GifPlayerView {
        let v = GifPlayerView()
        v.clipsToBounds = true
        v.contentMode = mode
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        v.setContentHuggingPriority(.defaultLow, for: .vertical)
        return v
    }
    func updateUIView(_ v: GifPlayerView, context: Context) { v.play(url) }
    static func dismantleUIView(_ v: GifPlayerView, coordinator: ()) { v.play(nil) }
}

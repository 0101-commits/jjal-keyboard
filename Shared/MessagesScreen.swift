import SwiftUI

/// iMessage 화면. 움짤을 누르면 입력창에 들어간다.
struct MessagesScreen: View {
    @ObservedObject var browse: Browse
    /// 글자를 치려면 화면을 펼쳐야 한다(iMessage 규칙).
    var expand: () -> Void = {}
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.sub)
                TextField(browse.placeholder, text: $text)
                    .focused($focused).submitLabel(.search).autocorrectionDisabled()
                    .onSubmit { browse.runSearch() }
                if !text.isEmpty {
                    Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dark).frame(width: 30, height: 38) }
                        .accessibilityLabel("검색어 지우기")
                }
            }
            .font(.system(size: 15)).padding(.leading, 10).padding(.trailing, 4).frame(height: 38)
            .background(.white, in: RoundedRectangle(cornerRadius: 10))
            ChipRow(tags: browse.tags, picked: browse.query) { t in
                browse.pickTag(t)
                text = browse.query
                focused = false
            }
            if let n = browse.notice {
                Text(n).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.blue).frame(maxWidth: .infinity, alignment: .leading)
            }
            GifGrid(model: browse, cellHeight: 92)
        }
        .padding(10)
        .background(Theme.board.ignoresSafeArea())
        .environment(\.colorScheme, .light)
        .onChange(of: text) { _, t in browse.setQuery(t) }
        .onChange(of: focused) { _, on in if on { expand() } }
    }
}

import JjalCore
import Photos
import SwiftUI

struct DetailView: View {
    @EnvironmentObject var lib: Library
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var tags: [String] = []
    @State private var note: String?
    @State private var asking = false

    private var item: LibraryItem? { lib.items.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    GifPlayer(url: lib.store.original(id), mode: .scaleAspectFit).frame(height: 230).listRowInsets(.init())
                } footer: {
                    if let i = item { Text("가로 \(i.width), 세로 \(i.height), \(ByteCountFormatter.string(fromByteCount: Int64(i.bytes), countStyle: .file))") }
                }
                TagEditor(tags: $tags, suggestions: lib.tags)
                Section {
                    Button("복사", systemImage: "doc.on.doc") {
                        guard let d = try? Data(contentsOf: lib.store.original(id)) else { note = "움짤을 읽지 못했어요"; return }
                        UIPasteboard.general.setData(d, forPasteboardType: Gif.type)
                        lib.store.recordUse(item: id)
                        note = "복사했어요"
                    }
                    ShareLink(item: lib.store.original(id)) { Label("공유", systemImage: "square.and.arrow.up") }
                    Button("사진 앱에 저장", systemImage: "square.and.arrow.down") { Task { await savePhoto() } }
                } header: { Text("보내기") } footer: {
                    Text(note ?? "카카오톡에 붙여넣은 움짤이 멈춰 있으면 공유나 사진 앱에 저장으로 보내 보세요")
                }
                Section { Button("보관함에서 지우기", role: .destructive) { asking = true } }
            }
            .navigationTitle("움짤").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } } }
            .onAppear { tags = item?.tags ?? [] }
            .onChange(of: tags) { _, t in if t != item?.tags { lib.setTags(id, t) } }
            .confirmationDialog("이 움짤을 지울까요?", isPresented: $asking, titleVisibility: .visible) {
                Button("지우기", role: .destructive) { lib.remove(id); dismiss() }
            } message: { Text("보관함에서만 지워지고 사진 앱의 원본은 그대로 남아요") }
        }
    }

    private func savePhoto() async {
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else {
            note = "설정에서 사진 추가를 허용해 주세요"
            return
        }
        let url = lib.store.original(id)
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: url, options: nil)
            }
            note = "사진 앱에 저장했어요"
        } catch { note = "저장하지 못했어요. \(error.localizedDescription)" }
    }
}

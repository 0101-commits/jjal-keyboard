import JjalCore
import PhotosUI
import SwiftUI

struct HomeView: View {
    @EnvironmentObject var lib: Library
    @Environment(\.scenePhase) private var phase
    @State private var query = ""
    @State private var picking = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var fresh: Fresh?
    @State private var opened: StoredGif?
    @State private var settings = false

    struct Fresh: Identifiable { let id = UUID(); let ids: [String]; let failed: [String] }

    private var shown: [StoredGif] { LibraryStore.filter(lib.items, query) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    status
                    if lib.items.isEmpty { empty } else { grid }
                }
                .padding(16)
            }
            .background(Color.white)
            .navigationTitle("내 보관함")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { settings = true } label: { Image(systemName: "gearshape") }.accessibilityLabel("설정")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { picking = true } label: { Text("움짤 가져오기").fontWeight(.bold) }.disabled(importing)
                }
            }
            .searchable(text: $query, prompt: "태그로 찾기")
            .photosPicker(isPresented: $picking, selection: $picked, maxSelectionCount: 30, matching: .images, preferredItemEncoding: .current)
            .onChange(of: picked) { _, p in if !p.isEmpty { load(p) } }
            .onChange(of: phase) { _, p in if p == .active { lib.reload() } }
            .sheet(item: $fresh) { f in FreshView(fresh: f) }
            .sheet(item: $opened) { i in DetailView(id: i.id) }
            .sheet(isPresented: $settings, onDismiss: lib.reload) { SettingsView() }
            .overlay { if importing { ProgressView("가져오는 중").padding(24).background(.white, in: RoundedRectangle(cornerRadius: 14)).shadow(radius: 12) } }
            .alert("알림", isPresented: .init(get: { lib.alert != nil }, set: { if !$0 { lib.alert = nil } })) {
                Button("확인") {}
            } message: { Text(lib.alert ?? "") }
            #if DEBUG
            .onAppear {
                switch Demo.screen {
                case "detail": opened = lib.items.first
                case "settings", "setup": settings = true
                case "fresh": fresh = Fresh(ids: lib.items.prefix(3).map(\.id), failed: [ImportError.still.localizedDescription])
                default: break
                }
            }
            #endif
        }
    }

    private func load(_ p: [PhotosPickerItem]) {
        picked = []
        importing = true
        Task {
            var added: [String] = [], failed: [String] = []
            // 큰 움짤이 한꺼번에 메모리에 올라오지 않게 하나씩 가져온다.
            for i in p {
                let data = try? await i.loadTransferable(type: Data.self)
                let r = await lib.add([data])
                added += r.added
                failed += r.failed
            }
            importing = false
            fresh = Fresh(ids: added, failed: failed)
        }
    }

    // MARK: 부분

    @ViewBuilder private var status: some View {
        if lib.groupID == nil {
            card("exclamationmark.triangle.fill", "키보드와 보관함을 나눠 쓰지 못하고 있어요", "앱을 다시 설치해 주세요. 자세한 상태는 설정에 있어요")
        } else if !lib.keyboardAdded {
            card("keyboard", "키보드를 아직 추가하지 않았어요", "누르면 추가하는 방법이 나와요")
        } else if lib.keyboard == nil {
            card("lock.open", "전체 접근이 켜졌는지 아직 몰라요", "키보드를 한 번 열면 여기에 표시돼요")
        } else {
            card("checkmark.circle.fill", "키보드 사용 준비 완료", "전체 접근 켜짐")
        }
    }

    private func card(_ icon: String, _ title: String, _ sub: String) -> some View {
        Button { settings = true } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 20)).foregroundStyle(Theme.blue).frame(width: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.bold()).foregroundStyle(Theme.ink)
                    Text(sub).font(.footnote).foregroundStyle(Theme.sub)
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .padding(14).background(Color(red: 0.945, green: 0.961, blue: 0.984), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Text("아직 움짤이 없어요").font(.title3.bold()).foregroundStyle(Theme.ink)
            Text("사진 앱에 모아 둔 움짤을 가져와 태그를 달면\n키보드에서 바로 찾을 수 있어요")
                .font(.subheadline).foregroundStyle(Theme.sub).multilineTextAlignment(.center)
            Button("움짤 가져오기") { picking = true }.buttonStyle(.borderedProminent).padding(.top, 6)
        }
        .padding(.top, 70)
    }

    private var grid: some View {
        LazyVGrid(columns: [.init(.flexible(), spacing: 10), .init(.flexible())], spacing: 10) {
            ForEach(shown) { i in
                Button { opened = i } label: { cell(i) }.buttonStyle(.plain)
                    .accessibilityLabel(i.tags.isEmpty ? "태그 없는 움짤" : i.tags.joined(separator: ", "))
            }
        }
        .overlay(alignment: .top) {
            if shown.isEmpty { Text("「\(query)」 태그가 달린 움짤이 없어요").font(.subheadline).foregroundStyle(Theme.sub).padding(.top, 40) }
        }
    }

    private func cell(_ i: StoredGif) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GifPlayer(url: lib.store.preview(i.id)).frame(height: 110).clipShape(RoundedRectangle(cornerRadius: 9)).allowsHitTesting(false)
            Text(i.tags.isEmpty ? "+ 태그" : i.tags.joined(separator: ", "))
                .font(.footnote.weight(.semibold)).lineLimit(1).foregroundStyle(i.tags.isEmpty ? Theme.blue : Theme.ink)
                .padding(.horizontal, 3)
        }
        .padding(7)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
        .contentShape(Rectangle())
    }
}

/// 방금 가져온 움짤에 한 번에 태그 달기
struct FreshView: View {
    @EnvironmentObject var lib: Library
    @Environment(\.dismiss) private var dismiss
    let fresh: HomeView.Fresh
    @State private var tags: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                if !fresh.ids.isEmpty {
                    Section("움짤 \(fresh.ids.count)개를 가져왔어요") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(fresh.ids, id: \.self) { id in
                                    GifPlayer(url: lib.store.preview(id)).frame(width: 90, height: 76).clipShape(RoundedRectangle(cornerRadius: 9))
                                }
                            }
                        }
                    }
                    TagEditor(tags: $tags, suggestions: lib.tags)
                }
                if !fresh.failed.isEmpty {
                    Section("\(fresh.failed.count)개는 가져오지 않았어요") {
                        ForEach(Array(Set(fresh.failed)).sorted(), id: \.self) { Text($0).foregroundStyle(Theme.sub) }
                    }
                }
            }
            .navigationTitle("태그 달기").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") {
                        if !tags.isEmpty { fresh.ids.forEach { lib.setTags($0, tags) } }
                        dismiss()
                    }
                }
            }
        }
    }
}

struct TagEditor: View {
    @Binding var tags: [String]
    let suggestions: [String]
    @State private var text = ""

    var body: some View {
        Section("태그") {
            ForEach(tags, id: \.self) { t in
                HStack {
                    Text(t)
                    Spacer()
                    Button { tags.removeAll { $0 == t } } label: { Image(systemName: "minus.circle").foregroundStyle(Theme.sub).frame(width: 44, height: 30) }
                        .buttonStyle(.plain).accessibilityLabel("\(t) 태그 빼기")
                }
            }
            HStack {
                TextField("새 태그", text: $text).onSubmit(add).submitLabel(.done).autocorrectionDisabled()
                Button("추가", action: add).disabled(LibraryStore.clean([text]).isEmpty)
            }
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { t in SuggestedTag(text: t, on: tags.contains(t)) { toggle(t) } }
                    }
                }
            }
        }
    }

    private func add() {
        tags = LibraryStore.clean(tags + text.components(separatedBy: ","))
        text = ""
    }

    private func toggle(_ t: String) {
        if tags.contains(t) { tags.removeAll { $0 == t } } else { tags.append(t) }
    }
}

/// 제안 태그. 붙이기 전에는 앞에 「+」, 붙이면 「+」가 사라지고 색이 채워진다.
struct SuggestedTag: View {
    let text: String
    let on: Bool
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(on ? text : "+ \(text)").font(.system(size: 14, weight: .medium)).lineLimit(1)
                .padding(.horizontal, 12).frame(height: 30)
                .foregroundStyle(on ? .white : Theme.blue)
                .background(on ? Theme.blue : .clear, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.blue.opacity(on ? 0 : 0.35)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("suggested-\(text)")
        .accessibilityLabel(text)
        .accessibilityHint(on ? "태그 빼기" : "태그 붙이기")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

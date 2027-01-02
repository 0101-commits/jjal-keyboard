import JjalCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var lib: Library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var key = ""
    @State private var trial = ""
    @State private var checking = false
    @State private var keyNote: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("키보드 켜기") {
                    step(1, "아래 「설정 열기」 누르기")
                    step(2, "「키보드」 누르기")
                    step(3, "「움짤 키보드」와 「전체 접근 허용」 켜기")
                    Button("설정 열기") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
                }
                Section {
                    TextField("여기를 누르고 지구본 버튼으로 바꾸기", text: $trial, axis: .vertical).accessibilityIdentifier("trial")
                } header: { Text("키보드 써 보기") }
                Section {
                    SecureField("KLIPY 키", text: $key).textContentType(.oneTimeCode).autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button(checking ? "확인하는 중" : "저장하고 확인") { saveKey() }.disabled(checking || key == lib.settings.klipyKey)
                    Link("KLIPY에서 키 받기", destination: URL(string: "https://partner.klipy.com")!)
                } header: { Text("움짤 검색") } footer: {
                    Text(keyNote ?? "키가 없으면 내 보관함만 찾아요. 키를 넣으면 검색어를 KLIPY로 보내 결과를 함께 보여 줘요. 키는 이 아이폰에만 저장돼요")
                }
                Section("상태 점검") {
                    row("키보드 추가", lib.keyboardAdded ? "됨" : "안 됨")
                    row("공용 저장소", lib.groupID == nil ? "열리지 않음" : "열림")
                    row("전체 접근", lib.keyboard == nil ? "키보드를 열면 확인됨" : "켜짐")
                    if let k = lib.keyboard {
                        row("키보드를 마지막으로 연 때", k.time.formatted(date: .numeric, time: .shortened))
                        row("키보드가 쓴 메모리", String(format: "%.0fMB", k.memoryMB))
                    }
                    row("보관함", "움짤 \(lib.items.count)개")
                    if let g = lib.groupID { Text(g).font(.caption.monospaced()).foregroundStyle(Theme.sub).textSelection(.enabled) }
                    row("앱 버전", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                }
            }
            .navigationTitle("설정").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("닫기") { dismiss() } } }
            .onAppear { lib.reload(); key = lib.settings.klipyKey }
        }
    }

    private func step(_ n: Int, _ t: String) -> some View {
        Label { Text(t) } icon: { Image(systemName: "\(n).circle.fill").foregroundStyle(Theme.blue) }
    }

    private func row(_ a: String, _ b: String) -> some View { LabeledContent(a, value: b) }

    private func saveKey() {
        lib.saveKey(key)
        key = lib.settings.klipyKey
        guard !key.isEmpty else { keyNote = "키를 지웠어요. 내 보관함만 찾아요"; return }
        checking = true
        Task {
            do {
                _ = try await Klipy(key: key).search("퇴근")
                keyNote = "키를 확인했어요. 키보드에서 검색할 수 있어요"
            } catch { keyNote = "저장은 했지만 확인하지 못했어요. \(error.localizedDescription)" }
            checking = false
        }
    }
}

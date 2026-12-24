import SwiftUI
import UIKit

enum Theme {
    static let blue = Color(red: 0.122, green: 0.400, blue: 0.898)
    static let ink = Color(red: 0.078, green: 0.125, blue: 0.227)
    static let sub = Color(red: 0.373, green: 0.424, blue: 0.518)
    static let board = Color(red: 0.902, green: 0.925, blue: 0.961)
    static let dark = Color(red: 0.796, green: 0.839, blue: 0.902)
    static let soft = Color(red: 0.863, green: 0.910, blue: 0.992)
    static let line = Color(red: 0.827, green: 0.863, blue: 0.914)
}

/// 태그 버튼
struct Chip: View {
    let text: String
    var on = false
    let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            Text(text).font(.system(size: 14, weight: on ? .bold : .medium)).lineLimit(1)
                .padding(.horizontal, 12).frame(height: 30)
                .foregroundStyle(on ? .white : Theme.ink)
                .background(on ? Theme.blue : .white, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct ChipRow: View {
    let tags: [String]
    let picked: String
    let tap: (String) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) { ForEach(tags, id: \.self) { t in Chip(text: t, on: t == picked) { tap(t) } } }
        }
        .frame(height: 30)
    }
}

func memoryMB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let ok = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
}

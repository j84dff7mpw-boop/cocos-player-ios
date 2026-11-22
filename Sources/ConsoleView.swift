import SwiftUI

struct ConsoleView: View {
    @ObservedObject var model: ConsoleModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Group {
                if model.entries.isEmpty {
                    Text("暂无日志")
                        .foregroundColor(.secondary)
                } else {
                    ScrollViewReader { proxy in
                        List(model.entries) { entry in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.text)
                                    .font(.footnote)
                                    .foregroundColor(color(for: entry.level))
                                Text(entry.time, style: .time)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .listStyle(.plain)
                        .onChange(of: model.entries.count) { _ in
                            if let last = model.entries.last {
                                proxy.scrollTo(last.id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("控制台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("清空") {
                        model.clear()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func color(for level: String) -> Color {
        switch level {
        case "error":
            return .red
        case "warn":
            return .orange
        default:
            return .primary
        }
    }
}

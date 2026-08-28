import SwiftUI

struct HistoryView: View {
    let items: [Calculation]
    let select: (Calculation) -> Void
    var body: some View {
        NavigationStack {
            List(items) { item in
                Button { select(item) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.expression).foregroundStyle(.secondary)
                        Text("= \(item.result)").font(.title3.weight(.semibold)).foregroundStyle(.primary)
                    }
                }
            }
            .overlay { if items.isEmpty { ContentUnavailableView("暂无计算历史", systemImage: "clock") } }
            .navigationTitle("计算历史")
        }
    }
}

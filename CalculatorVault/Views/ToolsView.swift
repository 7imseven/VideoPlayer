import SwiftUI

struct ToolsView: View {
    private let tools: [(String, String, String, Color)] = [
        ("单位换算", "长度、重量、温度", "ruler", .orange),
        ("日期计算", "日期差与倒计时", "calendar", .blue),
        ("折扣税费", "折扣、小费、税率", "percent", .green),
        ("分期计算", "月供与总利息", "chart.line.uptrend.xyaxis", .purple),
        ("进制转换", "二、八、十六进制", "number", .pink),
        ("常用公式", "保存你的公式", "bookmark", .teal)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("实用工具")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("日常计算，随手完成")
                        .foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    ForEach(tools, id: \.0) { tool in
                        VStack(alignment: .leading, spacing: 16) {
                            Image(systemName: tool.2).font(.title2.weight(.semibold)).foregroundStyle(tool.3)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(tool.0).font(.headline)
                                Text(tool.1).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                        .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                }
            }
            .padding(24)
        }
    }
}

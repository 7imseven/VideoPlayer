import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            Section("显示") {
                LabeledContent("应用名称", value: "多算")
                LabeledContent("版本", value: "1.0")
            }
            Section("说明") {
                Text("一款离线可用的计算与换算工具。")
            }
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("设置")
    }
}

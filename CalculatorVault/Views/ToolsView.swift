import SwiftUI

struct ToolsView: View {
    private let tools: [Tool] = [.converter, .date, .discount, .loan, .base, .bmi]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 7) { Text("实用工具").font(.system(size: 30, weight: .bold, design: .rounded)); Text("日常计算，随手完成").foregroundStyle(.secondary) }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                        ForEach(tools) { tool in
                            NavigationLink(value: tool) {
                                VStack(alignment: .leading, spacing: 16) {
                                    Image(systemName: tool.icon).font(.title2.weight(.semibold)).foregroundStyle(tool.color)
                                    VStack(alignment: .leading, spacing: 4) { Text(tool.title).font(.headline).foregroundStyle(.primary); Text(tool.subtitle).font(.caption).foregroundStyle(.secondary) }
                                }.frame(maxWidth: .infinity, alignment: .leading).padding(18).background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            }
                        }
                    }
                }.padding(24)
            }.navigationDestination(for: Tool.self) { ToolDetail(tool: $0) }
        }
    }
}

private enum Tool: String, CaseIterable, Identifiable, Hashable {
    case converter, date, discount, loan, base, bmi
    var id: String { rawValue }
    var title: String { ["converter":"单位换算", "date":"日期计算", "discount":"折扣税费", "loan":"分期计算", "base":"进制转换", "bmi":"BMI 计算"][rawValue]! }
    var subtitle: String { ["converter":"长度、重量、温度", "date":"日期差与倒计时", "discount":"折扣、小费、税率", "loan":"月供与总利息", "base":"二、八、十六进制", "bmi":"身高体重指数"][rawValue]! }
    var icon: String { ["converter":"ruler", "date":"calendar", "discount":"percent", "loan":"chart.line.uptrend.xyaxis", "base":"number", "bmi":"figure.stand"][rawValue]! }
    var color: Color { switch self { case .converter: return .orange; case .date: return .blue; case .discount: return .green; case .loan: return .purple; case .base: return .pink; case .bmi: return .teal } }
}

private struct ToolDetail: View {
    let tool: Tool
    var body: some View {
        Group { switch tool { case .converter: UnitConverter(); case .date: DateCalculator(); case .discount: DiscountCalculator(); case .loan: LoanCalculator(); case .base: BaseCalculator(); case .bmi: BMICalculator() } }
            .navigationTitle(tool.title).navigationBarTitleDisplayMode(.inline)
    }
}

private struct UnitConverter: View {
    enum Mode: String, CaseIterable, Identifiable { case length = "长度（米）", weight = "重量（千克）", temperature = "温度（摄氏）"; var id: String { rawValue } }
    @State private var mode: Mode = .length; @State private var input = "1"; @State private var target = "厘米"
    private var options: [String] { switch mode { case .length: return ["米", "厘米", "公里", "英尺"]; case .weight: return ["千克", "克", "磅"]; case .temperature: return ["摄氏", "华氏", "开尔文"] } }
    private var result: String { guard let source = Double(input) else { return "—" }; let converted: Double; switch mode { case .length: converted = ["米":source, "厘米":source*100, "公里":source/1000, "英尺":source*3.28084][target]!; case .weight: converted = ["千克":source, "克":source*1000, "磅":source*2.20462][target]!; case .temperature: converted = ["摄氏":source, "华氏":source*9/5+32, "开尔文":source+273.15][target]! }; return CalculatorEngine.format(converted) }
    var body: some View { Form { Picker("类别", selection: $mode) { ForEach(Mode.allCases) { Text($0.rawValue).tag($0) } }.onChange(of: mode) { _, _ in target = options[0] }; TextField("数值", text: $input).keyboardType(.decimalPad); Picker("转换为", selection: $target) { ForEach(options, id: \.self) { Text($0) } }; LabeledContent("结果", value: "\(result) \(target)") } }
}

private struct DateCalculator: View { @State private var start = Date(); @State private var end = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date(); private var days: Int { Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: start), to: Calendar.current.startOfDay(for: end)).day ?? 0 }; var body: some View { Form { DatePicker("开始日期", selection: $start, displayedComponents: .date); DatePicker("结束日期", selection: $end, displayedComponents: .date); LabeledContent("相差天数", value: "\(abs(days)) 天") } } }

private struct DiscountCalculator: View { @State private var price = "100"; @State private var discount = "20"; @State private var tax = "0"; private var total: Double { (Double(price) ?? 0) * (1-(Double(discount) ?? 0)/100) * (1+(Double(tax) ?? 0)/100) }; var body: some View { Form { TextField("原价", text: $price).keyboardType(.decimalPad); TextField("折扣（%）", text: $discount).keyboardType(.decimalPad); TextField("税率（%）", text: $tax).keyboardType(.decimalPad); LabeledContent("应付金额", value: CalculatorEngine.format(total)) } } }

private struct LoanCalculator: View { @State private var amount = "100000"; @State private var rate = "3.5"; @State private var months = "120"; private var monthly: Double { let p=Double(amount) ?? 0, n=Double(months) ?? 0, r=(Double(rate) ?? 0)/1200; guard n>0 else{return 0}; return r==0 ? p/n : p*r*pow(1+r,n)/(pow(1+r,n)-1) }; var body: some View { Form { TextField("贷款金额", text: $amount).keyboardType(.decimalPad); TextField("年利率（%）", text: $rate).keyboardType(.decimalPad); TextField("期数（月）", text: $months).keyboardType(.numberPad); LabeledContent("每月还款", value: CalculatorEngine.format(monthly)); LabeledContent("还款总额", value: CalculatorEngine.format(monthly*(Double(months) ?? 0))) } } }

private struct BaseCalculator: View { @State private var input="255"; private var number: Int? { Int(input) }; var body: some View { Form { TextField("十进制整数", text: $input).keyboardType(.numberPad); LabeledContent("二进制", value: number.map{String($0,radix:2)} ?? "—"); LabeledContent("八进制", value: number.map{String($0,radix:8)} ?? "—"); LabeledContent("十六进制", value: number.map{String($0,radix:16).uppercased()} ?? "—") } } }

private struct BMICalculator: View { @State private var weight="60"; @State private var height="170"; private var bmi: Double { let h=(Double(height) ?? 0)/100; return h>0 ? (Double(weight) ?? 0)/(h*h) : 0 }; private var level: String { switch bmi { case 0..<18.5:return "偏瘦"; case 18.5..<24:return "正常"; case 24..<28:return "偏重"; default:return "肥胖" } }; var body: some View { Form { TextField("体重（kg）", text: $weight).keyboardType(.decimalPad); TextField("身高（cm）", text: $height).keyboardType(.decimalPad); LabeledContent("BMI", value: CalculatorEngine.format(bmi)); LabeledContent("参考", value: level) } } }

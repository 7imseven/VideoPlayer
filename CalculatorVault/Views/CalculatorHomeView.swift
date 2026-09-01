import SwiftUI

struct CalculatorHomeView: View {
    @State private var selectedTab: Tab = .calculator
    @State private var expression = ""
    @State private var result = "0"
    @State private var history: [Calculation] = []
    @State private var showHistory = false
    @State private var showVault = false
    @StateObject private var videoLibrary = VideoLibraryStore()
    @StateObject private var cgLibrary = CGLibraryStore()

    enum Tab: String, CaseIterable {
        case calculator = "计算"
        case tools = "工具"
        case settings = "设置"

        var icon: String {
            switch self {
            case .calculator: return "plus.forwardslash.minus"
            case .tools: return "square.grid.2x2"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.06, green: 0.08, blue: 0.13), Color(red: 0.12, green: 0.16, blue: 0.23)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                if selectedTab == .calculator {
                    calculator
                } else if selectedTab == .tools {
                    ToolsView()
                } else {
                    SettingsView()
                }

                bottomBar
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showHistory) {
            HistoryView(items: history) { item in
                expression = item.expression
                result = item.result
                showHistory = false
            }
            .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $showVault) { PrivateLibraryView(videoLibrary: videoLibrary, cgLibrary: cgLibrary) }
    }

    private var calculator: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("多算")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("CALCULATOR & TOOLS")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .tracking(1.2)
                }
                Spacer()
                Button { showHistory = true } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.10), in: Circle())
                }
                .accessibilityLabel("计算历史")
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)

            Spacer(minLength: 18)

            VStack(alignment: .trailing, spacing: 10) {
                Text(expression.isEmpty ? "0" : expression)
                    .font(.system(size: 30, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.66))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(result)
                    .font(.system(size: 58, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 28)
            .padding(.bottom, 26)

            keypad
                .padding(.horizontal, 20)
        }
    }

    private var keypad: some View {
        VStack(spacing: 12) {
            keyRow([("AC", .utility), ("±", .utility), ("%", .utility), ("÷", .accent)])
            keyRow([("7", .number), ("8", .number), ("9", .number), ("×", .accent)])
            keyRow([("4", .number), ("5", .number), ("6", .number), ("−", .accent)])
            keyRow([("1", .number), ("2", .number), ("3", .number), ("+", .accent)])
            keyRow([("0", .number), (".", .number), ("⌫", .utility), ("=", .success)])
        }
    }

    private func keyRow(_ keys: [(String, KeyStyle)]) -> some View {
        HStack(spacing: 12) {
            ForEach(keys, id: \.0) { key, style in
                Button { tap(key) } label: {
                    Text(key)
                        .font(.system(size: key == "⌫" ? 22 : 24, weight: .semibold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 62)
                        .foregroundStyle(style.textColor)
                        .background(style.background, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                }
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button { selectedTab = tab } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.icon).font(.system(size: 18, weight: .medium))
                        Text(tab.rawValue).font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(selectedTab == tab ? Color.cyan : Color.white.opacity(0.48))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
            }
        }
        .background(.black.opacity(0.22))
        .padding(.top, 10)
    }

    private func tap(_ key: String) {
        switch key {
        case "AC": expression = ""; result = "0"
        case "⌫":
            guard !expression.isEmpty else { return }
            expression.removeLast()
            refreshResult()
        case "±":
            guard !expression.isEmpty else { return }
            expression = expression.hasPrefix("-") ? String(expression.dropFirst()) : "-" + expression
            refreshResult()
        case "=":
            guard let finalValue = CalculatorEngine.evaluate(expression), !expression.isEmpty else { result = "错误"; return }
            let finalResult = CalculatorEngine.format(finalValue)
            history.insert(Calculation(expression: expression, result: finalResult), at: 0)
            result = finalResult
            expression = finalResult
        default:
            expression += key == "−" ? "-" : key
            if expression == "777+++" {
                expression = ""
                result = "0"
                showVault = true
                return
            }
            refreshResult()
        }
    }

    private func refreshResult() {
        if expression.isEmpty { result = "0" }
        else if let value = CalculatorEngine.evaluate(expression) { result = CalculatorEngine.format(value) }
    }
}

private enum KeyStyle {
    case number, utility, accent, success
    var background: Color { switch self { case .number: return .white.opacity(0.11); case .utility: return .white.opacity(0.19); case .accent: return .cyan.opacity(0.70); case .success: return .mint.opacity(0.72) } }
    var textColor: Color { self == .utility ? .white.opacity(0.9) : .white }
}

struct Calculation: Identifiable, Hashable {
    let id = UUID()
    let expression: String
    let result: String
}

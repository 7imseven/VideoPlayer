import Foundation

enum CalculatorEngine {
    static func evaluate(_ expression: String) -> String {
        let normalized = expression
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "%", with: "/100")

        guard !normalized.isEmpty else { return "0" }
        let expression = NSExpression(format: normalized)
        guard let value = expression.expressionValue(with: nil, context: nil) as? NSNumber else { return "错误" }

        let number = value.doubleValue
        guard number.isFinite else { return "错误" }
        return number.rounded() == number ? String(format: "%.0f", number) : String(format: "%.8g", number)
    }
}

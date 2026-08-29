import Foundation

/// Parses keypad input without NSExpression, so incomplete input such as `12+` never crashes the app.
enum CalculatorEngine {
    static func evaluate(_ expression: String) -> Double? {
        let text = expression.replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "−", with: "-").replacingOccurrences(of: "%", with: "/100").replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return 0 }
        var parser = Parser(Array(text))
        guard let value = try? parser.parse(), value.isFinite else { return nil }
        return value
    }

    static func format(_ value: Double) -> String {
        value.rounded() == value ? String(format: "%.0f", value) : String(format: "%.8g", value)
    }

    private struct Parser {
        let characters: [Character]
        var index = 0
        init(_ characters: [Character]) { self.characters = characters }
        private var current: Character? { index < characters.count ? characters[index] : nil }

        mutating func parse() throws -> Double {
            let value = try expression()
            guard index == characters.count else { throw Error.invalid }
            return value
        }
        mutating private func expression() throws -> Double {
            var value = try term()
            while let symbol = current, symbol == "+" || symbol == "-" {
                index += 1
                let right = try term()
                value = symbol == "+" ? value + right : value - right
            }
            return value
        }
        mutating private func term() throws -> Double {
            var value = try factor()
            while let symbol = current, symbol == "*" || symbol == "/" {
                index += 1
                let right = try factor()
                guard symbol != "/" || right != 0 else { throw Error.invalid }
                value = symbol == "*" ? value * right : value / right
            }
            return value
        }
        mutating private func factor() throws -> Double {
            guard let symbol = current else { throw Error.incomplete }
            if symbol == "+" || symbol == "-" { index += 1; let value = try factor(); return symbol == "-" ? -value : value }
            if symbol == "(" {
                index += 1
                let value = try expression()
                guard let close = current else { throw Error.incomplete }
                guard close == ")" else { throw Error.invalid }
                index += 1
                return value
            }
            var number = ""
            var hasDecimal = false
            while let character = current, character.isNumber || character == "." {
                if character == "." { guard !hasDecimal else { throw Error.invalid }; hasDecimal = true }
                number.append(character); index += 1
            }
            guard !number.isEmpty, number != ".", let value = Double(number) else { throw Error.invalid }
            return value
        }
    }
    private enum Error: Swift.Error { case invalid, incomplete }
}

import SwiftUI

@main
struct CalculatorVaultApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            CalculatorHomeView()
        }
    }
}

import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationLock.mask
    }
}

enum OrientationLock {
    static var mask: UIInterfaceOrientationMask = .portrait

    static func set(_ orientation: UIInterfaceOrientationMask) {
        mask = orientation
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        if #available(iOS 16.0, *) {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: orientation)) { _ in }
        }
        UIViewController.attemptRotationToDeviceOrientation()
    }
}

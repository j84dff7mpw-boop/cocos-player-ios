import SwiftUI
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    /// 让系统方向能力跟随运行时锁定的方向
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationManager.shared.currentLock
    }
}

@main
struct CocosPlayerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            HomeView()
        }
    }
}
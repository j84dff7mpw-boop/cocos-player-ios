import UIKit

/// 屏幕方向锁定管理：支持强制横屏 / 竖屏 / 跟随设备
final class OrientationManager {
    static let shared = OrientationManager()

    private(set) var currentLock: UIInterfaceOrientationMask = .allButUpsideDown

    /// 设置方向锁；同时请求系统立即旋转到目标方向
    func set(_ mask: UIInterfaceOrientationMask) {
        currentLock = mask

        if #available(iOS 16.0, *) {
            guard let scene = activeScene() else { return }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
            scene.windows.first?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        } else {
            let target: UIInterfaceOrientation
            switch mask {
            case .portrait:
                target = .portrait
            case .landscape:
                // 以右侧横屏为基准；系统会按用户握持方向自动适配
                target = .landscapeRight
            default:
                target = .portrait
            }
            UIDevice.current.setValue(target.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }

    private func activeScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }
}
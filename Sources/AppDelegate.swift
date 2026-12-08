import UIKit

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.backgroundColor = Theme.current.base
        w.rootViewController = UIDevice.current.userInterfaceIdiom == .pad ? IPadRootViewController() : MainTabBarController()
        w.makeKeyAndVisible()
        window = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { CloudStore.shared.autoSync() }
        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) { PlayStats.shared.save() }
    func applicationWillTerminate(_ application: UIApplication) { PlayStats.shared.save() }
}

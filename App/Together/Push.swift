import UIKit
import UserNotifications

/// Asks for notifications and passes this iPhone's address on to the group.
@MainActor
enum Push {
    static func register() {
        guard !Demo.isOn, TogetherSetup.pushURL != nil else { return }
        Task {
            guard (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true else { return }
            UIApplication.shared.registerForRemoteNotifications()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        TogetherStore.shared.push = deviceToken.map { String(format: "%02x", $0) }.joined()
    }
}

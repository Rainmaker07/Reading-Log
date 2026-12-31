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

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Tapping one of the group's notifications opens Together, where it plays.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler done: @escaping () -> Void) {
        let isTogether = response.notification.request.content.userInfo["together"] != nil
        if isTogether { Task { @MainActor in TogetherStore.shared.openRequested = true } }
        done()
    }

    /// Shows them while the app is open too, and fetches what they are about.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        if notification.request.content.userInfo["together"] != nil { Task { @MainActor in await TogetherStore.shared.refresh() } }
        done([.banner, .list, .sound])
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        TogetherStore.shared.push = deviceToken.map { String(format: "%02x", $0) }.joined()
    }
}

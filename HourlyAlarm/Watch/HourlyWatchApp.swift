import SwiftUI
import WatchKit

@main
struct HourlyWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            WatchHomeView()
        }
    }
}

final class WatchDelegate: NSObject, WKApplicationDelegate {
    func applicationDidFinishLaunching() {
        Task { @MainActor in
            WatchSession.shared.start()
            WatchDelegate.scheduleRefresh()
        }
    }

    func applicationDidBecomeActive() {
        Task { @MainActor in
            WatchCharger.publish()
            WatchDelegate.scheduleRefresh()
        }
    }

    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        for task in backgroundTasks {
            guard let refresh = task as? WKApplicationRefreshBackgroundTask else {
                task.setTaskCompletedWithSnapshot(false)
                continue
            }
            let work = Task { @MainActor in
                WatchCharger.publish()
                WatchDelegate.scheduleRefresh()
            }
            Task {
                _ = await work.value
                refresh.setTaskCompletedWithSnapshot(false)
            }
        }
    }

    @MainActor
    static func scheduleRefresh() {
        let date = Date().addingTimeInterval(15 * 60)
        WKApplication.shared().scheduleBackgroundRefresh(withPreferredDate: date, userInfo: nil) { _ in }
    }
}

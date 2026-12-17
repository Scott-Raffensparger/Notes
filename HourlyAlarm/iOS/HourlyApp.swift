import SwiftUI

@main
struct HourlyApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        PhoneSession.shared.start()
        AlarmScheduler.shared.registerBackgroundTask()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .task(id: scenePhase) {
                    guard scenePhase == .active else { return }
                    await refreshFocusFromCurrent()
                    _ = await AlarmScheduler.shared.requestAuthorization()
                    await AlarmScheduler.shared.rescheduleHourly()
                }
        }
    }

    private func refreshFocusFromCurrent() async {
        guard let current = try? await HourlyFocusFilter.current else { return }
        await AlarmScheduler.shared.applyFocus(
            silence: current.silenceAlarms,
            ringOnStart: current.ringWhenFocusStarts,
            fromSystemEvent: false
        )
    }
}

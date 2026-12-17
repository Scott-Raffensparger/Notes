import Foundation
import WatchConnectivity

final class PhoneSession: NSObject, WCSessionDelegate {
    static let shared = PhoneSession()

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    @MainActor
    func pushStatus() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        let settings = SettingsStore.shared
        var payload: [String: Any] = [
            SyncKey.enabled: settings.enabled,
            SyncKey.interval: settings.intervalMinutes,
            SyncKey.snoozeMinutes: settings.snoozeMinutes,
        ]
        if let next = settings.nextFire {
            payload[SyncKey.nextFire] = next.timeIntervalSince1970
        } else {
            payload[SyncKey.nextFire] = 0
        }
        try? session.updateApplicationContext(payload)
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            PhoneSession.shared.pushStatus()
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let charging = applicationContext[SyncKey.watchCharging] as? Bool
        let enabled = applicationContext[SyncKey.enabled] as? Bool
        Task { @MainActor in
            await AlarmScheduler.shared.applyWatchUpdate(charging: charging, enabled: enabled)
        }
    }
}

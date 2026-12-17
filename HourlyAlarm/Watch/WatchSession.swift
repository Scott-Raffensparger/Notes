import Foundation
import Observation
import WatchConnectivity

@MainActor
@Observable
final class WatchSession: NSObject, WCSessionDelegate {
    static let shared = WatchSession()

    var enabled = true
    var charging = false
    var chargingKnown = false
    var nextFire: Date?
    var interval = 60
    var status = "Connecting to iPhone…"

    func start() {
        guard WCSession.isSupported() else {
            status = "This watch cannot reach an iPhone."
            return
        }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func setEnabled(_ value: Bool) {
        enabled = value
        sendSnapshot(includeEnabled: true)
    }

    func noteCharging(_ value: Bool) {
        let changed = !chargingKnown || charging != value
        charging = value
        chargingKnown = true
        status = value ? "On the charger." : "Off the charger."
        if changed {
            sendSnapshot(includeEnabled: false)
        }
    }

    private func sendSnapshot(includeEnabled: Bool) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        var payload: [String: Any] = [
            SyncKey.reportedAt: Date().timeIntervalSince1970,
        ]
        if includeEnabled {
            payload[SyncKey.enabled] = enabled
        }
        if chargingKnown {
            payload[SyncKey.watchCharging] = charging
        }
        try? WCSession.default.updateApplicationContext(payload)
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            if activationState == .activated {
                WatchSession.shared.status = "Connected."
                WatchSession.shared.sendSnapshot(includeEnabled: false)
            } else if let error {
                WatchSession.shared.status = error.localizedDescription
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let enabled = applicationContext[SyncKey.enabled] as? Bool
        let interval = applicationContext[SyncKey.interval] as? Int
        let next = applicationContext[SyncKey.nextFire] as? TimeInterval
        Task { @MainActor in
            if let enabled {
                WatchSession.shared.enabled = enabled
            }
            if let interval {
                WatchSession.shared.interval = interval
            }
            if let next, next > 0 {
                WatchSession.shared.nextFire = Date(timeIntervalSince1970: next)
            } else {
                WatchSession.shared.nextFire = nil
            }
        }
    }
}

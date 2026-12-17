import SwiftUI
import WatchKit

struct WatchHomeView: View {
    @State private var session = WatchSession.shared

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(headline)
                        .font(.headline)
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Toggle("Alarms", isOn: Binding(
                    get: { session.enabled },
                    set: { session.setEnabled($0) }
                ))
                Section {
                    Text(session.status)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Hourly")
        }
        .task {
            WatchCharger.publish()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                WatchCharger.publish()
            }
        }
    }

    private var headline: String {
        guard session.enabled else { return "Alarms off" }
        guard let next = session.nextFire else { return "No alarm yet" }
        return next.formatted(date: .omitted, time: .shortened)
    }

    private var detail: String {
        if !session.chargingKnown { return "Checking the charger…" }
        if session.charging { return "On charger. Every 30 minutes." }
        return "Every hour."
    }
}

enum WatchCharger {
    @MainActor
    static func publish() {
        let device = WKInterfaceDevice.current()
        device.isBatteryMonitoringEnabled = true
        let state = device.batteryState
        let charging: Bool
        switch state {
        case .charging, .full:
            charging = true
        case .unplugged:
            charging = false
        case .unknown:
            return
        @unknown default:
            return
        }
        WatchSession.shared.noteCharging(charging)
    }
}

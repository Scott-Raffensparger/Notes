import SwiftUI

struct HomeView: View {
    @State private var settings = SettingsStore.shared
    @State private var busy = false

    var body: some View {
        NavigationStack {
            List {
                statusSection
                alarmSection
                focusSection
                watchSection
            }
            .navigationTitle("Hourly")
            .disabled(busy)
        }
    }

    private var statusSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(nextAlarmText)
                    .font(.title2.weight(.semibold))
                Text(intervalText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let error = settings.lastError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .padding(.vertical, 4)

            Button("Ring now") {
                run { await AlarmScheduler.shared.ringNow() }
            }
        }
    }

    private var alarmSection: some View {
        Section("Alarm") {
            Toggle("Alarms on", isOn: Binding(
                get: { settings.enabled },
                set: { newValue in
                    run { await AlarmScheduler.shared.setEnabled(newValue) }
                }
            ))

            Picker("Snooze", selection: Binding(
                get: { settings.snoozeMinutes },
                set: { newValue in
                    run { await AlarmScheduler.shared.setSnoozeMinutes(newValue) }
                }
            )) {
                Text("1 min").tag(1)
                Text("5 min").tag(5)
                Text("9 min").tag(9)
                Text("10 min").tag(10)
                Text("15 min").tag(15)
            }

            if settings.authorizationDenied {
                Button("Open Settings") {
                    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                    UIApplication.shared.open(url)
                }
            }
        } footer: {
            Text("The alarm buttons are Snooze and Stop. Stop completes that hour, so it stays quiet until the next one. Snooze rings again after the time you picked. On iOS 26.0 the stop button is labeled Complete.")
        }
    }

    private var focusSection: some View {
        Section("Focus") {
            LabeledContent("Hourly alarms", value: settings.focusSilence ? "Silenced" : "Active")
            LabeledContent(
                "Ring when a Focus starts",
                value: settings.focusRingOnStart ? "Armed" : "Off"
            )
        } footer: {
            Text("Hourly cannot read which Focus is on. In Settings, open Focus, choose one such as Sleep, then Add Filter, Hourly. Turn on Silence hourly alarms to keep that Focus quiet. Turn on Ring when this Focus turns on to sound the alarm as you enter it, including when any other Focus switches to Sleep.")
        }
    }

    private var watchSection: some View {
        Section("Apple Watch") {
            LabeledContent("Charger", value: chargerText)
            if let report = settings.watchReportAt {
                LabeledContent("Last report", value: report.formatted(.relative(presentation: .named)))
            }
        } footer: {
            Text("Put the watch on its charger and the interval changes to 30 minutes. The watch app sends that when it is open, and about every 15 minutes after you have opened it once. The alarm itself appears on the watch when the iPhone alarm fires.")
        }
    }

    private var nextAlarmText: String {
        guard settings.enabled else { return "Alarms are off" }
        if settings.focusSilence { return "Silenced by the current Focus" }
        guard let next = settings.nextFire else { return "No alarm scheduled yet" }
        return next.formatted(date: .omitted, time: .shortened)
    }

    private var intervalText: String {
        if settings.watchCharging == true {
            return "Every 30 minutes while the watch is charging"
        }
        if settings.watchCharging == nil {
            return "Every hour. Waiting for the watch to report its charger."
        }
        return "Every hour"
    }

    private var chargerText: String {
        switch settings.watchCharging {
        case true: "On charger"
        case false: "Not charging"
        case nil: "No report yet"
        }
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        busy = true
        Task {
            await work()
            busy = false
        }
    }
}

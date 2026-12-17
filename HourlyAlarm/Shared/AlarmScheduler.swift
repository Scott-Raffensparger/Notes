import AlarmKit
import BackgroundTasks
import CryptoKit
import Foundation
import HourlyShared
import SwiftUI

@MainActor
final class AlarmScheduler {
    static let shared = AlarmScheduler()
    static let refreshID = "com.hourlyalarm.refresh"

    private let settings = SettingsStore.shared
    private let horizon: TimeInterval = 36 * 60 * 60
    private let slotCap = 64

    private init() {}

    func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task { @MainActor in
                await AlarmScheduler.shared.rescheduleHourly()
                AlarmScheduler.shared.scheduleAppRefresh()
            }
            refresh.expirationHandler = { work.cancel() }
            Task {
                _ = await work.value
                refresh.setTaskCompleted(success: !work.isCancelled)
            }
        }
    }

    func scheduleAppRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshID)
        request.earliestBeginDate = Date().addingTimeInterval(6 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    func requestAuthorization() async -> Bool {
        do {
            let state = try await AlarmManager.shared.requestAuthorization()
            settings.authorizationDenied = state == .denied
            settings.lastError = state == .authorized ? nil : "Alarms are not authorized."
            return state == .authorized
        } catch {
            settings.lastError = error.localizedDescription
            return false
        }
    }

    func applyFocus(silence: Bool, ringOnStart: Bool, fromSystemEvent: Bool) async {
        let previousRing = settings.focusRingOnStart
        settings.focusSilence = silence
        settings.focusRingOnStart = ringOnStart
        settings.persistFocus()

        if fromSystemEvent && ringOnStart && !previousRing {
            await scheduleTransition()
        }
        await rescheduleHourly()
    }

    func applyWatchUpdate(charging: Bool?, enabled: Bool?) async {
        var needsSchedule = false
        if let enabled, enabled != settings.enabled {
            settings.enabled = enabled
            settings.persistEnabled()
            needsSchedule = true
        }
        if let charging, charging != settings.watchCharging {
            settings.setWatchCharging(charging)
            needsSchedule = true
        } else if charging != nil {
            settings.setWatchCharging(charging!)
        }
        if needsSchedule {
            await rescheduleHourly()
        } else {
            PhoneSession.shared.pushStatus()
        }
    }

    func setEnabled(_ enabled: Bool) async {
        settings.enabled = enabled
        settings.persistEnabled()
        await rescheduleHourly()
    }

    func setSnoozeMinutes(_ minutes: Int) async {
        settings.snoozeMinutes = minutes
        settings.persistSnooze()
        await rescheduleHourly()
    }

    func ringNow() async {
        guard await ensureAuthorized() else { return }
        let fire = Date().addingTimeInterval(3)
        await addAlarm(id: UUID(), fire: fire, title: "Hourly", kind: "test")
    }

    func complete(id: UUID) async {
        let alarm = settings.stored.first { $0.id == id }
        try? AlarmManager.shared.stop(id: id)
        if let alarm, alarm.kind == "hour" || alarm.kind == "transition" {
            settings.markHourComplete(alarm.fire)
            await cancelHourAlarms(inHourOf: alarm.fire)
        } else {
            try? AlarmManager.shared.cancel(id: id)
            settings.stored.removeAll { $0.id == id }
            settings.persistScheduleBookkeeping()
        }
        await rescheduleHourly()
    }

    func rescheduleHourly() async {
        guard settings.enabled, !settings.focusSilence else {
            await cancelAll(kinds: ["hour"])
            if !settings.enabled {
                await cancelAll(kinds: ["transition", "test"])
            }
            settings.lastError = settings.enabled ? nil : settings.lastError
            PhoneSession.shared.pushStatus()
            scheduleAppRefresh()
            return
        }
        guard await ensureAuthorized() else {
            PhoneSession.shared.pushStatus()
            return
        }

        let now = Date()
        let desired = upcomingSlots(
            from: now.addingTimeInterval(-1),
            intervalMinutes: settings.intervalMinutes,
            horizon: horizon
        ).filter { slot in
            slot > now.addingTimeInterval(1) && !settings.isHourComplete(slot)
        }

        let live = (try? AlarmManager.shared.alarms) ?? []
        let liveState = Dictionary(uniqueKeysWithValues: live.map { ($0.id, $0.state) })
        let snoozeChanged = settings.scheduledSnoozeMinutes != settings.snoozeMinutes

        var kept: [StoredAlarm] = settings.stored.filter { $0.kind != "hour" }
        var keptFires = Set<TimeInterval>()

        for alarm in settings.stored where alarm.kind == "hour" {
            let state = liveState[alarm.id]
            let active = state == .alerting || state == .countdown || state == .paused
            let stillWanted = desired.contains { abs($0.timeIntervalSince(alarm.fire)) < 1 }
            if active || (stillWanted && !snoozeChanged && state != nil) {
                kept.append(alarm)
                keptFires.insert(alarm.fire.timeIntervalSince1970)
                continue
            }
            try? AlarmManager.shared.cancel(id: alarm.id)
        }

        settings.stored = kept
        var scheduled = 0
        for fire in desired where scheduled < slotCap {
            if keptFires.contains(where: { abs($0 - fire.timeIntervalSince1970) < 1 }) {
                continue
            }
            let title = Calendar.current.component(.minute, from: fire) == 0 ? "Hourly" : "Half hour"
            let id = stableID(for: "hour-\(Int(fire.timeIntervalSince1970))")
            let added = await addAlarm(id: id, fire: fire, title: title, kind: "hour")
            if added {
                scheduled += 1
            } else {
                break
            }
        }

        settings.scheduledSnoozeMinutes = settings.snoozeMinutes
        settings.persistScheduleBookkeeping()
        settings.lastError = nil
        PhoneSession.shared.pushStatus()
        scheduleAppRefresh()
    }

    private func scheduleTransition() async {
        guard settings.enabled else { return }
        guard await ensureAuthorized() else { return }
        let fire = Date().addingTimeInterval(8)
        let id = stableID(for: "transition-\(settings.hourKey(for: fire))-\(Int(fire.timeIntervalSince1970 / 60))")
        _ = await addAlarm(id: id, fire: fire, title: "Focus changed", kind: "transition")
        settings.persistScheduleBookkeeping()
    }

    @discardableResult
    private func addAlarm(id: UUID, fire: Date, title: String, kind: String) async -> Bool {
        let configuration = makeConfiguration(id: id, title: title, fire: fire)
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
            settings.stored.removeAll { $0.id == id }
            settings.stored.append(StoredAlarm(id: id, fire: fire, kind: kind))
            return true
        } catch {
            settings.lastError = error.localizedDescription
            return false
        }
    }

    private func cancelHourAlarms(inHourOf date: Date) async {
        let key = settings.hourKey(for: date)
        let matches = settings.stored.filter {
            ($0.kind == "hour" || $0.kind == "transition") && settings.hourKey(for: $0.fire) == key
        }
        for alarm in matches {
            try? AlarmManager.shared.stop(id: alarm.id)
            try? AlarmManager.shared.cancel(id: alarm.id)
        }
        let ids = Set(matches.map(\.id))
        settings.stored.removeAll { ids.contains($0.id) }
        settings.persistScheduleBookkeeping()
    }

    private func cancelAll(kinds: [String]) async {
        let kindSet = Set(kinds)
        let matches = settings.stored.filter { kindSet.contains($0.kind) }
        for alarm in matches {
            try? AlarmManager.shared.stop(id: alarm.id)
            try? AlarmManager.shared.cancel(id: alarm.id)
        }
        settings.stored.removeAll { kindSet.contains($0.kind) }
        settings.persistScheduleBookkeeping()
    }

    private func ensureAuthorized() async -> Bool {
        let state = AlarmManager.shared.authorizationState
        if state == .authorized { return true }
        if state == .notDetermined { return await requestAuthorization() }
        settings.authorizationDenied = true
        settings.lastError = "Allow alarms for Hourly in Settings."
        return false
    }

    private func upcomingSlots(from now: Date, intervalMinutes: Int, horizon: TimeInterval) -> [Date] {
        let calendar = Calendar.current
        guard var cursor = nextBoundary(onOrAfter: now, step: intervalMinutes, calendar: calendar) else {
            return []
        }
        let end = now.addingTimeInterval(horizon)
        var slots: [Date] = []
        while cursor <= end && slots.count < slotCap {
            slots.append(cursor)
            guard let next = calendar.date(byAdding: .minute, value: intervalMinutes, to: cursor) else { break }
            cursor = next
        }
        return slots
    }

    private func nextBoundary(onOrAfter date: Date, step: Int, calendar: Calendar) -> Date? {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard let minute = parts.minute,
              let base = calendar.date(from: DateComponents(
                year: parts.year, month: parts.month, day: parts.day,
                hour: parts.hour, minute: minute, second: 0
              ))
        else { return nil }
        let remainder = minute % step
        if remainder == 0, base >= date { return base }
        let add = remainder == 0 ? step : step - remainder
        return calendar.date(byAdding: .minute, value: add, to: base)
    }

    private func stableID(for key: String) -> UUID {
        let digest = Array(SHA256.hash(data: Data(key.utf8)))
        let bytes = digest.prefix(16)
        let tuple: uuid_t = (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], (bytes[6] & 0x0F) | 0x50, bytes[7],
            (bytes[8] & 0x3F) | 0x80, bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        )
        return UUID(uuid: tuple)
    }

    private func makeConfiguration(
        id: UUID,
        title: String,
        fire: Date
    ) -> AlarmManager.AlarmConfiguration<HourlyMetadata> {
        let alert = makeAlarmAlert(
            title: LocalizedStringResource(stringLiteral: title),
            secondaryButton: AlarmButton(
                text: "Snooze",
                textColor: .white,
                systemImageName: "zzz"
            ),
            secondaryButtonBehavior: .countdown
        )
        let presentation = AlarmPresentation(
            alert: alert,
            countdown: AlarmPresentation.Countdown(
                title: "Snoozing",
                pauseButton: AlarmButton(text: "Pause", textColor: .white, systemImageName: "pause.fill")
            ),
            paused: AlarmPresentation.Paused(
                title: "Snooze paused",
                resumeButton: AlarmButton(text: "Resume", textColor: .white, systemImageName: "play.fill")
            )
        )
        let attributes = AlarmAttributes<HourlyMetadata>(
            presentation: presentation,
            metadata: HourlyMetadata(title: title),
            tintColor: .orange
        )
        return AlarmManager.AlarmConfiguration(
            countdownDuration: Alarm.CountdownDuration(
                preAlert: nil,
                postAlert: TimeInterval(settings.snoozeMinutes * 60)
            ),
            schedule: .fixed(fire),
            attributes: attributes,
            stopIntent: CompleteHourIntent(alarmID: id),
            sound: .default
        )
    }

    private func makeAlarmAlert(
        title: LocalizedStringResource,
        secondaryButton: AlarmButton?,
        secondaryButtonBehavior: AlarmPresentation.Alert.SecondaryButtonBehavior?
    ) -> AlarmPresentation.Alert {
        if #available(iOS 26.1, *) {
            return AlarmPresentation.Alert(
                title: title,
                secondaryButton: secondaryButton,
                secondaryButtonBehavior: secondaryButtonBehavior
            )
        } else {
            return AlarmPresentation.Alert(
                title: title,
                stopButton: AlarmButton(text: "Complete", textColor: .white, systemImageName: "checkmark"),
                secondaryButton: secondaryButton,
                secondaryButtonBehavior: secondaryButtonBehavior
            )
        }
    }
}

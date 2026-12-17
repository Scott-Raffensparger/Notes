import Foundation
import Observation

struct StoredAlarm: Codable, Equatable, Sendable {
    var id: UUID
    var fire: Date
    /// "hour", "transition", or "test"
    var kind: String
}

@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()

    private let defaults = UserDefaults.standard

    var enabled: Bool
    var snoozeMinutes: Int
    var watchCharging: Bool?
    var watchReportAt: Date?
    var focusSilence: Bool
    var focusRingOnStart: Bool
    var scheduledSnoozeMinutes: Int
    var completedHours: [String: TimeInterval]
    var stored: [StoredAlarm]
    var lastError: String?
    var authorizationDenied = false

    var intervalMinutes: Int {
        watchCharging == true ? 30 : 60
    }

    var nextFire: Date? {
        let now = Date()
        return stored
            .filter { $0.kind == "hour" && $0.fire > now }
            .map(\.fire)
            .min()
    }

    private init() {
        enabled = defaults.object(forKey: "enabled") as? Bool ?? true
        snoozeMinutes = defaults.object(forKey: "snoozeMinutes") as? Int ?? 9
        if defaults.object(forKey: "watchCharging") != nil {
            watchCharging = defaults.bool(forKey: "watchCharging")
        } else {
            watchCharging = nil
        }
        let report = defaults.double(forKey: "watchReportAt")
        watchReportAt = report > 0 ? Date(timeIntervalSince1970: report) : nil
        focusSilence = defaults.bool(forKey: "focusSilence")
        focusRingOnStart = defaults.bool(forKey: "focusRingOnStart")
        scheduledSnoozeMinutes = defaults.object(forKey: "scheduledSnoozeMinutes") as? Int ?? 9
        if let data = defaults.data(forKey: "completedHours"),
           let decoded = try? JSONDecoder().decode([String: TimeInterval].self, from: data) {
            completedHours = decoded
        } else {
            completedHours = [:]
        }
        if let data = defaults.data(forKey: "storedAlarms"),
           let decoded = try? JSONDecoder().decode([StoredAlarm].self, from: data) {
            stored = decoded
        } else {
            stored = []
        }
    }

    func persistEnabled() { defaults.set(enabled, forKey: "enabled") }
    func persistSnooze() { defaults.set(snoozeMinutes, forKey: "snoozeMinutes") }

    func setWatchCharging(_ charging: Bool) {
        watchCharging = charging
        watchReportAt = Date()
        defaults.set(charging, forKey: "watchCharging")
        defaults.set(watchReportAt?.timeIntervalSince1970, forKey: "watchReportAt")
    }

    func persistFocus() {
        defaults.set(focusSilence, forKey: "focusSilence")
        defaults.set(focusRingOnStart, forKey: "focusRingOnStart")
    }

    func persistScheduleBookkeeping() {
        defaults.set(scheduledSnoozeMinutes, forKey: "scheduledSnoozeMinutes")
        if let data = try? JSONEncoder().encode(completedHours) {
            defaults.set(data, forKey: "completedHours")
        }
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: "storedAlarms")
        }
    }

    func hourKey(for date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour], from: date)
        return String(
            format: "%04d-%02d-%02d-%02d",
            parts.year ?? 0,
            parts.month ?? 0,
            parts.day ?? 0,
            parts.hour ?? 0
        )
    }

    func isHourComplete(_ date: Date) -> Bool {
        pruneCompletedHours()
        return completedHours[hourKey(for: date)] != nil
    }

    func markHourComplete(_ date: Date) {
        pruneCompletedHours()
        completedHours[hourKey(for: date)] = Date().timeIntervalSince1970
        persistScheduleBookkeeping()
    }

    private func pruneCompletedHours() {
        let cutoff = Date().addingTimeInterval(-6 * 60 * 60)
        let calendar = Calendar.current
        completedHours = completedHours.filter { key, _ in
            let pieces = key.split(separator: "-").compactMap { Int($0) }
            guard pieces.count == 4,
                  let start = calendar.date(from: DateComponents(
                    year: pieces[0], month: pieces[1], day: pieces[2], hour: pieces[3]
                  ))
            else { return false }
            return start > cutoff
        }
    }
}

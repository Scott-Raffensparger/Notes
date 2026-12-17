import AlarmKit
import AppIntents
import Foundation

struct CompleteHourIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Complete"
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Alarm ID")
    var alarmID: String

    init() {
        alarmID = ""
    }

    init(alarmID: UUID) {
        self.alarmID = alarmID.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: alarmID) else { return .result() }
        await AlarmScheduler.shared.complete(id: id)
        return .result()
    }
}

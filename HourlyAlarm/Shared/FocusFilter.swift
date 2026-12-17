import AppIntents

struct HourlyFocusFilter: SetFocusFilterIntent {
    static var title: LocalizedStringResource = "Hourly Alarm"
    static var description = IntentDescription(
        "Silence the hourly alarm during this Focus, or ring once when this Focus turns on."
    )

    @Parameter(title: "Silence hourly alarms", default: false)
    var silenceAlarms: Bool

    @Parameter(title: "Ring when this Focus turns on", default: false)
    var ringWhenFocusStarts: Bool

    func perform() async throws -> some IntentResult {
        await AlarmScheduler.shared.applyFocus(
            silence: silenceAlarms,
            ringOnStart: ringWhenFocusStarts,
            fromSystemEvent: true
        )
        return .result()
    }
}

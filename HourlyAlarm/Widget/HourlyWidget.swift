import ActivityKit
import AlarmKit
import HourlyShared
import SwiftUI
import WidgetKit

@main
struct HourlyWidgetBundle: WidgetBundle {
    var body: some Widget {
        HourlyLiveActivity()
    }
}

struct HourlyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<HourlyMetadata>.self) { context in
            HourlyLockScreen(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "alarm.fill")
                        .foregroundStyle(context.attributes.tintColor)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    HourlyCountdownText(state: context.state)
                        .font(.title3.monospacedDigit())
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.metadata?.title ?? "Hourly")
                        .font(.headline)
                }
            } compactLeading: {
                Image(systemName: "alarm.fill")
                    .foregroundStyle(context.attributes.tintColor)
            } compactTrailing: {
                HourlyCountdownText(state: context.state)
                    .frame(width: 48)
            } minimal: {
                Image(systemName: "alarm.fill")
                    .foregroundStyle(context.attributes.tintColor)
            }
            .keylineTint(context.attributes.tintColor)
        }
    }
}

private struct HourlyLockScreen: View {
    let context: ActivityViewContext<AlarmAttributes<HourlyMetadata>>

    var body: some View {
        HStack {
            Image(systemName: "alarm.fill")
                .foregroundStyle(context.attributes.tintColor)
            Text(context.attributes.metadata?.title ?? "Hourly")
                .font(.headline)
            Spacer()
            HourlyCountdownText(state: context.state)
                .font(.title3.monospacedDigit().bold())
        }
        .padding()
    }
}

private struct HourlyCountdownText: View {
    let state: AlarmPresentationState

    var body: some View {
        switch state.mode {
        case .countdown(let info):
            Text(info.fireDate, style: .timer)
        case .paused(let info):
            let remaining = info.totalCountdownDuration - info.previouslyElapsedDuration
            Text(Duration.seconds(remaining), format: .time(pattern: .minuteSecond))
        case .alert:
            Text("Now")
        @unknown default:
            Text("--:--")
        }
    }
}

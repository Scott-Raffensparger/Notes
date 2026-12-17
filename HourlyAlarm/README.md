# Hourly

An iPhone alarm that also appears on a paired Apple Watch.

It rings on the hour. Snooze rings again after 9 minutes (change that in the app). Stop finishes that clock hour, so a later alarm in the same hour stays off. While the watch is on its charger, alarms move to every 30 minutes.

## Run it

1. Open `Hourly.xcodeproj` in Xcode 26 or later.
2. Select the Hourly target, then Signing & Capabilities, and choose your team. Do the same for HourlyWatch, HourlyWidget, and HourlyShared.
3. Pair your iPhone and install Hourly. The watch app installs with it.
4. On the iPhone, allow alarms when asked.
5. Open Hourly once on the watch so it can report the charger.

Ring now on the iPhone plays a real alarm a few seconds later. The same alert shows on the watch when the phone is paired and nearby.

## Focus

iOS does not tell an app the name of the active Focus. Hourly uses a Focus filter, which you attach to the Focus modes you care about.

1. Open Settings → Focus.
2. Open a Focus, for example Sleep.
3. Tap Add Filter, then Hourly.
4. Turn on **Silence hourly alarms** to keep Hourly quiet for the whole time that Focus is on.
5. Turn on **Ring when this Focus turns on** to sound an alarm as that Focus starts. Use this on Sleep if switching into Sleep should ring, including a change from any other Focus into Sleep.

Turning the Focus off again is picked up the next time you open Hourly, and when iOS delivers the filter update.

## Charger

The watch reads its own battery state and sends it to the iPhone. watchOS does not launch the app at the moment the charger connects. It sends the state while the watch app is open, and about every 15 minutes after that. The 30-minute schedule starts from the next check-in, not from the click of the charger.

## Buttons

Snooze is the second alarm button. It waits for the snooze length, then rings again.

Stop completes the current hour. On iOS 26.0 that button can be labeled Complete. On iOS 26.1 and later, iOS draws this button itself and labels it Stop. The action is the same.

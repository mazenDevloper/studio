import SwiftUI
import WidgetKit

@main
struct DriveCastWidgets: WidgetBundle {
    var body: some Widget {
        #if NO_LIVE_ACTIVITY
        PrayerWidget()
        AssistantWidget()
        MoreWidgets().body
        PortedWidgets().body
        #else
        IslandLiveActivity()
        PrayerWidget()
        AssistantWidget()
        MoreWidgets().body
        PortedWidgets().body
        if #available(iOS 17.0, *) { StartIslandWidget() }
        if #available(iOS 18.0, *) { StartIslandControl(); AliveControl() }
        #endif
    }
}

/// The rest of the Android app's widgets (a bundle holds at most 10 in one block).
struct MoreWidgets: WidgetBundle {
    var body: some Widget {
        MatchesWidget()
        DayWidget()
        AzkarWidget()
        ManuscriptWidget()
        MoonWidget()
        ClockWidget()
        ControlsWidget()
        RecitersWidget()
        ChannelsWidget()
        FoldersWidget()
    }
}

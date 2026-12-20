import SwiftUI
import WidgetKit

@main
struct LedgerWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        DailyWidget()
        CycleWidget()
        CategoriesWidget()
    }
}

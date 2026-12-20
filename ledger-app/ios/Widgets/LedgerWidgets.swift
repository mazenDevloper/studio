import SwiftUI
import WidgetKit

// «دفتر الحساب» on the home screen: today's balance, the daily budget, the end of the cycle, spending by category.

struct LedgerEntry: TimelineEntry {
    let date: Date
    let l: LedgerData
}

struct LedgerProvider: TimelineProvider {
    func placeholder(in context: Context) -> LedgerEntry { LedgerEntry(date: Date(), l: Ledger.sample) }
    func getSnapshot(in context: Context, completion: @escaping (LedgerEntry) -> Void) {
        if context.isPreview { completion(LedgerEntry(date: Date(), l: Ledger.sample)); return }
        Task { completion(LedgerEntry(date: Date(), l: await Ledger.load())) }
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LedgerEntry>) -> Void) {
        Task {
            let l = await Ledger.load()
            // every 30 minutes (iOS may space it out a little)
            completion(Timeline(entries: [LedgerEntry(date: Date(), l: l)], policy: .after(Date().addingTimeInterval(30 * 60))))
        }
    }
}

/// The widget's size handed to a view as a value (the previews draw the same views outside a widget)
struct FamilyReader<V: View>: View {
    @Environment(\.widgetFamily) private var f
    let make: (WidgetFamily) -> V
    var body: some View { make(f) }
}

extension View {
    func ledgerCard() -> some View {
        containerBackground(LC.bg, for: .widget)
            .environment(\.layoutDirection, .rightToLeft)
            .widgetURL(Ledger.page)
    }
}

/// shown until the ledger page has synced once
struct NotSynced: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 24, weight: .bold)).foregroundColor(LC.blue)
            Text("افتح الدفتر ليُزامن").font(LC.font(13)).foregroundColor(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct Header: View {
    let title: String
    let icon: String
    let l: LedgerData
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold)).foregroundColor(LC.gold)
            Text(title).font(LC.font(12)).foregroundColor(.white.opacity(0.85)).lineLimit(1)
            Spacer(minLength: 0)
            Text(Ledger.ago(l.updatedAt)).font(LC.font(9, .semibold)).foregroundColor(.white.opacity(0.35)).lineLimit(1)
        }
    }
}

// MARK: - today's balance

struct TodayView: View {
    let l: LedgerData
    var family: WidgetFamily = .systemSmall

    var body: some View {
        if l.isEmpty { NotSynced() } else {
            VStack(alignment: .leading, spacing: 4) {
                Header(title: family == .systemSmall ? "اليوم" : "رصيد اليوم · " + l.todayLabel, icon: "creditcard.fill", l: l)
                Spacer(minLength: 0)
                Text(Ledger.money(l.to)).font(LC.font(family == .systemSmall ? 28 : 34, .heavy)).foregroundColor(.white)
                    .minimumScaleFactor(0.5).lineLimit(1)
                HStack(spacing: 4) {
                    Text("من " + Ledger.money(l.from)).foregroundColor(.white.opacity(0.5))
                    if let s = l.spentToday { Text("· صرف " + Ledger.money(s)).foregroundColor(LC.red.opacity(0.9)) }
                }
                .font(LC.font(11, .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if let v = l.vsPlan {
                    Text((v < 0 ? "أقل من الخطة " : "أعلى من الخطة ") + Ledger.money(abs(v)))
                        .font(LC.font(11)).foregroundColor(v < 0 ? LC.red : LC.green)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill((v < 0 ? LC.red : LC.green).opacity(0.15)))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                if family != .systemSmall, let p = l.plan {
                    Text("الخطة تقول " + Ledger.money(p) + " " + l.currency).font(LC.font(10, .semibold)).foregroundColor(.white.opacity(0.4))
                }
            }
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LedgerToday", provider: LedgerProvider()) { e in
            FamilyReader { TodayView(l: e.l, family: $0) }.ledgerCard()
        }
        .configurationDisplayName("رصيد اليوم")
        .description("رصيدك اليوم وما صرفته، ومقارنته بالخطة")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - the daily budget

struct DailyView: View {
    let l: LedgerData
    var family: WidgetFamily = .systemSmall

    var body: some View {
        if l.isEmpty { NotSynced() } else {
            VStack(alignment: .leading, spacing: 4) {
                Header(title: family == .systemSmall ? "الميزانية" : "الميزانية اليومية", icon: "calendar", l: l)
                Spacer(minLength: 0)
                Text("ميزانية اليوم").font(LC.font(10, .semibold)).foregroundColor(.white.opacity(0.5))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Ledger.money(l.dailyToday)).font(LC.font(family == .systemSmall ? 30 : 36, .heavy))
                        .foregroundColor(budgetColor).minimumScaleFactor(0.5).lineLimit(1)
                    Text(l.currency).font(LC.font(11)).foregroundColor(.white.opacity(0.5))
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    pill("الطبيعية", Ledger.money(l.dailyNormal))
                    pill("متبقٍ", l.daysLeft.map { "\($0) أيام" } ?? "—")
                }
                if family != .systemSmall, !l.until.isEmpty {
                    Text("حتى " + l.until + (l.target.map { " · الهدف " + Ledger.money($0) } ?? ""))
                        .font(LC.font(10, .semibold)).foregroundColor(.white.opacity(0.4)).lineLimit(1)
                }
            }
        }
    }

    private var budgetColor: Color {
        guard let t = l.dailyToday, let n = l.dailyNormal, n > 0 else { return .white }
        return t < n ? LC.gold : LC.green
    }

    private func pill(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(k).font(LC.font(9, .semibold)).foregroundColor(.white.opacity(0.45))
            Text(v).font(LC.font(12)).foregroundColor(.white.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.06)))
    }
}

struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LedgerDaily", provider: LedgerProvider()) { e in
            FamilyReader { DailyView(l: e.l, family: $0) }.ledgerCard()
        }
        .configurationDisplayName("الميزانية اليومية")
        .description("كم تصرف اليوم، والأيام المتبقية حتى الراتب")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - the end of the cycle

struct CycleView: View {
    let l: LedgerData
    var family: WidgetFamily = .systemSmall

    var body: some View {
        if l.isEmpty { NotSynced() } else {
            VStack(alignment: .leading, spacing: 4) {
                Header(title: "نهاية الدورة", icon: "flag.checkered", l: l)
                Spacer(minLength: 0)
                Text("الرصيد بنهاية " + (l.cycleEndLabel.isEmpty ? "الدورة" : l.cycleEndLabel))
                    .font(LC.font(10, .semibold)).foregroundColor(.white.opacity(0.5)).lineLimit(1)
                Text(Ledger.money(l.cycleEnd)).font(LC.font(family == .systemSmall ? 26 : 30, .heavy)).foregroundColor(.white)
                    .minimumScaleFactor(0.5).lineLimit(1)
                if let p = l.planEnd, let e = l.cycleEnd {
                    Text((e < p ? "أقل من الخطة بـ " : "أعلى من الخطة بـ ") + Ledger.money(abs(e - p)) + " · الخطة " + Ledger.money(p))
                        .font(LC.font(10)).foregroundColor(e < p ? LC.red : LC.green).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    if family != .systemSmall, let s = l.salary {
                        Text("+ الراتب " + Ledger.money(s)).font(LC.font(10, .semibold)).foregroundColor(.white.opacity(0.5))
                        Spacer(minLength: 0)
                    }
                    Image(systemName: "arrow.down.circle.fill").font(.system(size: 11)).foregroundColor(LC.green)
                    Text(Ledger.money(l.afterSalary)).font(LC.font(family == .systemSmall ? 15 : 18, .heavy)).foregroundColor(LC.green)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(LC.green.opacity(0.12)))
            }
        }
    }
}

struct CycleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LedgerCycle", provider: LedgerProvider()) { e in
            FamilyReader { CycleView(l: e.l, family: $0) }.ledgerCard()
        }
        .configurationDisplayName("نهاية الدورة")
        .description("الرصيد المتوقع بنهاية الدورة، ثم بعد نزول الراتب")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - spending by category

struct CategoriesView: View {
    let l: LedgerData
    var family: WidgetFamily = .systemMedium

    var body: some View {
        if l.categories.isEmpty { NotSynced() } else {
            let list = Array(l.categories.prefix(family == .systemLarge ? 9 : 4))
            let top = max(1, list.first?.amount ?? 1)
            VStack(alignment: .leading, spacing: family == .systemLarge ? 7 : 5) {
                Header(title: "الصرف حسب الفئة", icon: "chart.bar.fill", l: l)
                ForEach(Array(list.enumerated()), id: \.offset) { i, c in
                    HStack(spacing: 6) {
                        Text(c.name).font(LC.font(11, .semibold)).foregroundColor(.white.opacity(0.85)).lineLimit(1)
                            .frame(width: family == .systemLarge ? 120 : 96, alignment: .leading)
                        GeometryReader { g in
                            Capsule().fill(Color.white.opacity(0.06))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(i == 0 ? LC.gold : LC.blue.opacity(0.8)).frame(width: max(4, g.size.width * c.amount / top))
                                }
                        }
                        .frame(height: 8)
                        Text(Ledger.money(c.amount)).font(LC.font(11)).foregroundColor(.white).monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                }
                Spacer(minLength: 0)
                HStack {
                    Text("المجموع " + Ledger.money(l.total) + " " + l.currency).font(LC.font(11)).foregroundColor(.white.opacity(0.85))
                    Spacer()
                    if let n = l.count { Text("\(n) عملية").font(LC.font(10, .semibold)).foregroundColor(.white.opacity(0.45)) }
                }
            }
        }
    }
}

struct CategoriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LedgerCategories", provider: LedgerProvider()) { e in
            FamilyReader { CategoriesView(l: e.l, family: $0) }.ledgerCard()
        }
        .configurationDisplayName("الصرف حسب الفئة")
        .description("أكبر فئات الصرف في الدورة والمجموع")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

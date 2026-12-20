import SwiftUI
import WidgetKit

/// The app itself: the same four cards as the widgets, a refresh, and the ledger page.
@main
struct LedgerApp: App {
    var body: some Scene {
        WindowGroup { HomeView().preferredColorScheme(.dark) }
    }
}

struct HomeView: View {
    @State private var l = LedgerData()
    @State private var loading = true
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if loading && l.isEmpty {
                        ProgressView().padding(40)
                    } else if l.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 34)).foregroundColor(LC.blue)
                            Text("لم يُرسل الدفتر بياناته بعد").font(LC.font(16))
                            Text("افتح صفحة الدفتر وأضف إليها المزامنة (ledger-sync.js)، ثم ارجع واسحب للتحديث.")
                                .font(LC.font(13, .medium)).foregroundColor(.secondary).multilineTextAlignment(.center)
                        }
                        .padding(30)
                    } else {
                        card(160) { TodayView(l: l, family: .systemMedium) }
                        card(160) { DailyView(l: l, family: .systemMedium) }
                        card(160) { CycleView(l: l, family: .systemMedium) }
                        card(330) { CategoriesView(l: l, family: .systemLarge) }
                    }
                    Link(destination: Ledger.page) {
                        Label("افتح الدفتر", systemImage: "book.fill").font(LC.font(15)).frame(maxWidth: .infinity).padding(14)
                            .background(RoundedRectangle(cornerRadius: 14).fill(LC.blue.opacity(0.2)))
                    }
                    Text("أضف الودجات: اضغط مطوّلاً على الشاشة الرئيسية ← + ← دفتر الحساب")
                        .font(LC.font(12, .medium)).foregroundColor(.secondary).multilineTextAlignment(.center)
                }
                .padding()
            }
            .refreshable { await reload() }
            .navigationTitle("دفتر الحساب")
        }
        .environment(\.layoutDirection, .rightToLeft)
        .task { await reload() }
        .onChange(of: phase) { _, p in if p == .active { Task { await reload() } } }
    }

    private func reload() async {
        loading = true
        l = await Ledger.load()
        loading = false
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func card<V: View>(_ h: CGFloat, @ViewBuilder _ v: () -> V) -> some View {
        v().padding(16).frame(maxWidth: .infinity).frame(height: h)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(LC.bg))
            .environment(\.layoutDirection, .rightToLeft)
    }
}

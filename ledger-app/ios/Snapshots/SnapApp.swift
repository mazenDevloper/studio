import SwiftUI
import WidgetKit

/// Not shipped: CI runs it in the simulator to draw every widget as pictures (the example data and the live data).
@main
struct SnapApp: App {
    init() { Task { @MainActor in await Snap.run() } }
    var body: some Scene { WindowGroup { Text("snapshots") } }
}

@MainActor
enum Snap {
    static let dir: URL = {
        let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("snaps", isDirectory: true)
        try? FileManager.default.removeItem(at: u)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    static let small = CGSize(width: 170, height: 170)
    static let medium = CGSize(width: 364, height: 170)
    static let large = CGSize(width: 364, height: 382)

    static func run() async {
        let live = await Ledger.load()
        for (name, l) in [("sample", Ledger.sample), ("live", live)] {
            save("\(name)-today-small", TodayView(l: l, family: .systemSmall), small)
            save("\(name)-today-medium", TodayView(l: l, family: .systemMedium), medium)
            save("\(name)-daily-small", DailyView(l: l, family: .systemSmall), small)
            save("\(name)-daily-medium", DailyView(l: l, family: .systemMedium), medium)
            save("\(name)-cycle-small", CycleView(l: l, family: .systemSmall), small)
            save("\(name)-cycle-medium", CycleView(l: l, family: .systemMedium), medium)
            save("\(name)-categories-medium", CategoriesView(l: l, family: .systemMedium), medium)
            save("\(name)-categories-large", CategoriesView(l: l, family: .systemLarge), large)
        }
        try? "ok".write(to: dir.appendingPathComponent("done"), atomically: true, encoding: .utf8)
    }

    static func save<V: View>(_ name: String, _ v: V, _ size: CGSize) {
        let view = v.padding(16).frame(width: size.width, height: size.height)
            .background(LC.bg).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .environment(\.layoutDirection, .rightToLeft).padding(18)
            .background(LinearGradient(colors: [Color(red: 0.25, green: 0.3, blue: 0.45), Color(red: 0.55, green: 0.4, blue: 0.5)], startPoint: .top, endPoint: .bottom))
            .environment(\.colorScheme, .dark)
        let r = ImageRenderer(content: view)
        r.scale = 3
        if let d = r.uiImage?.pngData() { try? d.write(to: dir.appendingPathComponent(name + ".png")) }
    }
}

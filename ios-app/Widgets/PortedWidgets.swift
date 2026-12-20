import AppIntents
import SwiftUI
import WidgetKit

// The Android app's widgets that the iPhone didn't have yet: the player, the Quran, the screens, the prayer bar,
// the search, the saved videos, IPTV and the whole media screen. Same data as Android (the page's "widgets" store and
// the cloud bins), drawn with the iPhone widgets' own views. A tap that needs the player opens the app on the right
// screen with a command for the page (iOS widgets can't play the site's video themselves).

/// The rest of the Android widgets (a bundle block holds at most 10).
struct PortedWidgets: WidgetBundle {
    var body: some Widget {
        MediaWidget()
        QuranWidget()
        ScreensWidget()
        PrayerBarWidget()
        SearchWidget()
        SavedWidget()
        IptvWidget()
        MediaHomeWidget()
    }
}

/// a stepper value that stays (unlike a page, it doesn't go back after 3 minutes)
@available(iOS 17.0, *)
struct StoreStepIntent: AppIntent {
    static var title: LocalizedStringResource = "تغيير"
    @Parameter(title: "Key") var key: String
    @Parameter(title: "Delta") var delta: Int
    init() {}
    init(_ key: String, _ delta: Int) { self.key = key; self.delta = delta }
    func perform() async throws -> some IntentResult {
        WState.d.set(WState.d.integer(forKey: key) + delta, forKey: key)
        return .result()
    }
}

/// a small round button: runs `intent` inside the widget (iOS 17), opens `fallback` before that
struct RoundButton: View {
    let symbol: String
    var size: CGFloat = 34
    var color: Color = .white
    var intent: (any AppIntent)? = nil
    var link: URL? = nil

    var body: some View {
        let label = Image(systemName: symbol).font(.system(size: size * 0.42, weight: .bold)).foregroundColor(color)
            .frame(width: size, height: size).background(Circle().fill(Color.white.opacity(0.12)))
        if let link {
            Link(destination: link) { label }
        } else {
            WButton(intent: intent, fallback: nil) { label }
        }
    }
}

/// one empty / loading line in the middle of a widget
struct EmptyLine: View {
    let text: String
    var body: some View {
        VStack {
            Spacer()
            Text(text).font(DC.font(13, "Bold")).foregroundColor(.white.opacity(0.5)).multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - the player (what's playing in the app, with ⏮ ⏯ ⏭)

struct MediaEntry: TimelineEntry {
    let date: Date
    let title: String
    let subtitle: String
    let kind: String   // video | audio | iptv | "" (nothing)
    let playing: Bool
    let thumb: UIImage?
}

struct MediaProvider: TimelineProvider {
    func placeholder(in context: Context) -> MediaEntry {
        MediaEntry(date: Date(), title: "سورة الكهف", subtitle: "مشاري العفاسي", kind: "audio", playing: true, thumb: nil)
    }
    func getSnapshot(in context: Context, completion: @escaping (MediaEntry) -> Void) { Task { completion(await Self.entry()) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MediaEntry>) -> Void) {
        // the app reloads this widget whenever what's playing changes
        Task { completion(Timeline(entries: [await Self.entry()], policy: .after(Date().addingTimeInterval(1800)))) }
    }

    static func entry() async -> MediaEntry {
        let np = DCShared.json("widgets")["nowPlaying"] as? [String: Any]
        let title = np?["title"] as? String ?? ""
        return MediaEntry(date: Date(), title: title, subtitle: np?["subtitle"] as? String ?? "", kind: title.isEmpty ? "" : (np?["kind"] as? String ?? "video"),
                          playing: np?["playing"] as? Bool ?? false, thumb: await Cloud.image(np?["thumb"] as? String, maxPx: 400))
    }
}

struct MediaWidgetView: View {
    let e: MediaEntry
    var family: WidgetFamily = .systemMedium

    var body: some View {
        if e.kind.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "play.rectangle.fill").font(.system(size: 30)).foregroundColor(DC.blue.opacity(0.8))
                Text("لا شيء يعمل الآن").font(DC.font(13, "Bold")).foregroundColor(.white.opacity(0.6))
                Text("اضغط لفتح الوسائط").font(DC.font(10, "Bold")).foregroundColor(.white.opacity(0.35))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .widgetURL(DCLink.open("/media"))
        } else if family == .systemSmall {
            VStack(alignment: .trailing, spacing: 4) {
                cover(56)
                Spacer(minLength: 0)
                Text(e.title).font(DC.font(13)).foregroundColor(.white).lineLimit(2).multilineTextAlignment(.trailing)
                RoundButton(symbol: e.playing ? "pause.fill" : "play.fill", size: 30, color: DC.emerald, link: DCLink.cmd("/media", "media", "toggle"))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        } else {
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(badge).font(DC.font(10, "Bold")).foregroundColor(DC.emerald)
                    Text(e.title).font(DC.font(16)).foregroundColor(.white).lineLimit(2).multilineTextAlignment(.trailing)
                    if !e.subtitle.isEmpty { Text(e.subtitle).font(DC.font(11, "Bold")).foregroundColor(.white.opacity(0.5)).lineLimit(1) }
                    Spacer(minLength: 0)
                    HStack(spacing: 10) {
                        RoundButton(symbol: "backward.fill", link: DCLink.cmd("/media", "media", "prev"))
                        RoundButton(symbol: e.playing ? "pause.fill" : "play.fill", size: 40, color: DC.emerald, link: DCLink.cmd("/media", "media", "toggle"))
                        RoundButton(symbol: "forward.fill", link: DCLink.cmd("/media", "media", "next"))
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                Link(destination: DCLink.open(e.kind == "iptv" ? "/iptv" : "/media")) { cover(110) }
            }
        }
    }

    private var badge: String {
        let k = e.kind == "iptv" ? "بث مباشر" : e.kind == "audio" ? "صوت" : "فيديو"
        return (e.playing ? "▶ يعمل الآن · " : "⏸ متوقف · ") + k
    }

    private func cover(_ h: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.07))
            if let t = e.thumb { Image(uiImage: t).resizable().scaledToFill() }
            else { Image(systemName: e.kind == "iptv" ? "tv" : "music.note").font(.system(size: h * 0.3)).foregroundColor(.white.opacity(0.4)) }
        }
        .frame(width: h * (e.kind == "audio" ? 1 : 1.3), height: h)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct MediaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastMedia", provider: MediaProvider()) { e in
            WithFamily { MediaWidgetView(e: e, family: $0) }.dcBackground()
        }
        .configurationDisplayName("المشغل")
        .description("ما يعمل الآن في المشغل مع أزرار التحكم")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - the Quran: a reciter and a surah, ▶ opens the recitation

struct QuranEntry: TimelineEntry {
    let date: Date
    let reciter: String
    let reciterImage: UIImage?
    let surah: Int  // 0 = al-Fatiha
}

struct QuranProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuranEntry { QuranEntry(date: Date(), reciter: "مشاري العفاسي", reciterImage: nil, surah: 17) }
    func getSnapshot(in context: Context, completion: @escaping (QuranEntry) -> Void) { Task { completion(await Self.entry()) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<QuranEntry>) -> Void) {
        Task { completion(Timeline(entries: [await Self.entry()], policy: .after(Date().addingTimeInterval(6 * 3600)))) }
    }

    static func entry() async -> QuranEntry {
        // the most listened reciters first, like the reciters widget
        let r = await Cloud.list(Cloud.reciters, "reciters", maxAge: 6 * 3600)
            .sorted { (($0["clickschannel"] as? NSNumber)?.intValue ?? 0) > (($1["clickschannel"] as? NSNumber)?.intValue ?? 0) }
        let n = Quran.surahs.count
        let s = ((WState.d.integer(forKey: "quranSurah") % n) + n) % n
        guard !r.isEmpty else { return QuranEntry(date: Date(), reciter: "", reciterImage: nil, surah: s) }
        let i = ((WState.d.integer(forKey: "quranReciter") % r.count) + r.count) % r.count
        let name = r[i]["name"] as? String ?? r[i]["channeltitle"] as? String ?? ""
        return QuranEntry(date: Date(), reciter: name, reciterImage: await Cloud.image(r[i]["image"] as? String, maxPx: 140), surah: s)
    }
}

struct QuranWidgetView: View {
    let e: QuranEntry
    var family: WidgetFamily = .systemMedium

    var body: some View {
        let surah = Quran.surahs[e.surah]
        let play = Quran.youtube("\(e.reciter) سورة \(surah)")
        VStack(spacing: family == .systemSmall ? 4 : 8) {
            HStack(spacing: 8) {
                RoundPic(image: e.reciterImage, name: e.reciter, size: family == .systemSmall ? 30 : 40, fill: true)
                    .overlay(Circle().stroke(DC.emerald.opacity(0.4), lineWidth: 2))
                Text(e.reciter.isEmpty ? "جاري تحميل القرّاء..." : e.reciter).font(DC.font(family == .systemSmall ? 11 : 13, "Bold"))
                    .foregroundColor(.white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                if family != .systemSmall { RoundButton(symbol: "arrow.triangle.2.circlepath", size: 28, intent: step("quranReciter", 1)) }
            }
            Spacer(minLength: 0)
            Text("سورة " + surah).font(DC.font(family == .systemSmall ? 20 : 26)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                RoundButton(symbol: "chevron.left", size: 30, intent: step("quranSurah", 1))
                RoundButton(symbol: "play.fill", size: 40, color: DC.emerald, link: e.reciter.isEmpty ? DCLink.open("/quran") : play)
                RoundButton(symbol: "chevron.right", size: 30, intent: step("quranSurah", -1))
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .widgetURL(DCLink.open("/quran"))
    }

    private func step(_ key: String, _ d: Int) -> (any AppIntent)? {
        if #available(iOS 17.0, *) { return StoreStepIntent(key, d) }
        return nil
    }
}

struct QuranWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastQuran", provider: QuranProvider()) { e in
            WithFamily { QuranWidgetView(e: e, family: $0) }.dcBackground()
        }
        .configurationDisplayName("القرآن")
        .description("اختر السورة والقارئ واضغط ▶ لتستمع")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - the screens (one icon for each screen of the app)

struct StaticEntry: TimelineEntry { let date: Date }

struct StaticProvider: TimelineProvider {
    func placeholder(in context: Context) -> StaticEntry { StaticEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (StaticEntry) -> Void) { completion(StaticEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StaticEntry>) -> Void) {
        completion(Timeline(entries: [StaticEntry(date: Date())], policy: .never))
    }
}

struct ScreensWidgetView: View {
    var family: WidgetFamily = .systemMedium
    static let screens: [(String, String, String)] = [
        ("الرئيسية", "🏠", "/dashboard"), ("المباريات", "⚽", "/matches"), ("IPTV", "📺", "/iptv"), ("الوسائط", "🎬", "/media"),
        ("القرآن", "📖", "/quran"), ("الأذكار", "📿", "/azkar"), ("الإعدادات", "⚙️", "/settings"), ("المايك", "🎤", ""),
    ]

    var body: some View {
        let list = family == .systemSmall ? Array(Self.screens.prefix(4)) : Self.screens
        let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: family == .systemSmall ? 2 : 4)
        LazyVGrid(columns: cols, spacing: 6) {
            ForEach(Array(list.enumerated()), id: \.offset) { _, s in
                Link(destination: s.2.isEmpty ? DCLink.voice : DCLink.open(s.2)) {
                    VStack(spacing: 3) {
                        Text(s.1).font(.system(size: family == .systemSmall ? 24 : 22))
                        Text(s.0).font(DC.font(10, "Bold")).foregroundColor(.white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct ScreensWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastScreens", provider: StaticProvider()) { _ in
            WithFamily { ScreensWidgetView(family: $0) }.dcBackground()
        }
        .configurationDisplayName("الشاشات")
        .description("أيقونة لكل شاشة في التطبيق")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - the prayer bar (all of today's prayers side by side, adhan + iqamah)

struct PrayerBarEntry: TimelineEntry {
    let date: Date
    /// name, adhan, iqamah ("" when none), adhan time, iqamah time
    let rows: [(String, String, String, Date, Date?)]
    let active: Int
    let inIqamah: Bool
}

struct PrayerBarProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerBarEntry { PrayerBarEntry(date: Date(), rows: [], active: -1, inIqamah: false) }
    func getSnapshot(in context: Context, completion: @escaping (PrayerBarEntry) -> Void) {
        Task { completion(Self.entries(await Self.events()).first ?? placeholder(in: context)) }
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerBarEntry>) -> Void) {
        Task {
            let list = Self.entries(await Self.events())
            completion(Timeline(entries: list.isEmpty ? [placeholder(in: context)] : list, policy: .after(Date().addingTimeInterval(list.isEmpty ? 1800 : 6 * 3600))))
        }
    }

    /// the whole day (passed prayers too): the cloud's times, else what the page sent
    static func events() async -> [Cloud.Event] {
        let ev = await Cloud.dayEvents()
        return ev.isEmpty ? await widgetEvents() : ev
    }

    /// one entry now and one at each adhan / iqamah, so the highlighted card moves on by itself
    static func entries(_ ev: [Cloud.Event]) -> [PrayerBarEntry] {
        let now = Date(), cal = Calendar.current
        var out: [PrayerBarEntry] = []
        for m in [now] + ev.map(\.at).filter { $0 > now }.prefix(14) {
            let azan = ev.filter { $0.kind == "azan" && cal.isDate($0.at, inSameDayAs: m) }
            let rows = azan.map { (a: Cloud.Event) -> (String, String, String, Date, Date?) in
                let iq = ev.first { $0.kind == "iqamah" && $0.title == "إقامة " + a.title && cal.isDate($0.at, inSameDayAs: a.at) }?.at
                return (a.title, DCShared.time12(a.at), iq.map(DCShared.time12) ?? "", a.at, iq)
            }
            var active = rows.lastIndex(where: { $0.3 <= m && ($0.4 ?? Date.distantPast) > m }) ?? -1
            let inIq = active >= 0
            if active < 0 { active = rows.firstIndex(where: { $0.3 > m }) ?? -1 }
            out.append(PrayerBarEntry(date: m, rows: rows, active: active, inIqamah: inIq))
        }
        return out
    }
}

struct PrayerBarWidgetView: View {
    let e: PrayerBarEntry

    var body: some View {
        if e.rows.isEmpty {
            EmptyLine(text: "جاري تحميل المواقيت...")
        } else {
            HStack(spacing: 5) {
                ForEach(Array(e.rows.enumerated()), id: \.offset) { i, r in
                    let on = i == e.active
                    let color = on && e.inIqamah ? DC.emerald : DC.blue
                    let passed = r.3 <= e.date && !on
                    VStack(spacing: 3) {
                        Text(r.0).font(DC.font(12, "Bold")).foregroundColor(.white.opacity(passed ? 0.35 : 0.85)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(r.1).font(DC.font(17)).foregroundColor(.white.opacity(passed ? 0.3 : 1)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                        if !r.2.isEmpty {
                            Text("إقامة " + r.2).font(DC.font(9, "Bold")).foregroundColor(DC.emerald.opacity(passed ? 0.35 : 0.85)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        if on {
                            let target: Date = e.inIqamah ? (r.4 ?? r.3) : r.3
                            Text(timerInterval: e.date...max(e.date, target), countsDown: true)
                                .font(DC.font(11)).foregroundColor(color).monospacedDigit().multilineTextAlignment(.center)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(on ? color.opacity(0.22) : Color.white.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(on ? color.opacity(0.6) : .clear, lineWidth: 1))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .widgetURL(DCLink.open("/dashboard"))
        }
    }
}

struct PrayerBarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastPrayerBar", provider: PrayerBarProvider()) { e in
            PrayerBarWidgetView(e: e).dcBackground()
        }
        .configurationDisplayName("شريط الصلوات")
        .description("أوقات صلوات اليوم جنباً إلى جنب مع الإقامة، كما في الرئيسية")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - search (typing / voice happen in the app: iOS widgets have no text box)

struct SearchWidgetView: View {
    var family: WidgetFamily = .systemMedium

    var body: some View {
        VStack(spacing: 10) {
            if family != .systemSmall {
                HStack {
                    Text("البحث في الوسائط").font(DC.font(15)).foregroundColor(.white)
                    Spacer()
                }
            }
            HStack(spacing: 8) {
                Link(destination: DCLink.cmd("/media", "search", "")) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundColor(.white.opacity(0.6))
                        Text(family == .systemSmall ? "بحث" : "ابحث عن فيديو، قارئ، قناة…").font(DC.font(12, "Bold"))
                            .foregroundColor(.white.opacity(0.5)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).frame(height: 44)
                    .background(Capsule().fill(Color.white.opacity(0.1)))
                }
                if family != .systemSmall {
                    Link(destination: DCLink.voice) {
                        Image(systemName: "mic.fill").font(.system(size: 18, weight: .bold)).foregroundColor(DC.emerald)
                            .frame(width: 44, height: 44).background(Circle().fill(DC.emerald.opacity(0.18)))
                    }
                }
            }
            if family == .systemSmall {
                Link(destination: DCLink.voice) {
                    Label("بالصوت", systemImage: "mic.fill").font(DC.font(12, "Bold")).foregroundColor(DC.emerald)
                        .frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(DC.emerald.opacity(0.18)))
                }
            } else {
                HStack(spacing: 6) {
                    chip("القرّاء", DCLink.open("/quran"))
                    chip("الاشتراكات", DCLink.open("/media"))
                    chip("IPTV", DCLink.open("/iptv"))
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func chip(_ t: String, _ u: URL) -> some View {
        Link(destination: u) {
            Text(t).font(DC.font(11, "Bold")).foregroundColor(.white.opacity(0.8)).frame(maxWidth: .infinity).padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.06)))
        }
    }
}

struct SearchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastSearch", provider: StaticProvider()) { _ in
            WithFamily { SearchWidgetView(family: $0) }.dcBackground()
        }
        .configurationDisplayName("البحث")
        .description("ابحث في الوسائط بالكتابة أو بالصوت")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - saved videos / IPTV: pages of cards, a tap plays it in the app

struct CardItem: Identifiable {
    let id: String
    let name: String
    let sub: String
    let image: UIImage?
    let link: URL
}

struct CardsEntry: TimelineEntry {
    let date: Date
    let kind: String  // saved | iptv
    let items: [CardItem]
    let hasPrev: Bool
    let hasNext: Bool
    let pageText: String
}

/// the IPTV favourites bin (the site's JSONBIN_IPTV_FAVS_BIN_ID)
let iptvBin = "69a87b8bd0ea881f40eeec0c"

struct CardsProvider: TimelineProvider {
    let kind: String

    func placeholder(in context: Context) -> CardsEntry { CardsEntry(date: Date(), kind: kind, items: [], hasPrev: false, hasNext: false, pageText: "") }
    func getSnapshot(in context: Context, completion: @escaping (CardsEntry) -> Void) { Task { completion(await entry(context.family)) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<CardsEntry>) -> Void) {
        Task {
            let e = await entry(context.family)
            completion(Timeline(entries: [e], policy: .after(Date().addingTimeInterval(e.items.isEmpty ? 900 : 3 * 3600))))
        }
    }

    static func perPage(_ f: WidgetFamily, _ kind: String) -> Int {
        if kind == "iptv" { return f == .systemLarge ? 9 : 4 }
        return f == .systemLarge ? 4 : 2
    }

    private struct Raw { let id: String; let name: String; let sub: String; let image: String; let link: URL }

    private func raw() async -> [Raw] {
        if kind == "iptv" {
            var list = await Cloud.list(iptvBin, "iptv", maxAge: 6 * 3600)
            if list.isEmpty { list = await Cloud.list(iptvBin, "channels", maxAge: 6 * 3600) }
            return list.compactMap { c -> Raw? in
                let id = "\(c["stream_id"] ?? "")"
                guard !id.isEmpty else { return nil }
                return Raw(id: id, name: c["name"] as? String ?? "", sub: "", image: c["stream_icon"] as? String ?? "", link: DCLink.cmd("/iptv", "iptv", id))
            }
        }
        let m = await Cloud.masterData(maxAge: 3 * 3600)
        return ((m["savedVideos"] as? [[String: Any]]) ?? []).compactMap { v -> Raw? in
            guard let id = v["id"] as? String, !id.isEmpty else { return nil }
            let thumb = v["thumbnail"] as? String ?? ""
            return Raw(id: id, name: v["title"] as? String ?? "", sub: v["channelTitle"] as? String ?? "",
                       image: thumb.isEmpty ? "https://i.ytimg.com/vi/\(id)/mqdefault.jpg" : thumb, link: DCLink.cmd("/media", "play", "v:" + id))
        }
    }

    func entry(_ f: WidgetFamily) async -> CardsEntry {
        let all = await raw()
        let per = Self.perPage(f, kind)
        let pages = max(1, (all.count + per - 1) / per)
        let page = max(0, min(pages - 1, WState.page(kind)))
        var items: [CardItem] = []
        for r in all.dropFirst(page * per).prefix(per) {
            items.append(CardItem(id: r.id, name: r.name, sub: r.sub, image: await Cloud.image(r.image, maxPx: kind == "iptv" ? 120 : 320), link: r.link))
        }
        let from = page * per + 1, to = min(all.count, (page + 1) * per)
        return CardsEntry(date: Date(), kind: kind, items: items, hasPrev: page > 0, hasNext: page < pages - 1,
                          pageText: all.isEmpty ? "" : "\(from)-\(to) / \(all.count)")
    }
}

struct CardsWidgetView: View {
    let e: CardsEntry
    var family: WidgetFamily = .systemMedium

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(e.kind == "iptv" ? "📺 القنوات المفضلة" : "🔖 المحفوظات").font(DC.font(13)).foregroundColor(.white)
                Spacer()
            }
            .environment(\.layoutDirection, .rightToLeft)
            if e.items.isEmpty {
                EmptyLine(text: e.kind == "iptv" ? "جاري تحميل القنوات المفضلة..." : "لا توجد فيديوهات محفوظة")
            } else if e.kind == "iptv" {
                let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: family == .systemLarge ? 3 : 4)
                LazyVGrid(columns: cols, spacing: 6) {
                    ForEach(e.items) { it in
                        Link(destination: it.link) {
                            VStack(spacing: 3) {
                                logo(it).frame(height: family == .systemLarge ? 54 : 46)
                                Text(it.name).font(DC.font(9, "Bold")).foregroundColor(.white.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.6)
                            }
                        }
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                Spacer(minLength: 0)
            } else {
                let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
                LazyVGrid(columns: cols, spacing: 8) {
                    ForEach(e.items) { it in
                        Link(destination: it.link) {
                            VStack(alignment: .trailing, spacing: 3) {
                                ZStack {
                                    Color.white.opacity(0.07)
                                    if let i = it.image { Image(uiImage: i).resizable().scaledToFill() }
                                }
                                .frame(height: 62).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text(it.name).font(DC.font(10, "Bold")).foregroundColor(.white.opacity(0.9)).lineLimit(family == .systemLarge ? 2 : 1)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                PagerButtons(kind: e.kind, hasPrev: e.hasPrev, hasNext: e.hasNext, size: 24)
                Text(e.pageText).font(DC.font(10, "Bold")).foregroundColor(.white.opacity(0.4)).monospacedDigit()
                Spacer()
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .widgetURL(DCLink.open(e.kind == "iptv" ? "/iptv" : "/media"))
    }

    private func logo(_ it: CardItem) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.07))
            if let i = it.image { Image(uiImage: i).resizable().scaledToFit().padding(5) }
            else { Text(String(it.name.prefix(3))).font(DC.font(11)).foregroundColor(.white.opacity(0.6)) }
        }
    }
}

struct SavedWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastSaved", provider: CardsProvider(kind: "saved")) { e in
            WithFamily { CardsWidgetView(e: e, family: $0) }.dcBackground()
        }
        .configurationDisplayName("المحفوظات")
        .description("الفيديوهات المحفوظة فردياً، تُشغَّل بلمسة")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct IptvWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastIptv", provider: CardsProvider(kind: "iptv")) { e in
            WithFamily { CardsWidgetView(e: e, family: $0) }.dcBackground()
        }
        .configurationDisplayName("IPTV")
        .description("قنوات IPTV المفضلة، اضغط على القناة لتبدأ")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

// MARK: - the whole media screen: continue watching, reciters, subscriptions

struct MediaHomeEntry: TimelineEntry {
    let date: Date
    let resume: [CardItem]
    let reciters: [CardItem]
    let channels: [CardItem]
}

struct MediaHomeProvider: TimelineProvider {
    func placeholder(in context: Context) -> MediaHomeEntry { MediaHomeEntry(date: Date(), resume: [], reciters: [], channels: []) }
    func getSnapshot(in context: Context, completion: @escaping (MediaHomeEntry) -> Void) { Task { completion(await Self.entry()) } }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MediaHomeEntry>) -> Void) {
        Task {
            let e = await Self.entry()
            let empty = e.resume.isEmpty && e.reciters.isEmpty && e.channels.isEmpty
            completion(Timeline(entries: [e], policy: .after(Date().addingTimeInterval(empty ? 900 : 3 * 3600))))
        }
    }

    static func entry() async -> MediaHomeEntry {
        let m = await Cloud.masterData(maxAge: 3 * 3600)
        var resume: [CardItem] = []
        for c in ((m["continueWatching"] as? [[String: Any]]) ?? []).prefix(2) {
            guard let v = c["video"] as? [String: Any], let id = v["id"] as? String else { continue }
            let thumb = v["thumbnail"] as? String ?? ""
            resume.append(CardItem(id: id, name: v["title"] as? String ?? "", sub: "",
                                   image: await Cloud.image(thumb.isEmpty ? "https://i.ytimg.com/vi/\(id)/mqdefault.jpg" : thumb, maxPx: 320),
                                   link: DCLink.cmd("/media", "play", "v:" + id)))
        }
        var reciters: [CardItem] = []
        let r = await Cloud.list(Cloud.reciters, "reciters", maxAge: 6 * 3600)
            .sorted { (($0["clickschannel"] as? NSNumber)?.intValue ?? 0) > (($1["clickschannel"] as? NSNumber)?.intValue ?? 0) }
        for x in r.prefix(5) {
            let id = x["channelid"] as? String ?? x["id"] as? String ?? ""
            let name = x["name"] as? String ?? x["channeltitle"] as? String ?? ""
            reciters.append(CardItem(id: id + name, name: name, sub: "", image: await Cloud.image(x["image"] as? String, maxPx: 120),
                                     link: DCLink.cmd("/media", "reciter", id.isEmpty ? name : id)))
        }
        var channels: [CardItem] = []
        let ch = await Cloud.list(Cloud.channels, "channels", maxAge: 6 * 3600)
        let ordered = ch.filter({ ($0["starred"] as? Bool) ?? false }) + ch.filter({ !(($0["starred"] as? Bool) ?? false) })
        for x in ordered.prefix(5) {
            let id = x["channelid"] as? String ?? x["id"] as? String ?? ""
            channels.append(CardItem(id: id, name: x["name"] as? String ?? "", sub: "", image: await Cloud.image(x["image"] as? String, maxPx: 120),
                                     link: DCLink.cmd("/media", "channel", id)))
        }
        return MediaHomeEntry(date: Date(), resume: resume, reciters: reciters, channels: channels)
    }
}

struct MediaHomeWidgetView: View {
    let e: MediaHomeEntry

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            if e.resume.isEmpty && e.reciters.isEmpty && e.channels.isEmpty {
                EmptyLine(text: "جاري تحميل الوسائط...")
            } else {
                if !e.resume.isEmpty {
                    header("استكمال المشاهدة")
                    HStack(spacing: 8) {
                        ForEach(e.resume) { it in
                            Link(destination: it.link) {
                                VStack(alignment: .trailing, spacing: 2) {
                                    ZStack {
                                        Color.white.opacity(0.07)
                                        if let i = it.image { Image(uiImage: i).resizable().scaledToFill() }
                                    }
                                    .frame(height: 58).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    Text(it.name).font(DC.font(9, "Bold")).foregroundColor(.white.opacity(0.85)).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
                if !e.reciters.isEmpty {
                    header("نخبة القرّاء")
                    circles(e.reciters, DC.emerald)
                }
                if !e.channels.isEmpty {
                    header("الاشتراكات")
                    circles(e.channels, DC.yellow)
                }
                Spacer(minLength: 0)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .widgetURL(DCLink.open("/media"))
    }

    private func header(_ t: String) -> some View {
        Text(t).font(DC.font(12)).foregroundColor(.white.opacity(0.9)).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func circles(_ list: [CardItem], _ ring: Color) -> some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(list) { it in
                Link(destination: it.link) {
                    VStack(spacing: 2) {
                        RoundPic(image: it.image, name: it.name, size: 46, fill: true).overlay(Circle().stroke(ring.opacity(0.4), lineWidth: 2))
                        Text(it.name).font(DC.font(9, "Bold")).foregroundColor(.white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

struct MediaHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DriveCastMediaHome", provider: MediaHomeProvider()) { e in
            MediaHomeWidgetView(e: e).dcBackground()
        }
        .configurationDisplayName("الوسائط")
        .description("شاشة الوسائط: استكمال المشاهدة، القرّاء والاشتراكات")
        .supportedFamilies([.systemLarge])
    }
}

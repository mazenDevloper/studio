import Foundation
import SwiftUI

/// The ledger's summary, sent by the ledger page (sync/ledger-sync.js) to the DriveCast server and read here.
struct LedgerData {
    var updatedAt: Date?
    var currency = "ر.ع"
    // today
    var todayLabel = ""
    var from: Double?
    var to: Double?
    var spentToday: Double?
    var plan: Double?
    var vsPlan: Double?
    // the daily budget
    var dailyNormal: Double?
    var dailyToday: Double?
    var daysLeft: Int?
    var until = ""
    var target: Double?
    // the end of the cycle
    var cycleEnd: Double?
    var cycleEndLabel = ""
    var planEnd: Double?
    var salary: Double?
    var afterSalary: Double?
    // spending by category
    var categories: [(name: String, amount: Double)] = []
    var total: Double?
    var count: Int?

    var isEmpty: Bool { from == nil && to == nil && dailyToday == nil && cycleEnd == nil && categories.isEmpty }

    init() {}

    init(json o: [String: Any]) {
        func num(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap { Double($0.replacingOccurrences(of: ",", with: "")) } }
        func dict(_ k: String) -> [String: Any] { o[k] as? [String: Any] ?? [:] }
        if let t = num(o["updatedAt"]) { updatedAt = Date(timeIntervalSince1970: t / 1000) }
        currency = o["currency"] as? String ?? currency
        let t = dict("today")
        todayLabel = t["label"] as? String ?? ""
        from = num(t["from"]); to = num(t["to"]); spentToday = num(t["spent"]); plan = num(t["plan"]); vsPlan = num(t["vsPlan"])
        let d = dict("daily")
        dailyNormal = num(d["normal"]); dailyToday = num(d["today"]); daysLeft = num(d["daysLeft"]).map { Int($0) }
        until = d["until"] as? String ?? ""; target = num(d["target"])
        let c = dict("cycle")
        cycleEnd = num(c["endBalance"]); cycleEndLabel = c["endLabel"] as? String ?? ""; planEnd = num(c["planEnd"])
        salary = num(c["salary"]); afterSalary = num(c["afterSalary"])
        categories = ((o["categories"] as? [[String: Any]]) ?? []).compactMap { x -> (name: String, amount: Double)? in
            guard let n = x["name"] as? String, let a = num(x["amount"]) else { return nil }
            return (name: n, amount: a)
        }.sorted { $0.amount > $1.amount }
        total = num(o["total"]); count = num(o["count"]).map { Int($0) }
    }
}

enum Ledger {
    static let bin = "a87dadfb810dea0d6ca18a42"
    static let url = URL(string: "https://studio.c-p.workers.dev/bin/" + bin)!
    /// the ledger page itself (opened by a tap on a widget / the app's button)
    static let page = URL(string: "https://claude.ai/artifact/GxMZSPB3nD5R9scfwpNkdB")!

    private static var cacheFile: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ledger.json")
    }

    /// The summary: fresh from the server, the last good copy when offline.
    static func load() async -> LedgerData {
        var r = URLRequest(url: url, timeoutInterval: 20)
        r.cachePolicy = .reloadIgnoringLocalCacheData
        if case let (d, res)? = try? await URLSession.shared.data(for: r), (res as? HTTPURLResponse)?.statusCode == 200,
           let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            try? d.write(to: cacheFile)
            return LedgerData(json: o)
        }
        if let d = try? Data(contentsOf: cacheFile), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            return LedgerData(json: o)
        }
        return LedgerData()
    }

    /// The example from the ledger (placeholders and previews).
    static var sample: LedgerData {
        var l = LedgerData()
        l.updatedAt = Date(); l.todayLabel = "الأحد 20 ديسمبر"
        l.from = 453.45; l.to = 446.45; l.spentToday = 7; l.plan = 520; l.vsPlan = -73.55
        l.dailyNormal = 7; l.dailyToday = 3.5; l.daysLeft = 3; l.until = "22 ديسمبر"; l.target = 425
        l.cycleEnd = 414.45; l.cycleEndLabel = "22 ديسمبر"; l.planEnd = 488; l.salary = 773.6; l.afterSalary = 1188.05
        l.categories = [("تسوق", 131.64), ("صيانة السيارة", 64.09), ("مصاريف الزوجة (ثواني)", 63), ("طلبات", 27.29), ("وقود", 25),
                        ("تسوق وبقالة", 19.75), ("مطاعم ومقاهي", 17.65), ("الزوجة والطفلة", 15)]
        l.total = 401.34; l.count = 58
        return l
    }

    static func money(_ v: Double?) -> String {
        guard let v else { return "—" }
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: v)) ?? String(format: "%.2f", v)
    }

    static func ago(_ d: Date?) -> String {
        guard let d else { return "لم تتم المزامنة بعد" }
        let m = Int(Date().timeIntervalSince(d) / 60)
        if m < 1 { return "حُدّث الآن" }
        if m < 60 { return "حُدّث قبل \(m) د" }
        if m < 24 * 60 { return "حُدّث قبل \(m / 60) س" }
        return "حُدّث قبل \(m / 1440) يوم"
    }
}

enum LC {
    static let bg = Color(red: 0.04, green: 0.05, blue: 0.07)
    static let green = Color(red: 0.2, green: 0.83, blue: 0.6)
    static let red = Color(red: 0.97, green: 0.36, blue: 0.36)
    static let blue = Color(red: 0.25, green: 0.6, blue: 1)
    static let gold = Color(red: 0.98, green: 0.78, blue: 0.3)
    static func font(_ s: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size: s, weight: w, design: .rounded) }
}

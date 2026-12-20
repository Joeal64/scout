import Foundation

/// How long a scan has left, learned from the last few scans. Same rules as pace.cjs on Windows; Tests/pace.json checks both.
/// Time isn't spread evenly over the sources, so the bar follows the clock, not the number of sources checked.
struct PaceRun: Codable, Equatable {
    var points: [[Double]]      // [mark, seconds in when the scan first got there]
    var total: Double
}
struct PaceEstimate: Equatable { var left: Double; var percent: Int; var late: Bool }

enum Pace {
    /// `mark` is how far the scan has got, `inMark` how many seconds it has been there.
    static func estimate(_ runs: [PaceRun], mark: Double, inMark: Double, elapsed: Double, shown: Int = 0) -> PaceEstimate? {
        guard !runs.isEmpty else { return nil }
        func middle(_ v: [Double]) -> Double { let s = v.sorted(); return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2 }
        let spans = runs.map { r -> (left: Double, span: Double) in
            let start = r.points.last { $0[0] <= mark }?[1] ?? 0, next = r.points.first { $0[0] > mark }?[1] ?? r.total
            return (max(0, r.total - start - min(inMark, next - start)), next - start)
        }
        let left = middle(spans.map(\.left)), late = inMark > middle(spans.map(\.span)) + 60
        let part = elapsed + left > 0 ? Int(100 * elapsed / (elapsed + left)) : 0
        return PaceEstimate(left: left, percent: min(99, max(shown, part)), late: late)
    }
    /// When a past scan got this far. Used when Scout is opened halfway through one.
    static func usual(_ runs: [PaceRun], mark: Double) -> Double {
        let t = runs.map { r in r.points.last { $0[0] <= mark }?[1] ?? 0 }.sorted()
        return t.isEmpty ? 0 : t[t.count / 2]
    }
    static func words(_ e: PaceEstimate) -> String {
        let m = Int((e.left / 60).rounded())
        var s: String
        if e.left < 45 { s = "less than a minute left" }
        else if m < 60 { s = "about \(max(1, m)) min left" }
        else { let r = Int((e.left / 300).rounded()) * 5; s = "about \(r / 60) hr" + (r % 60 == 0 ? "" : " \(r % 60) min") + " left" }
        if e.late { s = "Taking longer than usual" + (e.left < 45 ? "" : " · " + s) }
        return s.prefix(1).uppercased() + s.dropFirst()
    }
}

/// Watches one scan, works out the time left, and remembers the timings when it finishes.
final class PaceWatch {
    private(set) var saved: [String: [PaceRun]]
    private let file: String
    private var id = "", key = "", points = [[Double]](), elapsed = 0.0, last = Date(), mark = 0.0, since = 0.0, shown = 0, whole = false
    init(file: String) {
        self.file = file
        saved = FileManager.default.contents(atPath: file).flatMap { try? JSONDecoder().decode([String: [PaceRun]].self, from: $0) } ?? [:]
    }
    func reset() { id = "" }
    /// The user cut this scan short, so its timings aren't typical.
    func spoil() { whole = false }
    /// Pass every reading of a running scan. Returns nil while there's no past scan to compare with.
    func observe(id newID: String, key newKey: String, mark m: Double, paused: Bool, stopping: Bool, now: Date = Date()) -> PaceEstimate? {
        let runs = saved[newKey] ?? []
        if id != newID || key != newKey {
            id = newID; key = newKey; mark = m; since = 0; shown = 0; last = now
            whole = m < 5
            elapsed = whole ? 0 : Pace.usual(runs, mark: m)
            points = [[m, elapsed]]
        }
        // A sleeping Mac isn't scanning, so a long gap doesn't count in full.
        let step = min(60, max(0, now.timeIntervalSince(last))); last = now
        if !paused { elapsed += step; since += step }
        if stopping { whole = false }
        if m > mark { mark = m; since = 0; points.append([m, elapsed]) }
        let e = Pace.estimate(runs, mark: mark, inMark: since, elapsed: elapsed, shown: shown)
        shown = e?.percent ?? 0
        return e
    }
    func finish(ok: Bool) {
        defer { id = "" }
        guard !id.isEmpty, ok, whole, elapsed > 5 else { return }
        saved[key] = Array(((saved[key] ?? []) + [PaceRun(points: points, total: elapsed)]).suffix(5))
        try? JSONEncoder().encode(saved).write(to: URL(fileURLWithPath: file), options: .atomic)
    }
}

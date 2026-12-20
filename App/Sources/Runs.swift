// Reads run state (live progress, today's phase) and past runs for both scan modes.
import Foundation

struct Role: Codable, Identifiable, Hashable {
    var id: String { (company ?? "") + (title ?? "") + (url ?? "") }
    var company: String?; var title: String?; var location: String?; var url: String?; var note: String?; var source: String?
    var linkedinUrl: String? = nil; var interest: LinkedInInterest? = nil
    var jobTerms: [String]? = nil
    var contact: String? = nil      // a person named in the job post
    var facts: JobFacts? = nil      // pay, office days, contract and holiday from the post
    var unchecked: Bool? = nil
    var why: [String]? = nil        // reasons it matched, grounded in the posting
    var flags: [String]? = nil      // possible dealbreakers to check (graduation window, work authorisation…)
    var checked: String? = nil      // when Scout last saw the posting live
    var also: [String]? = nil       // other sites listing the same job
}
struct Deadline: Codable, Identifiable, Hashable {
    var id: String { (company ?? "") + (what ?? "") + (due ?? "") }
    var company: String?; var what: String?; var due: String?; var url: String?; var gmail: String?
    /// "assessment" or "application". Older reports leave it out, so it's guessed from the wording.
    var kind: String? = nil
    enum Category: String, CaseIterable { case application = "Application", assessment = "Assessment", interview = "Interview" }
    /// Applications closing, tests to take, and interviews to attend. The wording decides when the report doesn't say.
    var category: Category {
        if kind == "interview" { return .interview }
        if kind == "application" { return .application }
        func has(_ p: String) -> Bool { (what ?? "").range(of: #"\b("# + p + #")\b"#, options: [.regularExpression, .caseInsensitive]) != nil }
        if has("assessments?|tests?|task|assignment|challenge|case study|codility|hackerrank|maptq|aptitude|psychometric|exercise|quiz") { return .assessment }
        if has("interviews?|call|follow[- ]?(?:on|up)|onsite|on-site|screening|superday|panel|hirevue|video") { return .interview }
        return kind == "assessment" ? .assessment : .application
    }
    /// Something you have to turn up for or complete, rather than a closing date.
    var isAssessment: Bool { category != .application }
}
/// A role that was looked at and ruled out, with the reason, so the user can double-check it.
struct Excluded: Codable, Identifiable, Hashable {
    var id: String { (company ?? "") + (title ?? "") + (url ?? "") }
    var company: String?; var title: String?; var location: String?; var url: String?; var reason: String?
}
struct Summary: Codable {
    var date: String?; var lead: String?; var reviewer: String?; var headline: String?
    var roles: [Role]?; var deadlines: [Deadline]?; var errors: [String]?
    var agentProblem: String?, failedAgent: String?
    var excluded: [Excluded]?
}

struct LiveState: Equatable {
    var raw = ""
    var stats = ScanStats()
    var percent = 0
    var phase = "idle"      // idle, scanning, review…, done, done with errors
    var detail = ""         // engine step or progress line
    var pace: PaceEstimate? // time left; `percent` then follows the clock
    var isDone: Bool { phase.hasPrefix("done") }
    var isReview: Bool { phase.contains("review") }
}

struct RunInfo: Identifiable, Hashable {
    var id: String { date }
    var date: String
    var folder: String
    var roles: Int
    var deadlines: Int
    var errors: Int
    var headline: String
}

extension LiveState {
    /// How far the scan has got, in order: searching, then the AI review, then a second review.
    var mark: Double { Double(percent) + (phase.hasPrefix("quick") ? 200 : isReview || stats.reviewing == true ? 100 : 0) }
    /// Fills in the time left while a scan runs, and remembers its timings at the end.
    func timed(_ watch: PaceWatch, _ c: Config, day: String, failed: Bool = false) -> LiveState {
        var s = self
        if phase == "idle" { return s }
        if isDone { watch.finish(ok: !failed && stats.current != "Stopped early"); return s }
        let key = c.usesWorkspace ? "workspace" : ["scan", c.ai.mode, c.ai.second_check ? "twice" : "", c.sources.linkedin ? "linkedin" : ""].filter { !$0.isEmpty }.joined(separator: " ")
        let state = stats.state
        s.pace = watch.observe(id: day, key: key, mark: mark, paused: state == "paused", stopping: state == "stopping")
        if let p = s.pace { s.percent = p.percent }
        return s
    }
}

enum RunStore {
    static func folder(for day: String, _ c: Config) -> String {
        c.usesWorkspace ? "\(c.workspace)/runs/\(day)_full_rescan" : "\(Paths.runs)/\(day)"
    }

    static func summary(for day: String, _ c: Config) -> Summary? {
        guard let d = FileManager.default.contents(atPath: folder(for: day, c) + "/SUMMARY.json") else { return nil }
        return try? JSONDecoder().decode(Summary.self, from: d)
    }

    static func live(_ c: Config, day: String = today()) -> LiveState {
        var s = LiveState()
        if c.usesWorkspace {
            let line = shell("./scan_progress.sh \(day)", in: c.workspace)
            s.raw = line
            if !line.hasPrefix("No run") {
                if let r = line.range(of: #"\d+(?=%)"#, options: .regularExpression) { s.percent = Int(line[r]) ?? 0 }
                s.phase = line.contains("DONE (exit ") ? "done" : "scanning"
            }
        } else if let d = FileManager.default.contents(atPath: folder(for: day, c) + "/progress.json"),
                  let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            s.stats = (try? JSONDecoder().decode(ScanStats.self,from:d)) ?? ScanStats()
            s.percent = j["percent"] as? Int ?? 0
            s.phase = (j["phase"] as? String) == "done" ? "done" : "scanning"
            s.detail = j["phase"] as? String ?? ""
        }
        if let st = try? String(contentsOfFile: statusFile(day, c), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines), !st.isEmpty {
            s.phase = st
            if s.isReview { s.percent = max(s.percent, 100) }
        }
        if c.usesWorkspace {
            s.detail = workspaceMessage(s.raw,phase:s.phase)
            if s.phase == "paused" { s.stats.state = "paused" }
            if s.phase == "stopping" { s.stats.state = "stopping" }
            if s.isDone || s.isReview { s.percent = 100 }
            else if s.phase == "scanning" { s.percent = min(s.percent,99) }
        }
        return s
    }

    static func workspaceMessage(_ line:String,phase:String) -> String {
        if phase.hasPrefix("done") { return phase.contains("errors") ? "Scan finished with warnings" : "Scan complete" }
        if phase == "paused" { return "Scan paused" }
        if phase == "stopping" { return "Saving results so far" }
        if phase.contains("review") {
            let agent = phase.components(separatedBy:": ").last ?? ""
            return (phase.hasPrefix("quick") ? "Second review with " : "Reviewing matches with ") + agent
        }
        if line.contains("DONE (exit ") { return "Job searches finished. Preparing your results." }
        if let page = line.range(of:#"LinkedIn \d+/\d+ pages"#,options:.regularExpression) {
            let counts = line[page].split(whereSeparator:{ !$0.isNumber }).compactMap { Int($0) }
            if counts.count == 2, counts[1] > 0 {
                let current = counts[0], total = counts[1]
                if current > 0 && current < total {
                    return "Checking LinkedIn · \(current) of \(total) pages checked"
                }
                if current == total { return "LinkedIn finished. Checking the remaining results." }
            }
        }
        if line.contains("running:") && line.contains("gradireland") { return "Looking for jobs on GradIreland" }
        if line.contains("running:") && line.contains("workday") { return "Checking jobs on Workday" }
        return "Checking company careers pages and job boards"
    }

    static func statusFile(_ day: String, _ c: Config) -> String {
        c.usesWorkspace ? "\(c.workspace)/runs/\(day)_morning.status" : "\(Paths.runs)/\(day)/status"
    }
    static func errorsFile(_ day: String, _ c: Config) -> String {
        c.usesWorkspace ? "\(c.workspace)/runs/\(day)_morning.errors" : "\(Paths.runs)/\(day)/errors"
    }
    /// True once today's run has started (workspace) or finished well enough to count (built-in).
    static func alreadyRan(_ day: String, _ c: Config) -> Bool {
        if c.usesWorkspace { return FileManager.default.fileExists(atPath: "\(c.workspace)/runs/.morning_\(day)") }
        let dir = "\(Paths.runs)/\(day)"
        return FileManager.default.fileExists(atPath: dir + "/.done") || FileManager.default.fileExists(atPath: dir + "/.active")
    }

    static func errors(_ c: Config) -> [String] {
        let day = today(); var out: [String] = []
        if let e = try? String(contentsOfFile: errorsFile(day, c), encoding: .utf8) {
            out += e.split(separator: ";").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        let dir = folder(for: day, c)
        if let files = try? FileManager.default.contentsOfDirectory(atPath: dir + "/stages") {
            for f in files where f.hasSuffix(".failed") { out.append("Stage \(f.dropLast(7)) failed") }
        }
        return Array(Set(out)).sorted()
    }

    static func history(_ c: Config) -> [RunInfo] {
        let base = c.usesWorkspace ? "\(c.workspace)/runs" : Paths.runs
        let names = (try? FileManager.default.contentsOfDirectory(atPath: base)) ?? []
        let dates = names.compactMap { n -> String? in
            let d = String(n.prefix(10))
            guard d.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil else { return nil }
            return c.usesWorkspace ? (n.hasSuffix("_full_rescan") ? d : nil) : (n == d ? d : nil)
        }
        return Set(dates).sorted(by: >).prefix(60).map { d in
            let s = summary(for: d, c)
            return RunInfo(date: d, folder: folder(for: d, c), roles: s?.roles?.count ?? 0, deadlines: s?.deadlines?.count ?? 0,
                           errors: s?.errors?.count ?? 0, headline: s?.headline ?? "No summary saved")
        }
    }
}

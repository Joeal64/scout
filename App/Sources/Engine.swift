// Built-in scan engine, run as `Scout --scan --data <dir> --date <yyyy-mm-dd>`.
//
// Reads public job-posting APIs, keeps the postings that match the settings and
// writes runs/<date>/{progress.json, results.json, SUMMARY.json, REPORT.md}.
// Native Swift, so a fresh Mac needs nothing else installed.
import Foundation

struct Posting: Codable, Hashable {
    var provider: String; var provider_url: String
    var company: String; var title: String; var location: String; var url: String
    var posted: String?; var remote: Bool; var description: String
}

enum ScanEngine {
    static let userAgent = "Scout/\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev") (+https://github.com/Joeal64/scout)"

    // MARK: networking

    static func getJSON(_ urlString: String, tries: Int = 3) throws -> Any {
        guard let url = URL(string: urlString) else { throw NSError(domain: "Scout", code: 1, userInfo: [NSLocalizedDescriptionKey: "bad URL"]) }
        var lastError: Error = NSError(domain: "Scout", code: 2, userInfo: [NSLocalizedDescriptionKey: "no response"])
        for attempt in 0..<tries {
            var req = URLRequest(url: url, timeoutInterval: 25)
            req.setValue(userAgent, forHTTPHeaderField: "User-Agent"); req.setValue("application/json", forHTTPHeaderField: "Accept")
            let sem = DispatchSemaphore(value: 0)
            var data: Data?; var resp: HTTPURLResponse?; var err: Error?
            URLSession.shared.dataTask(with: req) { d, r, e in data = d; resp = r as? HTTPURLResponse; err = e; sem.signal() }.resume()
            sem.wait()
            if let err { lastError = err; Thread.sleep(forTimeInterval: Double(2 * (attempt + 1))); continue }
            let code = resp?.statusCode ?? 0
            if code == 429 || code >= 500 {
                lastError = NSError(domain: "Scout", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
                Thread.sleep(forTimeInterval: min(60, retryAfter(resp) ?? Double(10 * (attempt + 1)))); continue
            }
            guard (200..<300).contains(code), let data else { throw NSError(domain: "Scout", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"]) }
            return try JSONSerialization.jsonObject(with: data)
        }
        throw lastError
    }

    /// Retry-After can be a number of seconds or an HTTP date.
    static func retryAfter(_ r: HTTPURLResponse?) -> Double? {
        guard let v = r?.value(forHTTPHeaderField: "Retry-After") else { return nil }
        if let s = Double(v) { return s }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f.date(from: v).map { max(0, $0.timeIntervalSinceNow) }
    }

    static func plain(_ html: String?) -> String {
        var s = html ?? ""
        s = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (a, b) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&nbsp;", " ")] { s = s.replacingOccurrences(of: a, with: b) }
        return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    static func day(_ ts: Double?) -> String? {
        guard let ts else { return nil }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date(timeIntervalSince1970: ts))
    }

    // MARK: sources

    static func arbeitnow() throws -> [Posting] {
        var out: [Posting] = []
        for page in 1...3 {
            let d = try getJSON("https://www.arbeitnow.com/api/job-board-api?page=\(page)") as? [String: Any]
            for j in d?["data"] as? [[String: Any]] ?? [] {
                out.append(Posting(provider: "Arbeitnow", provider_url: "https://www.arbeitnow.com", company: j["company_name"] as? String ?? "",
                                   title: j["title"] as? String ?? "", location: j["location"] as? String ?? "", url: j["url"] as? String ?? "",
                                   posted: day(j["created_at"] as? Double), remote: j["remote"] as? Bool ?? false, description: plain(j["description"] as? String)))
            }
            Thread.sleep(forTimeInterval: 1)
        }
        return out
    }

    static func remotive() throws -> [Posting] {
        let d = try getJSON("https://remotive.com/api/remote-jobs?category=software-dev&limit=300") as? [String: Any]
        return (d?["jobs"] as? [[String: Any]] ?? []).map { j in
            Posting(provider: "Remotive", provider_url: "https://remotive.com", company: j["company_name"] as? String ?? "",
                    title: j["title"] as? String ?? "", location: j["candidate_required_location"] as? String ?? "", url: j["url"] as? String ?? "",
                    posted: (j["publication_date"] as? String).map { String($0.prefix(10)) }, remote: true, description: plain(j["description"] as? String))
        }
    }

    static func company(_ c: Company) throws -> [Posting] {
        let name = c.name.isEmpty ? c.board : c.name
        switch c.ats {
        case "greenhouse":
            let d = try getJSON("https://boards-api.greenhouse.io/v1/boards/\(c.board)/jobs?content=true") as? [String: Any]
            return (d?["jobs"] as? [[String: Any]] ?? []).map { j in
                let loc = (j["location"] as? [String: Any])?["name"] as? String ?? ""
                return Posting(provider: "Greenhouse", provider_url: "https://boards.greenhouse.io/\(c.board)", company: name,
                               title: j["title"] as? String ?? "", location: loc, url: j["absolute_url"] as? String ?? "",
                               posted: nil, remote: loc.lowercased().contains("remote"), description: plain(plain(j["content"] as? String)))
            }
        case "lever":
            let d = try getJSON("https://api.lever.co/v0/postings/\(c.board)?mode=json") as? [[String: Any]]
            return (d ?? []).map { j in
                let cat = j["categories"] as? [String: Any]
                let locs = ([cat?["location"] as? String] + ((cat?["allLocations"] as? [String]) ?? []).map { Optional($0) }).compactMap { $0 }
                return Posting(provider: "Lever", provider_url: "https://jobs.lever.co/\(c.board)", company: name,
                               title: j["text"] as? String ?? "", location: Array(Set(locs)).sorted().joined(separator: "; "), url: j["hostedUrl"] as? String ?? "",
                               posted: day((j["createdAt"] as? Double).map { $0 / 1000 }), remote: (j["workplaceType"] as? String) == "remote",
                               description: j["descriptionPlain"] as? String ?? "")
            }
        case "ashby":
            let d = try getJSON("https://api.ashbyhq.com/posting-api/job-board/\(c.board)") as? [String: Any]
            return (d?["jobs"] as? [[String: Any]] ?? []).filter { ($0["isListed"] as? Bool) != false }.map { j in
                let extra = (j["secondaryLocations"] as? [[String: Any]] ?? []).compactMap { $0["location"] as? String }
                return Posting(provider: "Ashby", provider_url: "https://jobs.ashbyhq.com/\(c.board)", company: name,
                               title: j["title"] as? String ?? "", location: ([j["location"] as? String ?? ""] + extra).joined(separator: "; "),
                               url: j["jobUrl"] as? String ?? "", posted: (j["publishedAt"] as? String).map { String($0.prefix(10)) },
                               remote: j["isRemote"] as? Bool ?? false, description: j["descriptionPlain"] as? String ?? "")
            }
        default:
            throw NSError(domain: "Scout", code: 3, userInfo: [NSLocalizedDescriptionKey: "unknown job board type \(c.ats)"])
        }
    }

    // MARK: matching

    /// Whole-word, case-insensitive match, so "ai" does not match "paid".
    static func hasWord(_ text: String, _ words: [String]) -> Bool {
        words.contains { w in
            let p = "(?<![A-Za-z0-9])" + NSRegularExpression.escapedPattern(for: w.lowercased()) + "(?![A-Za-z0-9])"
            return text.lowercased().range(of: p, options: .regularExpression) != nil
        }
    }

    /// Largest years-of-experience figure stated as required (ignores "preferred" / "nice to have").
    static func requiredYears(_ desc: String) -> Int? {
        let re = try! NSRegularExpression(pattern: "(\\d{1,2})\\s*\\+?\\s*(?:-\\s*\\d{1,2}\\s*)?(?:years?|yrs?)(?:'|’)?\\s+(?:of\\s+)?(?:[a-z/ -]{0,40})?experience", options: .caseInsensitive)
        let ns = desc as NSString; var best: Int?
        for m in re.matches(in: desc, range: NSRange(location: 0, length: ns.length)) {
            let ctx = ns.substring(with: NSRange(location: max(0, m.range.location - 40), length: min(ns.length - max(0, m.range.location - 40), m.range.length + 80))).lowercased()
            if ctx.contains("prefer") || ctx.contains("nice to have") || ctx.contains("bonus") || ctx.contains("plus") { continue }
            if let n = Int(ns.substring(with: m.range(at: 1))) { best = max(best ?? 0, n) }
        }
        return best
    }

    /// Returns (keep, note, reason). A reason is given only for near misses: roles whose title fits
    /// but which fail on location or experience, so they are worth listing as "ruled out".
    static func matches(_ p: Posting, _ c: Config) -> (Bool, String?) { let r = check(p, c); return (r.0, r.1) }
    static func check(_ p: Posting, _ c: Config) -> (Bool, String?, String?) {
        if hasWord(p.title, c.title_exclude) { return (false, nil, nil) }
        if !c.title_include.isEmpty && !hasWord(p.title, c.title_include) { return (false, nil, nil) }
        if !c.field_keywords.isEmpty && !hasWord(p.title, c.field_keywords) { return (false, nil, nil) }
        if hasWord(p.location, c.exclude_locations) { return (false, nil, "Location is on your exclude list (\(p.location))") }
        var note: String?
        if !c.locations.isEmpty && !hasWord(p.location, c.locations) {
            guard c.remote_ok && p.remote else { return (false, nil, "Not in your locations (\(p.location.isEmpty ? "location not given" : p.location))") }
            // Keep a remote role only if it names no other country or city, or says it is open worldwide.
            let rest = p.location.lowercased().replacingOccurrences(of: "remote", with: "")
                .replacingOccurrences(of: "[^a-z]", with: "", options: .regularExpression)
            let open = ["anywhere", "worldwide", "global"]
            guard rest.isEmpty || hasWord(p.location, open) else { return (false, nil, "Remote, but only for \(p.location)") }
            if rest.isEmpty { note = "Remote: check which countries can apply" }
        }
        if let y = requiredYears(p.description), y > c.max_years_experience { return (false, nil, "Asks for \(y)+ years of experience (your limit is \(c.max_years_experience))") }
        return (true, note, nil)
    }

    // MARK: run

    static func write(_ obj: Any, _ path: String) {
        guard let d = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? d.write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    static func run(data: String, date: String) -> Int32 {
        let run = "\(data)/runs/\(date)"
        try? FileManager.default.createDirectory(atPath: run, withIntermediateDirectories: true)
        let c = (FileManager.default.contents(atPath: data + "/config.json")).flatMap { try? JSONDecoder().decode(Config.self, from: $0) } ?? Config()

        var plan: [(String, () throws -> [Posting])] = []
        if c.sources.arbeitnow { plan.append(("Arbeitnow", arbeitnow)) }
        if c.sources.remotive { plan.append(("Remotive", remotive)) }
        for co in c.sources.companies where !co.board.isEmpty { plan.append((co.name.isEmpty ? co.board : co.name, { try company(co) })) }
        let total = plan.count + 1
        func progress(_ done: Int, _ phase: String, finished: Bool = false) {
            write(["percent": finished ? 100 : done * 100 / max(total, 1), "phase": finished ? "done" : phase, "done": done, "total": total,
                   "updated": ISO8601DateFormatter().string(from: Date())], run + "/progress.json")
        }

        var postings: [Posting] = [], errors: [String] = []
        for (i, (label, fetch)) in plan.enumerated() {
            progress(i, "checking \(label)")
            do { postings += try fetch() } catch { errors.append("\(label): \(error.localizedDescription)") }
            Thread.sleep(forTimeInterval: 1)
        }

        var seenNow = Set<String>(), kept: [(Posting, String?)] = [], ruledOut: [[String: String]] = []
        for p in postings where !p.url.isEmpty && !seenNow.contains(p.url) {
            let (ok, note, reason) = check(p, c)
            if ok { kept.append((p, note)); seenNow.insert(p.url) }
            else if let reason, ruledOut.count < 40 {
                ruledOut.append(["company": p.company, "title": p.title, "location": p.location, "url": p.url, "reason": reason])
            }
        }
        let seenPath = data + "/seen.json"
        let seenBefore = Set((FileManager.default.contents(atPath: seenPath).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String] }) ?? [])
        // A same-day rerun keeps the roles already in today's summary and adds any new ones.
        let earlier = (FileManager.default.contents(atPath: run + "/SUMMARY.json").flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] })?["roles"] as? [[String: Any]] ?? []
        let earlierURLs = Set(earlier.compactMap { $0["url"] as? String })
        let fresh = kept.filter { !seenBefore.contains($0.0.url) || earlierURLs.contains($0.0.url) }

        write(kept.map { ["provider": $0.0.provider, "provider_url": $0.0.provider_url, "company": $0.0.company, "title": $0.0.title,
                          "location": $0.0.location, "url": $0.0.url, "posted": $0.0.posted ?? "", "remote": $0.0.remote] }, run + "/results.json")
        let state = errors.isEmpty ? "success" : (postings.isEmpty ? "failed" : "partial")
        let summary: [String: Any] = [
            "date": date, "lead": "Scout", "reviewer": "", "state": state,
            "headline": "\(fresh.count) new matching role\(fresh.count == 1 ? "" : "s") from \(postings.count) postings checked",
            "roles": fresh.map { p, note in
                ["company": p.company, "title": p.title, "location": p.location, "url": p.url, "source": "scan",
                 "provider": p.provider, "provider_url": p.provider_url,
                 "note": (["via \(p.provider)"] + (p.posted.map { ["posted \($0)"] } ?? []) + (note.map { [$0] } ?? [])).joined(separator: " · ")] },
            "deadlines": c.deadlines.map { ["company": $0.company ?? "", "what": $0.what ?? "", "due": $0.due ?? "", "url": $0.url ?? ""] },
            "errors": errors,
            "excluded": ruledOut,
        ]
        write(summary, run + "/SUMMARY.json")
        var lines = ["# Scout report - \(date)", "", summary["headline"] as! String, ""]
        lines += fresh.isEmpty ? ["No new matches."] : fresh.map { "- **\($0.0.company)** - \($0.0.title) (\($0.0.location.isEmpty ? "location not given" : $0.0.location)) - \($0.0.url) _(via \($0.0.provider))_" }
        if !errors.isEmpty { lines += ["", "## Sources that failed"] + errors.map { "- \($0)" } }
        try? (lines.joined(separator: "\n") + "\n").write(toFile: run + "/REPORT.md", atomically: true, encoding: .utf8)
        // Only remember roles as seen once the summary that shows them is saved.
        write(Array(seenBefore.union(seenNow)).sorted(), seenPath)
        progress(total, "done", finished: true)
        print(summary["headline"] as! String)
        return state == "failed" ? 2 : 0
    }
}

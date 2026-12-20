// Ready-made company and interview guides. They ship with Scout (Engine/guides.json) and refresh
// from the website once a day, so a role opens with everything filled in and no AI is needed.
// A company without a guide is never guessed from its name: the user can ask their AI instead.
import Foundation

struct InterviewGuide: Codable, Hashable {
    var region: String? = nil
    var role: String?; var match: [String]?
    var by: String?                 // "employer" or "candidates"
    var year: Int?; var takes: String?
    var stages: [[String]]?         // [name, detail]
    var prepare: [String]?; var sources: [String]?
    var reports: Int?               // how many separate candidate accounts were read
    var yours: [[String]]?          // [what to talk about, how to tell it], from the user's own CV

    var origin: String {
        let who = by == "employer" ? "From the employer" : reports.map { $0 > 0 ? "Reported by \($0) candidate\($0 == 1 ? "" : "s")" : "Reported by candidates" } ?? "Reported by candidates"
        return who + (year.map { " · \(String($0))" } ?? "")
    }
}
struct CompanyGuide: Codable {
    var names: [String]; var boards: [String]?; var summary: String?; var website: String?; var jobs: String?
    var credit: String?; var shared: Bool?; var interviews: [InterviewGuide]?

    /// The interview guide for this job title first, then the rest. Nil when none of them fits.
    func interviews(for title: String, location:String = "") -> (best: InterviewGuide?, others: [InterviewGuide]) {
        let all = (interviews ?? []).filter { $0.region == nil || ($0.region == "Ireland" && InterviewPractice.ireland(location)) }
        let best = all.first { ScanEngine.hasWord(title, $0.match ?? []) } ?? all.first { ($0.match ?? []).isEmpty }
        return (best, all.filter { $0 != best })
    }
}

enum Guides {
    struct File: Codable { var version: Int; var updated: String; var companies: [String: CompanyGuide] }
    static let site = URL(string: "https://usescout.pages.dev/guides.json")!
    static var bundled = (Bundle.main.resourcePath ?? "") + "/Engine/guides.json"
    static var saved: String { Paths.support + "/guides.json" }
    private static var loaded: File?

    static func read(_ path: String) -> File? {
        FileManager.default.contents(atPath: path).flatMap { try? JSONDecoder().decode(File.self, from: $0) }.flatMap { $0.version == 1 ? $0 : nil }
    }
    /// Whichever copy is newer: the one inside the app or the one downloaded since.
    static var file: File? {
        if loaded == nil { loaded = [read(bundled), read(saved)].compactMap { $0 }.max { $0.updated < $1.updated } }
        return loaded
    }
    static func reload() { loaded = nil }

    static func key(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: #"\([^)]*\)|\b(inc|llc|ltd|limited|plc|gmbh|se|ag|corporation|corp|holdings)\b\.?"#, with: "", options: .regularExpression)
            .filter { $0.isLetter || $0.isNumber }
    }
    /// Finds a company by name. Names that several companies share also need the job to be on that company's own board or website.
    static func find(_ company: String?, url: String?) -> (name: String, guide: CompanyGuide)? {
        guard let file, let company, !key(company).isEmpty else { return nil }
        let k = key(company), link = (url ?? "").lowercased()
        func onItsBoard(_ g: CompanyGuide) -> Bool {
            let site = g.website.flatMap { URL(string: $0)?.host?.replacingOccurrences(of: "www.", with: "") } ?? ""
            return (!site.isEmpty && URL(string: link)?.host?.hasSuffix(site) == true)
                || (g.boards ?? []).contains { b in
                    let id = b.split(separator: "/", maxSplits: 1).last.map { $0.lowercased() } ?? ""
                    return link.contains("/\(id)/") || link.contains("for=\(id)&") || (b.hasPrefix("workday/") && link.contains(id.split(separator: "/")[0] + ".myworkdayjobs.com"))
                }
        }
        return file.companies.first { _, g in g.names.contains { key($0) == k } && (g.shared != true || onItsBoard(g)) }.map { ($0.key, $0.value) }
    }

    /// Asks the website for newer guides at most once a day. Nothing about the user is sent.
    static func refresh() {
        let d = UserDefaults.standard
        guard ProcessInfo.processInfo.environment["SCOUT_DATA"] == nil, d.string(forKey: "guidesChecked") != today() else { return }
        URLSession.shared.dataTask(with: URLRequest(url: site, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 30)) { data, r, _ in
            guard let data, data.count < 8_000_000, (r as? HTTPURLResponse)?.statusCode == 200, let new = try? JSONDecoder().decode(File.self, from: data), new.version == 1, new.companies.count > 50 else { return }
            try? data.write(to: URL(fileURLWithPath: saved), options: .atomic)
            DispatchQueue.main.async { d.set(today(), forKey: "guidesChecked"); reload() }
        }.resume()
    }

    // MARK: your own CV

    /// Lines of the CV that fit this job best, picked on this computer. Each comes with the skills it shares.
    static func fromCV(_ cv: String, role: Role, guide: InterviewGuide?) -> [(line: String, shared: [String])] {
        let wanted = Set(role.jobTerms ?? []).union(CVTailor.tokens(([role.title ?? ""] + (guide?.prepare ?? []) + (guide?.stages ?? []).flatMap { $0 }).joined(separator: " ")))
        let dull: Set<String> = ["communication", "leadership", "management", "project", "product", "research", "support", "customer", "engineering", "software", "data", "machine", "learning", "testing", "analysis", "design"]
        return cv.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { l in ["-", "•", "*", "–"].contains { l.hasPrefix($0) } && l.count > 30 }
            .map { l -> (line: String, shared: [String], score: Int) in
                let s = CVTailor.tokens(l).intersection(wanted)
                return (l.trimmingCharacters(in: CharacterSet(charactersIn: "-•*– ")), s.sorted(), s.reduce(0) { $0 + (dull.contains($1) ? 1 : 3) })
            }.filter { $0.score > 0 }.sorted { $0.score > $1.score }.prefix(3).map { ($0.line, $0.shared) }
    }
    /// The CV as the AI gets it: no name, email, phone, links or address lines.
    static func anonymous(_ cv: String) -> String {
        var lines = cv.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if let first = lines.first, first.count < 60, !first.contains(":") { lines.removeFirst() }
        return lines.filter { $0.range(of: #"@|https?://|www\.|linkedin\.com|github\.com|\+?\d[\d ()-]{8,}\d|\b[A-Z]{1,2}\d[A-Z\d]? ?\d[A-Z]{2}\b"#, options: .regularExpression) == nil }.joined(separator: "\n").prefix(9000).description
    }

    // MARK: links that work for any company

    static func search(_ q: String) -> String {
        var u = URLComponents(string: "https://www.google.com/search")!
        u.queryItems = [URLQueryItem(name: "q", value: q)]; return u.url!.absoluteString
    }
    static func glassdoor(_ company: String, _ title: String) -> String { search("site:glassdoor.com/Interview \"\(company)\" \(title) interview") }
    static func reddit(_ company: String) -> String { search("site:reddit.com \"\(company)\" interview process") }

    /// A named person's address in a job post. Shared inboxes and accessibility contacts aren't recruiters.
    static func contact(_ text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: #"\b[a-z]{2,}[._-][a-z]{2,}@[a-z0-9-]+(\.[a-z0-9-]+)+\b"#, options: .caseInsensitive) else { return nil }
        let ns = text as NSString
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let start = max(0, m.range.location - 90), around = ns.substring(with: NSRange(location: start, length: min(ns.length - start, m.range.length + 110))).lowercased()
            let mail = ns.substring(with: m.range)
            if around.range(of: "accommodat|accessib|adjustment|disabilit|privacy|gdpr|data protection|fraud|scam|security|unsolicited|agenc", options: .regularExpression) != nil { continue }
            if mail.lowercased().range(of: #"^(talent|people|human|early|hr|recruit\w*|careers?|jobs?|hiring|customer|no|data|info|press|student|graduate|team|work|join)[._-]|[._-](team|jobs?|careers?|recruit\w*|hr|talent|support|reply|resources|acquisition)@"#, options: .regularExpression) != nil { continue }
            return mail
        }
        return nil
    }
}

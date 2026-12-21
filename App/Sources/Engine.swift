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
    var linkedinLabel:String? = nil
    var closes: String? = nil        // application closing date, when the site gives one
}

enum ScanEngine {
    static let userAgent = "Scout/\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev") (+https://github.com/Joeal64/scout)"

    // MARK: networking

    static func getJSON(_ urlString: String, tries: Int = 3, post: [String: Any]? = nil) throws -> Any {
        guard let url = URL(string: urlString) else { throw NSError(domain: "Scout", code: 1, userInfo: [NSLocalizedDescriptionKey: "bad URL"]) }
        var lastError: Error = NSError(domain: "Scout", code: 2, userInfo: [NSLocalizedDescriptionKey: "no response"])
        for attempt in 0..<tries {
            if ScanSession.active?.checkpoint() == false { throw CancellationError() }
            var req = URLRequest(url: url, timeoutInterval: 25)
            req.setValue(userAgent, forHTTPHeaderField: "User-Agent"); req.setValue("application/json", forHTTPHeaderField: "Accept")
            if let post {
                req.httpMethod = "POST"; req.httpBody = try JSONSerialization.data(withJSONObject: post)
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
            let sem = DispatchSemaphore(value: 0)
            var data: Data?; var resp: HTTPURLResponse?; var err: Error?
            URLSession.shared.dataTask(with: req) { d, r, e in data = d; resp = r as? HTTPURLResponse; err = e; sem.signal() }.resume()
            sem.wait()
            if let err { lastError = err; if attempt + 1 < tries { _ = ScanSession.wait(Double(2 * (attempt + 1)), "Connection failed. Waiting to retry") }; continue }
            let code = resp?.statusCode ?? 0
            if code == 429 || code >= 500 {
                lastError = NSError(domain: "Scout", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
                if attempt + 1 < tries { _ = ScanSession.wait(min(60, retryAfter(resp) ?? Double(10 * (attempt + 1))), "Board unavailable. Waiting to retry") }; continue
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
        for (a, b) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&nbsp;", " "), ("&pound;", "£"), ("&euro;", "€"), ("&ndash;", "–"), ("&mdash;", "—"), ("&rsquo;", "’")] { s = s.replacingOccurrences(of: a, with: b) }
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
        let d = try getJSON("https://remotive.com/api/remote-jobs?limit=300") as? [String: Any]
        return (d?["jobs"] as? [[String: Any]] ?? []).map { j in
            Posting(provider: "Remotive", provider_url: "https://remotive.com", company: j["company_name"] as? String ?? "",
                    title: j["title"] as? String ?? "", location: j["candidate_required_location"] as? String ?? "", url: j["url"] as? String ?? "",
                    posted: (j["publication_date"] as? String).map { String($0.prefix(10)) }, remote: true, description: plain(j["description"] as? String))
        }
    }

    // Open remote-job feeds. Each is a public JSON API that allows automated reads.
    static func remoteok() throws -> [Posting] {
        let d = try getJSON("https://remoteok.com/api") as? [[String: Any]] ?? []
        return d.dropFirst().map { j in
            Posting(provider: "RemoteOK", provider_url: "https://remoteok.com", company: j["company"] as? String ?? "",
                    title: j["position"] as? String ?? "", location: j["location"] as? String ?? "Remote", url: j["url"] as? String ?? "",
                    posted: (j["date"] as? String).map { String($0.prefix(10)) }, remote: true, description: plain(j["description"] as? String))
        }
    }
    static func himalayas() throws -> [Posting] {
        var out: [Posting] = []
        for offset in stride(from: 0, to: 300, by: 20) {   // the API returns at most 20 per page
            let d = try getJSON("https://himalayas.app/jobs/api?limit=20&offset=\(offset)") as? [String: Any]
            let jobs = d?["jobs"] as? [[String: Any]] ?? []
            for j in jobs {
                let locs = (j["locationRestrictions"] as? [String]) ?? []
                out.append(Posting(provider: "Himalayas", provider_url: "https://himalayas.app", company: j["companyName"] as? String ?? "",
                                   title: j["title"] as? String ?? "", location: locs.isEmpty ? "Remote" : "Remote (" + locs.joined(separator: ", ") + ")",
                                   url: j["applicationLink"] as? String ?? j["guid"] as? String ?? "",
                                   posted: (j["pubDate"] as? Double).flatMap { day($0) }, remote: true, description: plain(j["description"] as? String)))
            }
            if jobs.count < 20 { break }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return out
    }
    static func jobicy() throws -> [Posting] {
        let d = try getJSON("https://jobicy.com/api/v2/remote-jobs?count=100") as? [String: Any]
        return (d?["jobs"] as? [[String: Any]] ?? []).map { j in
            Posting(provider: "Jobicy", provider_url: "https://jobicy.com", company: j["companyName"] as? String ?? "",
                    title: plain(j["jobTitle"] as? String), location: "Remote (" + (j["jobGeo"] as? String ?? "anywhere") + ")", url: j["url"] as? String ?? "",
                    posted: (j["pubDate"] as? String).map { String($0.prefix(10)) }, remote: true, description: plain(j["jobDescription"] as? String))
        }
    }
    /// Simplify's public new-grad list on GitHub: hand-checked entry-level roles, updated daily.
    static func simplify() throws -> [Posting] {
        let d = try getJSON("https://raw.githubusercontent.com/SimplifyJobs/New-Grad-Positions/dev/.github/scripts/listings.json") as? [[String: Any]] ?? []
        return d.filter { ($0["active"] as? Bool) == true && ($0["is_visible"] as? Bool ?? true) }.map { j in
            let locs = (j["locations"] as? [String]) ?? []
            var notes: [String] = []
            if let sp = j["sponsorship"] as? String, sp.localizedCaseInsensitiveContains("not") { notes.append("Sponsorship: \(sp)") }
            return Posting(provider: "Simplify new-grad list", provider_url: "https://github.com/SimplifyJobs/New-Grad-Positions", company: j["company_name"] as? String ?? "",
                           title: j["title"] as? String ?? "", location: locs.joined(separator: "; "), url: j["url"] as? String ?? "",
                           posted: day(j["date_posted"] as? Double), remote: locs.contains { $0.localizedCaseInsensitiveContains("remote") },
                           description: notes.joined(separator: ". "))
        }
    }
    static func workingnomads() throws -> [Posting] {
        let d = try getJSON("https://www.workingnomads.com/api/exposed_jobs/") as? [[String: Any]] ?? []
        return d.map { j in
            Posting(provider: "Working Nomads", provider_url: "https://www.workingnomads.com", company: j["company_name"] as? String ?? "",
                    title: j["title"] as? String ?? "", location: j["location"] as? String ?? "Remote", url: j["url"] as? String ?? "",
                    posted: (j["pub_date"] as? String).map { String($0.prefix(10)) }, remote: true, description: plain(j["description"] as? String))
        }
    }

    /// GradIreland: the site's own sitemap, then the details of listings whose link fits your search. Newest first.
    static func gradireland(_ c: Config) throws -> [Posting] {
        let map = try getText("https://gradireland.com/sitemap-0.xml")
        let slugs = Set(map.components(separatedBy: "<loc>https://gradireland.com/jobs/").dropFirst().compactMap { $0.components(separatedBy: "<").first })
        func number(_ s: String) -> Int { Int(s.components(separatedBy: "-").last ?? "") ?? 0 }
        let words = c.field_keywords.isEmpty ? c.title_include : c.field_keywords
        let wanted = slugs.filter { s in number(s) > 0 && (words.isEmpty || hasWord(s.replacingOccurrences(of: "-", with: " "), words)) }.sorted { number($0) > number($1) }.prefix(120)
        var out: [Posting] = [], failed = 0
        for slug in wanted {
            guard ScanSession.active?.checkpoint() != false else { break }
            guard let safe = slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                  let d = try? getJSON("https://gradireland.com/page-data/jobs/\(safe)/page-data.json", tries: 1) as? [String: Any],
                  let j = ((d["result"] as? [String: Any])?["data"] as? [String: Any])?["opportunity"] as? [String: Any] else {
                failed += 1; if failed >= 8 && out.isEmpty { throw NSError(domain: "Scout", code: 5, userInfo: [NSLocalizedDescriptionKey: "GradIreland didn't answer"]) }
                continue
            }
            Thread.sleep(forTimeInterval: 0.25)
            let r = j["relationships"] as? [String: Any] ?? [:]
            let closes = (j["field_application_deadline"] as? String).map { String($0.prefix(10)) }
            if let closes, closes < today() { continue }
            let types = (r["field_opportunity_type"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
            if types == ["Internship"], c.profile.level != "student", !c.big_firm_internships { continue }
            let cities = (r["field_city"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
                + (r["field_address"] as? [[String: Any]] ?? []).compactMap { $0["field_city_label"] as? String }
            let org = (r["field_organisation"] as? [String: Any])?["title"] as? String ?? j["field_source_organisation_name"] as? String ?? ""
            let link = ((j["field_application_url"] as? [String: Any])?["uri"] as? String).flatMap { $0.hasPrefix("https://") ? $0 : nil }
            let page = "https://gradireland.com/jobs/\(slug)"
            let title = j["title"] as? String ?? ""
            // Places abroad are written "City - Country". Anything else on GradIreland is in Ireland, North or South.
            let named = cities.isEmpty ? [j["field_location"] as? String ?? ""].filter { !$0.isEmpty } : Array(Set(cities)).sorted()
            let place = (named + (named.contains { $0.contains(" - ") } ? [] : ["Ireland"])).joined(separator: "; ")
            // Employers' home pages aren't much use as an apply link, so only keep links that go to a page.
            let deep = link.flatMap { URL(string: $0) }.map { $0.path.count > 1 || $0.query != nil } ?? false
            out.append(Posting(provider: "GradIreland", provider_url: page, company: org, title: title, location: place, url: deep ? link! : page,
                               posted: (j["created"] as? String).map { String($0.prefix(10)) }, remote: ((r["field_location_type"] as? [String: Any])?["label"] as? String ?? "").localizedCaseInsensitiveContains("remote"),
                               description: plain((j["body"] as? [String: Any])?["processed"] as? String), closes: closes))
        }
        return out
    }
    static func getText(_ link: String) throws -> String {
        guard let url = URL(string: link) else { throw URLError(.badURL) }
        var req = URLRequest(url: url, timeoutInterval: 30); req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let sem = DispatchSemaphore(value: 0); var text: String?, code = 0
        URLSession.shared.dataTask(with: req) { d, r, _ in code = (r as? HTTPURLResponse)?.statusCode ?? 0; text = d.map { String(decoding: $0, as: UTF8.self) }; sem.signal() }.resume(); sem.wait()
        guard code == 200, let text else { throw NSError(domain: "Scout", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"]) }
        return text
    }

    static var workdayBlocks = 0

    /// Workday career sites, read through the same public feed their own page uses. The board id is "tenant.wd1/Site".
    /// Goes gently: a few searches per company, no retries, and it skips the rest after three refusals.
    static func workday(_ board: String, _ name: String, _ c: Config) throws -> [Posting] {
        func fail(_ m: String) -> NSError { NSError(domain: "Scout", code: 4, userInfo: [NSLocalizedDescriptionKey: m]) }
        let parts = board.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2, parts[0].range(of: #"^[A-Za-z0-9_-]+\.wd\d+$"#, options: .regularExpression) != nil,
              parts[1].range(of: #"^[A-Za-z0-9_-]+$"#, options: .regularExpression) != nil else { throw fail("the board id should look like company.wd1/Careers") }
        guard workdayBlocks < 3 else { throw fail("skipped, because Workday is limiting requests right now") }
        // "Visa (early careers)" and "Visa" are the same employer, so the same role isn't listed twice.
        let name = name.replacingOccurrences(of: #" \(.*\)$"#, with: "", options: .regularExpression)
        let host = "https://\(parts[0]).myworkdayjobs.com", api = "\(host)/wday/cxs/\(parts[0].split(separator: ".")[0])/\(parts[1])"
        func call(_ path: String, _ body: [String: Any]?) throws -> [String: Any] {
            do {
                let d = try getJSON(api + path, tries: 1, post: body) as? [String: Any]
                Thread.sleep(forTimeInterval: 0.4); workdayBlocks = 0
                return d ?? [:]
            } catch { if [403, 429].contains((error as NSError).code) { workdayBlocks += 1 }; throw error }
        }
        var rows: [[String: Any]] = [], seen = Set<String>()
        @discardableResult func page(_ text: String, _ offset: Int) throws -> Int {
            let d = try call("/jobs", ["appliedFacets": [String: String](), "limit": 20, "offset": offset, "searchText": text])
            rows += (d["jobPostings"] as? [[String: Any]] ?? []).filter { seen.insert($0["externalPath"] as? String ?? "").inserted }
            return d["total"] as? Int ?? 0
        }
        let total = try page("", 0)
        do {
            if total <= 100 { for o in stride(from: 20, to: total, by: 20) { try page("", o) } }
            else { for w in (c.title_include.isEmpty ? c.field_keywords : c.title_include).prefix(4) { if try page(w, 0) > 20 { try page(w, 20) } } }
        } catch { if rows.isEmpty { throw error } }
        var anywhere = c; anywhere.locations = []; anywhere.exclude_locations = []
        var details = 0, stopped = false
        return rows.compactMap { j in
            guard let path = j["externalPath"] as? String, !path.isEmpty else { return nil }
            var p = Posting(provider: "Workday", provider_url: "\(host)/\(parts[1])", company: name, title: j["title"] as? String ?? "",
                            location: j["locationsText"] as? String ?? "", url: "\(host)/\(parts[1])\(path)", posted: workdayDate(j["postedOn"] as? String),
                            remote: (j["remoteType"] as? String ?? "").localizedCaseInsensitiveContains("remote"), description: "")
            // The list says things like "2 Locations", so read the posting itself when the title fits.
            if !stopped, details < 15, check(p, anywhere).0 {
                details += 1
                do {
                    let info = try call(path, nil)["jobPostingInfo"] as? [String: Any]
                    let country = (info?["country"] as? [String: Any])?["descriptor"] as? String
                    let all = [info?["location"] as? String] + (info?["additionalLocations"] as? [String] ?? []).map { Optional($0) } + [country]
                    let places = all.compactMap { $0 }.filter { !$0.isEmpty }
                    if !places.isEmpty { p.location = places.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: "; ") }
                    p.description = plain(plain(info?["jobDescription"] as? String))
                } catch { stopped = true }
            }
            return p
        }
    }
    /// "Posted Today", "Posted 4 Days Ago" or "Posted 30+ Days Ago" as a date. 30+ counts as older than a month.
    static func workdayDate(_ text: String?, now: Date = Date()) -> String? {
        guard let t = text?.lowercased() else { return nil }
        let days = t.contains("today") ? 0 : t.contains("yesterday") ? 1 : t.contains("30+") ? 31 : t.range(of: #"\d+"#, options: .regularExpression).flatMap { Int(t[$0]) }
        return days.map { ISO8601DateFormatter.dayOnly.string(from: now.addingTimeInterval(Double(-$0) * 86400)) }
    }

    static func company(_ c: Company, _ prefs: Config = Config()) throws -> [Posting] {
        let name = c.name.isEmpty ? c.board : c.name
        switch c.ats {
        case "greenhouse":
            let d = try getJSON("https://boards-api.greenhouse.io/v1/boards/\(c.board)/jobs?content=true") as? [String: Any]
            return (d?["jobs"] as? [[String: Any]] ?? []).map { j in
                let loc = (j["location"] as? [String: Any])?["name"] as? String ?? ""
                return Posting(provider: "Greenhouse", provider_url: "https://boards.greenhouse.io/\(c.board)", company: name,
                               title: j["title"] as? String ?? "", location: loc, url: j["absolute_url"] as? String ?? "",
                               posted: ((j["first_published"] as? String) ?? (j["updated_at"] as? String)).map { String($0.prefix(10)) },
                               remote: loc.lowercased().contains("remote"), description: plain(plain(j["content"] as? String)))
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
        case "smartrecruiters":
            let list = "https://api.smartrecruiters.com/v1/companies/\(c.board)/postings?limit=100"
            var rows: [[String: Any]] = [], ids = Set<String>(), total = 0
            func read(_ query: String, pages: Int) throws {
                for n in 0..<pages {
                    let d = try getJSON(list + query + "&offset=\(n * 100)") as? [String: Any]
                    let page = d?["content"] as? [[String: Any]] ?? []
                    total = d?["totalFound"] as? Int ?? 0
                    rows += page.filter { ids.insert($0["id"] as? String ?? "").inserted }
                    if page.count < 100 { break }
                    Thread.sleep(forTimeInterval: 0.3)
                }
            }
            try read("", pages: 1)
            // Some employers list thousands of jobs, so search those by level word instead of reading everything.
            if total > 1000 && !prefs.title_include.isEmpty {
                for w in prefs.title_include.prefix(8) { try read("&q=" + (w.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? w), pages: 4) }
            } else if total > 100 { try read("", pages: 10) }
            var details = 0
            return rows.map { j in
                let loc = j["location"] as? [String: Any], id = j["id"] as? String ?? ""
                var p = Posting(provider: "SmartRecruiters", provider_url: "https://careers.smartrecruiters.com/\(c.board)", company: name,
                                title: j["name"] as? String ?? "", location: loc?["fullLocation"] as? String ?? loc?["city"] as? String ?? "",
                                url: "https://jobs.smartrecruiters.com/\(c.board)/\(id)", posted: (j["releasedDate"] as? String).map { String($0.prefix(10)) },
                                remote: loc?["remote"] as? Bool ?? false, description: "")
                // The list has no descriptions, so read them only for roles that already match.
                if details < 20, check(p, prefs).0 {
                    details += 1
                    let d = try? getJSON("https://api.smartrecruiters.com/v1/companies/\(c.board)/postings/\(id)", tries: 1) as? [String: Any]
                    let parts = (d?["jobAd"] as? [String: Any])?["sections"] as? [String: Any] ?? [:]
                    p.description = plain(parts.keys.sorted().compactMap { (parts[$0] as? [String: Any])?["text"] as? String }.joined(separator: " "))
                }
                return p
            }
        case "workday": return try workday(c.board, name, prefs)
        case "workable":
            let d = try getJSON("https://apply.workable.com/api/v1/widget/accounts/\(c.board)?details=true") as? [String: Any]
            return (d?["jobs"] as? [[String: Any]] ?? []).map { j in
                Posting(provider: "Workable", provider_url: "https://apply.workable.com/\(c.board)", company: name, title: j["title"] as? String ?? "",
                        location: ["city", "state", "country"].compactMap { j[$0] as? String }.filter { !$0.isEmpty }.joined(separator: ", "),
                        url: j["url"] as? String ?? "", posted: (j["published_on"] as? String).map { String($0.prefix(10)) },
                        remote: j["telecommuting"] as? Bool ?? false, description: plain(j["description"] as? String))
            }
        default:
            throw NSError(domain: "Scout", code: 3, userInfo: [NSLocalizedDescriptionKey: "unknown job board type \(c.ats)"])
        }
    }

    /// Optional LinkedIn source (off by default). Uses LinkedIn's public job-search pages, slowly:
    /// 8 s between pages, longer waits when rate-limited, and it stops early rather than retrying forever.
    static func linkedinPlace(_ c: Config) -> String {
        c.sources.linkedin_location.isEmpty ? c.locations.first { $0.lowercased() != "remote" } ?? "Worldwide" : c.sources.linkedin_location
    }
    static func linkedin(_ c: Config) throws -> [Posting] {
        let level = c.title_include.first ?? ""
        let queries = (c.field_keywords.isEmpty ? [""] : Array(c.field_keywords.prefix(3))).map { "\(level) \($0)".trimmingCharacters(in: .whitespaces) }
        let tpr = c.posted_within_days > 0 ? "&f_TPR=r\(c.posted_within_days * 86400)" : ""
        var out: [Posting] = [], seen = Set<String>(), limited = 0
        for q in queries {
            for start in [0, 25] {
                var comps = URLComponents(string: "https://www.linkedin.com/jobs-guest/jobs/api/seeMoreJobPostings/search")!
                comps.queryItems = [.init(name: "keywords", value: q), .init(name: "location", value: linkedinPlace(c)), .init(name: "start", value: String(start))]
                guard let url = URL(string: comps.url!.absoluteString + tpr) else { continue }
                var html: String?
                for attempt in 0..<4 {
                    var req = URLRequest(url: url, timeoutInterval: 25); req.setValue("Mozilla/5.0 (Macintosh) Scout", forHTTPHeaderField: "User-Agent")
                    let sem = DispatchSemaphore(value: 0); var data: Data?; var code = 0
                    URLSession.shared.dataTask(with: req) { d, r, _ in data = d; code = (r as? HTTPURLResponse)?.statusCode ?? 0; sem.signal() }.resume(); sem.wait()
                    if code == 200 { html = data.map { String(decoding: $0, as: UTF8.self) }; break }
                    if code == 403 { throw NSError(domain: "Scout", code: 403, userInfo: [NSLocalizedDescriptionKey: "LinkedIn blocked the scan for now. Try again later."]) }
                    if (code == 429 || code == 999) && attempt < 3 { limited += 1; let w = [45, 90, 180][attempt]; guard ScanSession.wait(Double(w), "LinkedIn limited requests. Waiting \(w) seconds") else { return out }; continue }
                    if code == 429 || code == 999 { limited += 1 }
                    break
                }
                guard let html else {
                    if limited >= 3 { throw NSError(domain: "Scout", code: 429, userInfo: [NSLocalizedDescriptionKey: "LinkedIn rate-limited the scan, so results are partial. Try again later."]) }
                    continue
                }
                for card in html.components(separatedBy: "<li").dropFirst() {
                    func grab(_ pattern: String) -> String? {
                        guard let r = card.range(of: pattern, options: .regularExpression) else { return nil }
                        let m = String(card[r]); guard let a = m.firstIndex(of: ">") ?? m.firstIndex(of: "\""), let b = m.lastIndex(of: "<") ?? m.lastIndex(of: "\"") , a < b else { return nil }
                        return plain(String(m[m.index(after: a)..<b]))
                    }
                    guard let link = card.range(of: #"https://[a-z]+\.linkedin\.com/jobs/view/[^"?]+"#, options: .regularExpression).map({ String(card[$0]) }),
                          !seen.contains(link) else { continue }
                    seen.insert(link)
                    let title = grab(#"base-search-card__title[^>]*>[^<]+<"#) ?? ""
                    let company = grab(#"base-search-card__subtitle[^>]*>\s*(<a[^>]*>)?[^<]+<"#) ?? ""
                    let location = grab(#"job-search-card__location[^>]*>[^<]+<"#) ?? ""
                    let posted = card.range(of: #"datetime="\d{4}-\d{2}-\d{2}"#, options: .regularExpression).map { String(card[$0].suffix(10)) }
                    out.append(Posting(provider: "LinkedIn", provider_url: "https://www.linkedin.com/jobs", company: company, title: title, location: location,
                                       url: link, posted: posted, remote: location.lowercased().contains("remote"), description: "", linkedinLabel:c.sources.linkedin_counts ? LinkedInInterest.card(String(card)) : nil))
                }
                guard ScanSession.wait(8,"LinkedIn · waiting 8 seconds before the next page") else { return out }
            }
        }
        return out
    }

    /// "We're hiring 10 graduates" → 10. Only numbers the posting states.
    static func openings(_ desc: String) -> Int? {
        let p = #"(?:hiring|recruiting|looking for|taking on|filling|offering|have)\s+(?:up to\s+|around\s+|approximately\s+)?(\d{1,3})\s+(?:new\s+)?(?:graduates?|engineers?|people|positions?|roles?|openings?|places?|vacancies|developers?|interns?|hires?|analysts?)|(\d{1,3})\s+(?:open\s+)?(?:positions|openings|vacancies|places)\s+(?:available|open)"#
        guard let re = try? NSRegularExpression(pattern: p, options: .caseInsensitive),
              let m = re.firstMatch(in: desc, range: NSRange(desc.startIndex..., in: desc)) else { return nil }
        for i in 1...2 { if let r = Range(m.range(at: i), in: desc), let n = Int(desc[r]), n > 0 { return n } }
        return nil
    }

    /// Two plain reasons the role matched, from the title and location.
    static func reasons(_ p: Posting, _ c: Config) -> [String] {
        var out: [String] = []
        let words = (c.title_include + c.field_keywords).filter { hasWord(p.title, [$0]) }
        if !words.isEmpty { out.append("Title mentions " + words.prefix(2).map { "\"\($0)\"" }.joined(separator: " and ")) }
        if let loc = place(p.location, in: c.locations) { out.append("In \(loc)") }
        else if p.remote { out.append("Remote") }
        if let y = requiredYears(p.description) { out.append("Asks for \(y) year\(y == 1 ? "" : "s"), within your limit") }
        return Array(out.prefix(2))
    }

    /// Possible dealbreakers stated in the posting, quoted briefly so the user can check them.
    static func flags(_ desc: String) -> [String] {
        let checks: [(String, String)] = [
            (#"(?:graduat\w*|degree)\s+(?:in|by|between|during|from)\s+(?:[a-z]+\s+)?20\d\d(?:\s*(?:and|or|-|–|to)\s*20\d\d)?"#, "Graduation window"),
            (#"(?:no|not able to|unable to|cannot|won't|will not|do not)\s+(?:offer\s+|provide\s+)?(?:visa\s+)?sponsor\w*"#, "No visa sponsorship"),
            (#"(?:right to work|work authori[sz]ation|eligible to work|work permit)[^.]{0,60}"#, "Work authorisation"),
            (#"(?:security clearance|SC clearance|DV clearance|must be a (?:UK|US) (?:citizen|national))[^.]{0,40}"#, "Clearance or citizenship"),
            (#"(?:fluent|fluency|native)\s+(?:in\s+)?(?:German|French|Dutch|Spanish|Italian|Polish|Swedish|Danish|Portuguese|Japanese)"#, "Language requirement"),
        ]
        return checks.compactMap { pattern, label in
            guard let r = desc.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else { return nil }
            return "\(label): \"\(desc[r].prefix(90))\""
        }
    }

    /// Same job listed more than once: company plus title, ignoring punctuation and case.
    static func dupKey(_ p: Posting) -> String {
        (p.company + "|" + p.title).lowercased().replacingOccurrences(of: "[^a-z0-9|]", with: "", options: .regularExpression)
    }
    /// Prefer the employer's own board over job aggregators.
    static func rank(_ p: Posting) -> Int { ["Greenhouse", "Lever", "Ashby", "SmartRecruiters", "Workable", "Workday"].contains(p.provider) ? 0 : p.provider == "LinkedIn" ? 2 : 1 }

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
    // MARK: places

    static let britain = ["United Kingdom", "UK", "U.K.", "GBR", "Great Britain", "England", "Scotland", "Wales", "Northern Ireland"]
    static let westernEurope = ["Ireland", "Germany", "France", "Netherlands", "Belgium", "Luxembourg", "Spain", "Portugal", "Italy", "Austria", "Switzerland", "Denmark", "Sweden", "Norway", "Finland", "Iceland",
                                "Berlin", "Munich", "Hamburg", "Frankfurt", "Paris", "Amsterdam", "Rotterdam", "Brussels", "Madrid", "Barcelona", "Lisbon", "Porto", "Milan", "Rome", "Vienna", "Zurich", "Geneva", "Copenhagen", "Stockholm", "Oslo", "Helsinki"]
    /// The same place is written many ways: someone who types "United Kingdom" also means "Sheffield, UK".
    static func spellings(_ place: String) -> [String] {
        switch place.trimmingCharacters(in: .whitespaces).lowercased() {
        case "united kingdom", "uk", "u.k.", "great britain", "britain": return britain
        case "ireland", "republic of ireland": return ["Ireland", "IRL"]
        case "western europe": return westernEurope + britain
        case "europe", "eu", "european union": return westernEurope + britain + ["Europe", "EU", "EMEA", "Poland", "Czech Republic", "Czechia", "Hungary", "Romania", "Greece", "Estonia", "Latvia", "Lithuania", "Croatia", "Slovenia", "Slovakia", "Bulgaria", "Cyprus", "Malta", "Warsaw", "Krakow", "Prague", "Budapest", "Bucharest", "Athens"]
        case "united states", "usa", "us", "u.s.", "america": return ["United States", "USA", "US", "U.S."]
        case "canada": return ["Canada", "Ontario", "Quebec", "Québec", "British Columbia", "Alberta", "Manitoba", "Nova Scotia"]
        default: return [place]
        }
    }
    /// Cities that share a name with one in North America. "Dublin, CA" isn't Dublin, but "Toronto, ON" is Toronto.
    static let twins = ["Dublin", "Belfast", "Waterford", "Limerick", "London", "Manchester", "Birmingham", "Cambridge", "Oxford", "Bristol", "Glasgow", "Edinburgh", "Aberdeen", "Newcastle", "Durham", "York", "Worcester", "Plymouth", "Portsmouth", "Bath", "Reading", "Lincoln", "Richmond", "Lancaster", "Chester", "Cork", "Paris", "Berlin", "Hamburg", "Frankfurt", "Rome", "Milan", "Athens", "Vienna", "Geneva", "Madrid", "Lisbon", "Warsaw", "Naples", "Florence", "Venice", "Dresden", "Melbourne", "Sydney"]
    /// "Austin, TX" is in the United States and "Toronto, ON" is in Canada, even when the country isn't written.
    static func inCountry(_ part: String, _ wanted: String) -> Bool {
        switch spellings(wanted).first {
        case "United States": return part.range(of: #",\s*(AL|AK|AZ|AR|CA|CO|CT|FL|GA|HI|IA|ID|IL|IN|KS|KY|LA|MA|MD|ME|MI|MN|MO|MS|MT|NC|ND|NE|NH|NJ|NM|NV|NY|OH|OK|OR|PA|RI|SC|SD|TN|TX|UT|VA|VT|WA|WI|WV|WY)\b"#, options: .regularExpression) != nil
            && !hasWord(part, ["India", "Israel", "Bangalore", "Bengaluru", "Hyderabad", "Mumbai", "Pune", "Delhi", "New Delhi", "Chennai", "Gurgaon", "Gurugram", "Noida", "Tel Aviv"])
        case "Canada": return part.range(of: #",\s*(ON|BC|QC|AB|MB|NS|SK|NB)\b"#, options: .regularExpression) != nil
        default: return false
        }
    }
    /// The first of your places that the listing is in, or nil. "Dublin, CA" and "London, ON" are not in Europe.
    static func place(_ location: String, in wanted: [String]) -> String? {
        let abroad = #",\s*(AL|AK|AZ|AR|CA|CO|CT|FL|GA|HI|IA|ID|IL|IN|KS|KY|LA|MA|MD|ME|MI|MN|MO|MS|MT|NC|ND|NE|NH|NJ|NM|NV|NY|OH|OK|OR|PA|RI|SC|SD|TN|TX|UT|VA|VT|WA|WI|WV|WY|ON|BC|QC|AB)\b|\b(United States|USA|California|Ohio|Ontario|Canada|Texas|Georgia|Kentucky|Indiana)\b"#
        let parts = location.components(separatedBy: CharacterSet(charactersIn: ";|/")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        for w in wanted {
            let names = spellings(w)
            let european = names.count > 1 && !["United States", "Canada"].contains(names[0]) || twins.contains { $0.caseInsensitiveCompare(w) == .orderedSame } || westernEurope.contains { $0.caseInsensitiveCompare(w) == .orderedSame }
            if parts.contains(where: { inCountry($0, w) || hasWord($0, names) && (!european || $0.range(of: abroad, options: .regularExpression) == nil) }) { return w }
        }
        return nil
    }

    static let otherEngineering = ["civil", "mechanical", "electrical", "structural", "chemical", "environmental", "geospatial", "building services", "BIM", "field service", "site engineer", "process engineer", "vacuum", "yield", "welding", "ceramics",
                                   "instrumentation", "automation engineer", "manufacturing", "maintenance", "optical", "materials", "biomedical", "energy", "quantity surveyor", "hardware", "day shift"]
    /// "Staff Engineer" is senior, but "Staff Nurse" and "Bar Staff" aren't. "Lead Generation" isn't a lead, and a "Graduate Area Manager" is a graduate job.
    static func ruledOut(_ title: String, _ words: [String]) -> Bool {
        words.contains { w in
            guard hasWord(title, [w]) else { return false }
            switch w.lowercased() {
            case "staff": return hasWord(title, ["engineer", "developer", "scientist", "designer", "architect", "researcher", "programmer", "product", "technical", "engineering", "software"])
            case "lead": return title.range(of: #"\blead[- ]gen"#, options: [.regularExpression, .caseInsensitive]) == nil
            case "manager": return title.range(of: #"^(graduate|trainee|junior)\b(?!.*(recruit|program|talent|scheme)).*\bmanager\b"#, options: [.regularExpression, .caseInsensitive]) == nil
            default: return true
            }
        }
    }
    static let levelWords: Set<String> = ["graduate", "junior", "senior", "trainee", "intern", "internship", "student", "entry", "level", "entry-level", "lead", "mid", "mid-level"]
    /// A job title matches as written, or when the listing has all its words: "Primary Teacher" finds "Primary School Teacher".
    static func titled(_ title: String, _ wanted: [String]) -> Bool {
        hasWord(title, wanted) || wanted.contains { w in
            let words = w.lowercased().split { $0 == " " || $0 == "/" }.map(String.init).filter { !levelWords.contains($0) }
            return !words.isEmpty && w.contains(" ") && words.allSatisfy { hasWord(title, [$0]) }
        }
    }
    static func check(_ p: Posting, _ c: Config) -> (Bool, String?, String?) {
        if ruledOut(p.title, c.title_exclude) { return (false, nil, nil) }
        // Everything on GradIreland is for graduates, and many titles there don't say so.
        let graduateSite = p.provider == "GradIreland" && ["graduate", "student"].contains(c.profile.level)
        if !graduateSite && !c.title_include.isEmpty && !hasWord(p.title, c.title_include) { return (false, nil, nil) }
        // Plenty of software programmes are just called "Technology Graduate".
        let techScheme = hasWord(c.field_keywords.joined(separator: " "), ["software", "developer", "data"]) && hasWord(p.title, ["technology graduate", "graduate technology", "technology graduates", "IT graduate", "graduate IT", "technology early careers", "digital graduate", "graduate digital", "technology & data", "technology and data"])
        if !techScheme && !c.field_keywords.isEmpty && !titled(p.title, c.field_keywords) { return (false, nil, nil) }
        if c.posted_within_days > 0, let d = p.posted, let date = ISO8601DateFormatter.dayOnly.date(from: d),
           date < Calendar.current.date(byAdding: .day, value: -c.posted_within_days, to: Calendar.current.startOfDay(for: Date()))! { return (false, nil, nil) }
        // "Engineer" also matches civil and mechanical jobs. If the search is for software or data, leave those out.
        if hasWord(c.field_keywords.joined(separator: " "), ["software", "developer", "data", "AI", "machine learning"]), !hasWord(p.title, ["software", "data", "AI", "developer", "cloud", "cyber", "IT"]),
           let other = otherEngineering.first(where: { hasWord(p.title, [$0]) && !hasWord(c.field_keywords.joined(separator: " "), [$0]) }) { return (false, nil, "A different kind of engineering (\(other.lowercased()))") }
        // "Remote" in your locations means remote jobs you can take, not any listing with the word in it.
        let places = c.locations.filter { $0.trimmingCharacters(in: .whitespaces).lowercased() != "remote" }
        if place(p.location, in: c.exclude_locations) != nil && place(p.location, in: places) == nil || (!c.exclude_locations.isEmpty && place(p.location.components(separatedBy: ";")[0], in: c.exclude_locations) != nil) { return (false, nil, "Location is on your exclude list (\(p.location))") }
        var note: String?
        if !c.locations.isEmpty && place(p.location, in: places) == nil {
            guard c.remote_ok || places.count < c.locations.count, p.remote || hasWord(p.location, ["remote"]) else { return (false, nil, "Not in your locations (\(p.location.isEmpty ? "location not given" : p.location))") }
            // Keep a remote role only if it names no other country or city, or says it is open worldwide.
            let rest = p.location.lowercased().replacingOccurrences(of: "remote", with: "")
                .replacingOccurrences(of: "[^a-z]", with: "", options: .regularExpression)
            let inEurope = places.contains { w in ["europe", "eu"].contains(w.lowercased()) || (westernEurope + britain + twins.prefix(26)).contains { $0.caseInsensitiveCompare(w) == .orderedSame } }
            let open = ["anywhere", "worldwide", "global"] + (inEurope ? ["Europe", "EU", "EMEA"] : [])
            guard rest.isEmpty || hasWord(p.location, open) else { return (false, nil, "Remote, but only for \(p.location)") }
            if rest.isEmpty { note = "Remote: check which countries can apply" }
        }
        if let y = requiredYears(p.description), y > c.max_years_experience { return (false, nil, "Asks for \(y)+ years of experience (your limit is \(c.max_years_experience))") }
        return (true, note, nil)
    }

    /// Checks a role from an earlier scan against the settings in use now, so changed settings apply to it too.
    static func recheck(_ row: [String: Any], _ c: Config) -> (Bool, String?) {
        func s(_ k: String) -> String { row[k] as? String ?? "" }
        var c = c
        // The second check judges a role from its description, so its title may not use your exact words.
        if s("source") == "reviewer" { c.title_include = []; c.field_keywords = [] }
        let r = check(Posting(provider: s("provider"), provider_url: s("provider_url"), company: s("company"), title: s("title"), location: s("location"),
                              url: s("url"), posted: nil, remote: s("location").isEmpty || hasWord(s("location"), ["remote"]), description: ""), c)
        return (r.0, r.2)
    }

    // MARK: run

    static func write(_ obj: Any, _ path: String) {
        guard let d = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? d.write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    /// Your own deadlines, closing dates from today's roles, and ones from the last scan that haven't passed.
    static func closing(_ summary: [String: Any], data: String, date: String) -> [[String: Any]] {
        var out = summary["deadlines"] as? [[String: Any]] ?? [], seen = Set(out.compactMap { $0["url"] as? String })
        for r in summary["roles"] as? [[String: Any]] ?? [] {
            guard let due = r["closes"] as? String, due.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil, due >= date, let url = r["url"] as? String, seen.insert(url).inserted else { continue }
            out.append(["company": r["company"] ?? "", "what": r["title"] ?? "", "due": due, "url": url, "kind": "application"])
        }
        let days = ((try? FileManager.default.contentsOfDirectory(atPath: data + "/runs")) ?? []).filter { $0 < date && $0.count == 10 }.sorted()
        if let last = days.last, let d = FileManager.default.contents(atPath: "\(data)/runs/\(last)/SUMMARY.json"), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            for x in j["deadlines"] as? [[String: Any]] ?? [] where x["kind"] as? String == "application" {
                if let due = x["due"] as? String, due >= date, let url = x["url"] as? String, seen.insert(url).inserted { out.append(x) }
            }
        }
        return out
    }

    static func run(data: String, date: String) -> Int32 {
        let run = "\(data)/runs/\(date)"
        try? FileManager.default.createDirectory(atPath: run, withIntermediateDirectories: true)
        var c = (FileManager.default.contents(atPath: data + "/config.json")).flatMap { try? JSONDecoder().decode(Config.self, from: $0) } ?? Config()

        if c.ai.mode == "alternate" { c.ai.mode = Agents.selected(c) ?? "none" }
        var plan: [(String, () throws -> [Posting])] = []
        if c.sources.arbeitnow { plan.append(("Arbeitnow", arbeitnow)) }
        if c.sources.gradireland, hasWord(c.locations.joined(separator: " "), ["Ireland", "Dublin", "Cork", "Galway", "Limerick", "Waterford", "Belfast"]) { plan.append(("GradIreland", { try gradireland(c) })) }
        if c.sources.remotive { plan.append(("Remotive", remotive)) }
        if c.sources.simplify { plan.append(("Simplify new-grad list", simplify)) }
        if c.sources.remoteok { plan.append(("RemoteOK", remoteok)) }
        if c.sources.himalayas { plan.append(("Himalayas", himalayas)) }
        if c.sources.jobicy { plan.append(("Jobicy", jobicy)) }
        if c.sources.workingnomads { plan.append(("Working Nomads", workingnomads)) }
        if c.sources.linkedin && !c.usesWorkspace { plan.append(("LinkedIn", { try linkedin(c) })) }
        for co in Packs.companies(c) { plan.append((co.name.isEmpty ? co.board : co.name, { try company(co, c) })) }
        let retry = ProcessInfo.processInfo.environment["SCOUT_REVIEW_ONLY"]
        if let retry { plan = []; c.ai.mode = retry }
        let session = ScanSession(run,plan.count)
        ScanSession.active = session
        defer { ScanSession.active = nil }
        session.publish("Starting scan")
        var postings: [Posting] = [], errors: [String] = []
        var passing = Set<String>()
        for (i,(label,fetch)) in plan.enumerated() {
            guard session.checkpoint() else { break }
            session.publish("Reading " + label + " listings")
            do {
                let batch = try fetch()
                postings += batch
                for p in batch where !p.url.isEmpty && check(p,c).0 { passing.insert(dupKey(p)) }
                session.stats.found_so_far = postings.count
                session.stats.matches_so_far = passing.count
                session.stats.done = i+1
                session.publish("\(label) · \(batch.count) postings")
            } catch {
                errors.append("\(label): \(error.localizedDescription)")
                session.stats.done = i+1
                session.publish(label + " was unavailable")
            }
            Thread.sleep(forTimeInterval:0.4)
        }
        session.checkpoint()
        // Group duplicate listings and keep the employer's own link; remember where else it was listed.
        var groups: [String: [Posting]] = [:]
        // The same title in two cities is two jobs, so only listings in your places are grouped together.
        for p in postings where !p.url.isEmpty { groups[dupKey(p) + (c.locations.isEmpty ? "" : place(p.location, in: c.locations) != nil ? "|here" : "|elsewhere"), default: []].append(p) }
        var linked = [String:Posting]()
        var alsoListed: [String: [String]] = [:]
        postings = groups.values.map { g in
            let best = g.sorted { rank($0) < rank($1) }[0]
            if c.sources.linkedin && c.sources.linkedin_counts { linked[best.url] = LinkedInInterest.listing(best,in:g) }
            let others = Array(Set(g.map(\.provider).filter { $0 != best.provider })).sorted()
            if !others.isEmpty { alsoListed[best.url] = others }
            return best
        }
        let checkedAt = ISO8601DateFormatter().string(from: Date())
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
        var dropped = Set<String>()      // earlier roles the current settings rule out
        let fresh = kept.filter { !seenBefore.contains($0.0.url) || earlierURLs.contains($0.0.url) }

        if retry == nil { write(kept.map { ["provider": $0.0.provider, "provider_url": $0.0.provider_url, "company": $0.0.company, "title": $0.0.title,
                          "location": $0.0.location, "url": $0.0.url, "posted": $0.0.posted ?? "", "remote": $0.0.remote] }, run + "/results.json") }
        let state = errors.isEmpty ? "success" : (postings.isEmpty ? "failed" : "partial")
        var summary: [String: Any] = [
            "date": date, "lead": "Scout", "reviewer": "", "state": state,
            "headline": "\(fresh.count) new matching role\(fresh.count == 1 ? "" : "s") from \(postings.count) postings checked",
            "roles": fresh.map { p, note in
                ["company": p.company, "title": p.title, "location": p.location, "url": p.url, "source": "scan", "closes": p.closes ?? "",
                 "jobTerms": CVTailor.tokens(p.description).sorted(), "contact": Guides.contact(p.description) ?? "", "facts": (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(JobFacts.read(p.description, location: p.location)))) ?? [:], "why": reasons(p, c), "flags": flags(p.description), "checked": checkedAt, "also": alsoListed[p.url] ?? [],
                 "provider": p.provider, "provider_url": p.provider_url,
                 "note": (["via \(p.provider)"] + (p.posted.map { ["posted \($0)"] } ?? []) + (p.closes.map { ["closes \($0)"] } ?? []) + (openings(p.description).map { ["hiring \($0) (stated in the posting)"] } ?? [])
                          + (p.provider == "LinkedIn" ? ["description not checked"] : []) + (note.map { [$0] } ?? [])).joined(separator: " · ")] },
            "deadlines": c.deadlines.map { ["company": $0.company ?? "", "what": $0.what ?? "", "due": $0.due ?? "", "url": $0.url ?? ""] },
            "errors": errors,
            "excluded": ruledOut,
        ]
        if retry != nil {
            guard let d = FileManager.default.contents(atPath:run+"/SUMMARY.json"), let saved = try? JSONSerialization.jsonObject(with:d) as? [String:Any] else { session.publish("No saved scan",state:"done"); return 2 }
            summary = saved
            let problem = saved["agentProblem"] as? String
            summary["errors"] = (saved["errors"] as? [String] ?? []).filter { $0 != problem }
            summary["agentProblem"] = nil
            summary["failedAgent"] = nil
        } else {
            var rows = summary["roles"] as? [[String:Any]] ?? []
            for i in rows.indices {
                guard let url = rows[i]["url"] as? String, let p = linked[url] else {continue}
                rows[i]["linkedinUrl"] = p.url
                if let label = p.linkedinLabel { rows[i]["interest"] = ["label":label,"at":Date().timeIntervalSince1970*1000] as [String:Any] }
            }
            let urls = Set(rows.compactMap{$0["url"] as? String})
            // Settings may have changed since that scan, so earlier roles have to match them as well.
            let failedNow = Set(postings.map(\.url)).subtracting(kept.map(\.0.url)), listed = Set(ruledOut.compactMap { $0["url"] })
            for r in earlier where !urls.contains(r["url"] as? String ?? "") {
                let url = r["url"] as? String ?? "", (ok, reason) = recheck(r, c)
                if ok && !failedNow.contains(url) { rows.append(r); continue }
                dropped.insert(url)
                if let reason, !listed.contains(url) {
                    ruledOut.append(["company": r["company"] as? String ?? "", "title": r["title"] as? String ?? "", "location": r["location"] as? String ?? "", "url": url, "reason": reason])
                }
            }
            summary["excluded"] = ruledOut
            summary["roles"] = rows
            if rows.count != fresh.count { summary["headline"] = "\(rows.count) matches today, including earlier results" }
        }
        let count = (summary["roles"] as? [[String:Any]])?.count ?? 0
        if session.checkpoint(), c.ai.mode != "none", !c.usesWorkspace {
            session.stats.matches_so_far = count
            session.stats.reviewing = true
            session.publish("Checking \(count) roles with " + (ModelClient.names[c.ai.mode] ?? AgentRun.name(c.ai.mode)))
            if ModelClient.names[c.ai.mode] != nil {
                let cache = run+"/review-text.json"
                var texts = (FileManager.default.contents(atPath:cache).flatMap { try? JSONDecoder().decode([String:String].self,from:$0) }) ?? [:]
                for (p,_) in fresh { texts[p.url] = String(p.description.prefix(1800)) }
                write(texts,cache)
                summary = ModelClient(ai:c.ai).review(summary,c,texts)
            } else { summary = AgentPass.apply(summary,c) }
            if session.skipping {
                let left = (summary["roles"] as? [[String:Any]] ?? []).filter { $0["unchecked"] as? Bool == true }.count
                summary["agentProblem"] = left == 0 ? nil : "You skipped the AI check for \(left) role\(left == 1 ? "" : "s")."
                summary["failedAgent"] = left == 0 ? nil : c.ai.mode
                if left > 0 { summary["headline"] = "\(count) matching role\(count == 1 ? "" : "s"). AI check skipped." }
            }
            if retry == nil, c.ai.second_check, !session.skipping, summary["agentProblem"] == nil, ["claude","codex"].contains(c.ai.mode) {
                let other = c.ai.mode == "claude" ? "codex" : "claude"
                session.publish("Second check with " + AgentRun.name(other))
                summary = AgentPass.second(summary,c,other)
            }
            session.stats.reviewing = nil
            if session.checkpoint() { session.publish("Review finished") }
        }
        if session.stopped {
            // Keep whatever the AI finished before the stop and flag the rest.
            if c.ai.mode != "none" {
                summary["roles"] = (summary["roles"] as? [[String:Any]] ?? []).map { row in
                    var r = row
                    if r["reviewed"] == nil { r["unchecked"] = true }
                    return r
                }
            }
            summary["agentProblem"] = nil; summary["failedAgent"] = nil
            summary["state"] = "partial"
            summary["headline"] = "Stopped early. Kept \((summary["roles"] as? [[String:Any]])?.count ?? 0) matching roles."
        }
        summary["deadlines"] = closing(summary, data: data, date: date)
        errors = summary["errors"] as? [String] ?? []
        guard let data = try? JSONSerialization.data(withJSONObject:summary,options:[.prettyPrinted,.sortedKeys]),
              (try? data.write(to:URL(fileURLWithPath:run+"/SUMMARY.json"),options:.atomic)) != nil else {
            session.publish("Couldn’t save the report. Check disk space.",state:"done"); return 2
        }
        var lines = ["# Scout report - \(date)", "", summary["headline"] as! String, ""]
        let finalRoles = summary["roles"] as? [[String: Any]] ?? []
        if let problem = summary["agentProblem"] as? String { lines += [problem,""] }
        lines += finalRoles.isEmpty ? ["No new matches."] : finalRoles.map { r in
            let loc = (r["location"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "location not given"
            return "- **\(r["company"] as? String ?? "")** - \(r["title"] as? String ?? "") (\(loc)) - \(r["url"] as? String ?? "")" }
        if !errors.isEmpty { lines += ["", "## Sources that failed"] + errors.map { "- \($0)" } }
        try? (lines.joined(separator: "\n") + "\n").write(toFile: run + "/REPORT.md", atomically: true, encoding: .utf8)
        // Only remember roles as seen once the summary that shows them is saved.
        // A role ruled out by the settings can come back if they change again.
        write(Array(seenBefore.subtracting(dropped).union(seenNow)).sorted(), seenPath)
        session.stats.matches_so_far = finalRoles.count
        session.publish(session.stopped ? "Stopped early" : "Scan complete",state:"done")
        print(summary["headline"] as? String ?? "")
        return !session.stopped && state == "failed" ? 2 : 0
    }
}

extension ISO8601DateFormatter {
    static let dayOnly: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withFullDate]; return f }()
}

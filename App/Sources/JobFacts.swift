// Pay, office days, contract and holiday, read from the job post itself. Same rules as facts.cjs on Windows.
// Only what the post says: if it isn't written there, nothing is shown.
import Foundation

struct JobFacts: Codable, Hashable {
    var pay: String?; var office: String?; var contract: String?; var holiday: String?
    var terms: [String]?            // skills in the post, for matching your CV. Only filled in when the page is read.
    var all: [String] { [pay, office, contract, holiday].compactMap { $0 }.filter { !$0.isEmpty } }
    var isEmpty: Bool { all.isEmpty }

    /// Groups of every match of a pattern. Missing groups are "".
    private static func matches(_ p: String, _ t: String, caseless: Bool = true) -> [(range: NSRange, groups: [String])] {
        guard let re = try? NSRegularExpression(pattern: p, options: caseless ? .caseInsensitive : []) else { return [] }
        let ns = t as NSString
        return re.matches(in: t, range: NSRange(location: 0, length: ns.length)).map { m in
            (m.range, (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : ns.substring(with: m.range(at: $0)) })
        }
    }
    private static func has(_ p: String, _ t: String, caseless: Bool = true) -> Bool { !matches(p, t, caseless: caseless).isEmpty }
    private static func tidy(_ s: String) -> String { s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }

    // MARK: pay

    private static let money = #"(?:US\$|CA\$|C\$|A\$|S\$|[£€$]|\b(?:USD|GBP|EUR|CAD|AUD|SGD|CHF|PLN|SEK|DKK|NOK) ?)"#
    private static let amount = #"\d{1,3}(?:[,.' ]\d{3})+(?:\.\d{2})?|\d{2,3}(?:\.\d)? ?[kK]\b|\d{4,6}|\d{1,3}(?:\.\d{1,2})?"#
    private static let code = #"(?: ?(?:USD|GBP|EUR|CAD|AUD|SGD|CHF|PLN|SEK|DKK|NOK)\b)?"#
    private static var range: String { "(\(money)) ?(\(amount))\(code)(?: ?(?:-|–|—|to|and) ?(?:\(money))? ?(\(amount))(\(code)))?" }
    private static func number(_ s: String) -> Double {
        if s.lowercased().hasSuffix("k") { return (Double(s.dropLast().trimmingCharacters(in: .whitespaces)) ?? 0) * 1000 }
        let cents = has(#"[.,]\d{2}$"#, s) && !has(#"[,.' ]\d{3}$"#, s)
        let t = s.replacingOccurrences(of: cents ? #"[,' ](?=\d{3})"# : #"[,.' ](?=\d{3})"#, with: "", options: .regularExpression)
        return Double(cents ? t.replacingOccurrences(of: ",", with: ".") : t) ?? 0
    }
    /// Posts often list pay for several countries. Only money that fits this job's own place counts.
    private static func fits(_ m: String, _ place: String) -> Bool {
        func at(_ p: String) -> Bool { has(p, place, caseless: false) }
        let dollars = m.contains("$") || m.contains("USD") || m.contains("CAD")
        if at(#"\b(US|United States|USA|Canada)\b"#) { return dollars }
        if at(#"\b(UK|United Kingdom|England|Scotland|Wales|Northern Ireland|London|Manchester|Leeds|Birmingham|Bristol|Edinburgh|Glasgow|Cardiff|Belfast|Cambridge|Oxford|Liverpool|Sheffield|Nottingham)\b"#), !at(#",\s*(ON|MA|NH|AL|CT|OH|KY)\b"#) { return m.contains("£") || m.contains("GBP") }
        if at(#"\b(Ireland|Dublin|Cork|Galway|Germany|Berlin|Munich|Hamburg|Cologne|Frankfurt|Stuttgart|France|Paris|Lyon|Spain|Madrid|Barcelona|Italy|Milan|Rome|Netherlands|Amsterdam|Rotterdam|Belgium|Brussels|Austria|Vienna|Portugal|Lisbon|Porto|Finland|Helsinki|Greece|Athens|Estonia|Tallinn)\b"#), !at(#",\s*(CA|OH|GA|TX|TN|ON)\b"#) { return m.contains("€") || m.contains("EUR") }
        if at(#"\b(India|Bangalore|Bengaluru|Singapore|Japan|Tokyo|Australia|Sydney|Melbourne|Poland|Warsaw|Krakow|Sweden|Stockholm|Denmark|Copenhagen|Norway|Oslo|Switzerland|Zurich|Geneva|Israel|Tel Aviv|Brazil|São Paulo|Mexico|Hong Kong|China|Shanghai|Romania|Bucharest|Serbia|Belgrade|Hungary|Budapest|Turkey|Istanbul)\b"#) { return !["US$", "$", "£", "€", "USD", "GBP", "EUR"].contains(m.trimmingCharacters(in: .whitespaces)) }
        return at(#",\s*[A-Z]{2}\b"#) ? dollars : true
    }
    /// "GBP 68000" reads better as "£68,000".
    private static func nice(_ s: String) -> String {
        var s = s
        for (code, sign) in [("GBP", "£"), ("EUR", "€"), ("USD", "$")] { s = s.replacingOccurrences(of: "\\b\(code) ?(?=\\d)", with: NSRegularExpression.escapedTemplate(for: sign), options: .regularExpression) }
        return s.replacingOccurrences(of: #"(?<![\d.,])(\d{2,3})(\d{3})(?![\d.,])"#, with: "$1,$2", options: .regularExpression)
    }
    static func pay(_ text: String, _ place: String) -> String? {
        let ns = text as NSString; var found = [String]()
        for m in matches(range, text, caseless: false) {
            let end = m.range.location + m.range.length, start = max(0, m.range.location - 110)
            let before = ns.substring(with: NSRange(location: start, length: m.range.location - start)).lowercased()
            let after = ns.substring(with: NSRange(location: end, length: min(45, ns.length - end))).lowercased()
            let low = number(m.groups[2]), high = m.groups[3].isEmpty ? nil : Optional(number(m.groups[3]))
            if has(#"^\s?(m|mn|bn|b|million|billion|trillion|\+? ?(customers|users|companies))\b"#, after) { continue }
            let hourly = has(#"^[^.;]{0,14}\b(per hour|an hour|/ ?(hr|hour|h)\b|hourly|p/h|ph\b)"#, after) || has(#"^ ?/ ?(hr|hour|h)\b"#, after) || (high != nil && high! < 300 && has("hourly|per hour", before))
            let monthly = has(#"^[^.;]{0,14}\b(per month|a month|monthly|gross/month)"#, after) || has(#"^ ?/ ?month"#, after)
            let word = #"\b(salary|salaries|compensation|pay|base|ote|on-target|annual|annually|per annum|p\.a|wage|earn|remuneration|package|range)\b"#
            if high == nil, has(#"\b(bonus|referral|allowance|budget|stipend|raised|funding|revenue|valued|valuation|voucher|credit|insurance|assets|worth of|up to)\b[^.]{0,40}$"#, before) { continue }
            let top = high ?? low
            let ok = hourly ? low >= 5 && top <= 400 : monthly ? low >= 400 && top <= 40000 : low >= 10000 && top <= 900000
            if !ok || (high != nil && (high! < low || high! > low * 4)) { continue }
            if high == nil, !hourly, !has(word, String(before.suffix(70))), !has(word, after) { continue }
            if !fits(m.groups[1], place) { continue }
            var label = tidy(m.groups[0])
            if let r = label.range(of: " ?(–|—|-) ?", options: .regularExpression) { label.replaceSubrange(r, with: " to ") }
            label = label.replacingOccurrences(of: #"\.00\b"#, with: "", options: .regularExpression) + (hourly ? " an hour" : monthly ? " a month" : "")
            label = nice(label)
            if !found.contains(label) { found.append(label) }
        }
        // Several amounts usually mean several places or levels, so say so.
        return found.count > 1 ? found[0] + " (varies)" : found.first
    }

    // MARK: where, how long, time off

    static func office(_ t: String) -> String? {
        let n = "(one|two|three|four|five|[1-5])(?: ?(?:-|–|/|to|or) ?(one|two|three|four|five|[1-5]))?"
        let place = "(?:the |our |your |an? )?(?:[A-Z]?[a-z]+ )?(?:office|offices|on-?site|in-person|hub|in person)"
        let days = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5]
        for p in [#"\#(n)\+? (?:days?|x)(?: ?/ ?week| per week| a week| each week| every week| weekly)?,? (?:\w+ ){0,3}?(?:in|at|from|on) ?\#(place)"#,
                  #"\#(n)\+? (?:days?)(?: ?/ ?week| per week| a week| each week| weekly)? (?:on-?site|in-office|in-person|in person)"#,
                  #"(?:office|on-?site|in-person|in person)[^.;]{0,45}?\b\#(n)\+? (?:days?|times) (?:per|a|each|every) week"#,
                  #"(?:office|on-?site)[^.;]{0,25}?\b\#(n)\+? days\b"#] {
            guard let m = matches(#"\b"# + p, t).first else { continue }
            let a = days[m.groups[1].lowercased()] ?? Int(m.groups[1]) ?? 0, b = days[m.groups[2].lowercased()] ?? Int(m.groups[2]) ?? 0
            return (b > a ? "\(a) to \(b)" : "\(a)") + (a == 1 && b == 0 ? " day" : " days") + " a week in the office"
        }
        if has(#"\bhybrid (work|working|role|position|model|schedule|set-?up|environment|policy|approach)|\b(role|position|this is a|work model:|workplace type:) ?(is )?(a )?hybrid\b"#, t) { return "Hybrid" }
        if has(#"(?<!not |n't )\b(fully|100%|completely)[- ]remote (role|position|job|opportunity|team member)|\b(role|position|job) is (a )?(fully |100% |completely )?remote\b(?! ?-? ?(first|friendly))|\bwork from anywhere in\b"#, t) { return "Remote" }
        if has(#"\b(fully|100%) (on-?site|in[- ](office|person))\b|\bin[- ]person (role|position)\b|\b(role|position) is (based )?(on-?site|in[- ]person|in[- ]office)\b"#, t) { return "In the office" }
        return nil
    }
    static func contract(_ t: String) -> String? {
        if let m = matches(#"\b(\d{1,2})[- ]?(?:month|mth)s?[- ](?:fixed[- ]term|contract|ftc|internship|placement|temporary)"#, t).first {
            return m.groups[1] + "-month " + (has("intern", m.groups[0]) ? "internship" : has("placement", m.groups[0]) ? "placement" : "contract")
        }
        if has(#"\b(fixed[- ]term (contract|position|role|appointment)|\bFTC\b)"#, t, caseless: false) { return "Fixed-term contract" }
        if has(#"\bmaternity (cover|leave cover)"#, t) { return "Maternity cover" }
        if has(#"\b(part[- ]time) (role|position|contract|job|basis|hours)|employment type:? ?part[- ]time"#, t) { return "Part-time" }
        return nil
    }
    static func holiday(_ t: String) -> String? {
        if let m = matches(#"\b(\d{2})(?:\.\d)? ?\+? (?:working |paid |vacation |annual leave |business )?days?['’]?(?: of)?,? ?(?:paid |annual )?(?:holidays?|annual leave|vacation|leave|pto|paid time off)\b"#, t).first, let d = Int(m.groups[1]), (10...45).contains(d) { return "\(d) days' holiday" }
        return has(#"\bunlimited (pto|paid time off|holiday|vacation|annual leave)\b"#, t) ? "Unlimited holiday" : nil
    }
    static func read(_ text: String, location: String = "") -> JobFacts {
        let t = tidy(text)
        return JobFacts(pay: pay(t, location), office: office(t), contract: contract(t), holiday: holiday(t))
    }

    // MARK: the posting page, for roles that were saved without their text

    /// These don't let apps read them, so their pages are left alone.
    static func closed(_ url: String) -> Bool { has(#"\b(linkedin|indeed|glassdoor|irishjobs|jobs)\.(com|ie|co\.uk)\b"#, url) }
    static func strip(_ html: String) -> String {
        func decode(_ s: String) -> String {
            var s = s
            for (a, b) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&nbsp;", " "), ("&pound;", "£"), ("&euro;", "€"), ("&ndash;", "–"), ("&mdash;", "—"), ("&rsquo;", "’"), ("&#39;", "'"), ("&amp;", "&")] { s = s.replacingOccurrences(of: a, with: b) }
            return s
        }
        return tidy(decode(decode(html)).replacingOccurrences(of: #"(?is)<(script|style|nav|footer)\b.*?</\1>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression))
    }
    static func page(_ html: String, location: String = "") -> JobFacts {
        var text = "", pay: String?, remote = false
        for m in matches(#"<script[^>]*application/ld\+json[^>]*>([\s\S]*?)</script>"#, html) {
            guard let d = try? JSONSerialization.jsonObject(with: Data(m.groups[1].utf8)) else { continue }
            let all = (d as? [[String: Any]] ?? []) + [(d as? [String: Any]) ?? [:]] + ((d as? [String: Any])?["@graph"] as? [[String: Any]] ?? [])
            guard let job = all.first(where: { $0["@type"] as? String == "JobPosting" }) else { continue }
            text = strip(job["description"] as? String ?? ""); remote = job["jobLocationType"] as? String == "TELECOMMUTE"
            func num(_ x: Any?) -> Double? { (x as? NSNumber)?.doubleValue ?? (x as? String).flatMap(Double.init) }
            if let b = job["baseSalary"] as? [String: Any], let cur = b["currency"] as? String {
                let v = b["value"] as? [String: Any]
                if let low = num(v?["minValue"]) ?? num(v?["value"]) ?? num(b["value"]), low > 0 {
                    let high = num(v?["maxValue"]) ?? low, f = NumberFormatter(); f.numberStyle = .decimal; f.maximumFractionDigits = 0; f.locale = Locale(identifier: "en_US")
                    func s(_ x: Double) -> String { f.string(from: NSNumber(value: x)) ?? "" }
                    pay = nice("\(cur) \(s(low))" + (high > low ? " to \(cur) \(s(high))" : "")) + (["HOUR": " an hour", "MONTH": " a month"][v?["unitText"] as? String ?? ""] ?? "")
                }
            }
        }
        var f = read(text.isEmpty ? strip(html) : text, location: location)
        if f.pay == nil { f.pay = pay }
        if f.office == nil, remote { f.office = "Remote" }
        return f
    }
    private static func loaded(_ html: String, _ place: String) -> JobFacts {
        var f = page(html, location: place); f.terms = CVTailor.tokens(strip(html)).sorted(); return f
    }
    /// Opens the posting once, when the user opens the role, and keeps what it said.
    static func load(_ r: Role, done: @escaping (JobFacts?) -> Void) {
        let name = "facts-" + Insights.key(r.url ?? r.key)
        if let saved: JobFacts = Insights.load(name) { return done(saved) }
        guard let link = r.url, !closed(link), let url = URL(string: link), ["http", "https"].contains(url.scheme ?? "") else { return done(nil) }
        var req = URLRequest(url: url, timeoutInterval: 20); req.setValue(ScanEngine.userAgent, forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, res, _ in
            let f = (res as? HTTPURLResponse)?.statusCode == 200 ? data.flatMap { $0.count < 6_000_000 ? loaded(String(decoding: $0, as: UTF8.self), r.location ?? "") : nil } : nil
            DispatchQueue.main.async { if let f { Insights.save(f, name) }; done(f) }
        }.resume()
    }
}

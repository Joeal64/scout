import Foundation

/// Reads a CV into jobs, projects, education and skills. Same rules as cv.cjs on Windows; Tests/cvs.json checks both.
struct CVDigest: Equatable {
    struct Entry: Equatable { var kind: String, title: String, detail = "", dates = "", points = [String]() }
    struct Pick: Equatable { var title: String, line: String, shared: [String] }
    var entries = [Entry](), skills = [String](), summary = ""
    var isEmpty: Bool { entries.isEmpty && skills.isEmpty }

    // MARK: patterns

    private struct Rx {
        let re: NSRegularExpression
        init(_ p: String, _ o: NSRegularExpression.Options = []) { re = try! NSRegularExpression(pattern: p, options: o) }
        func first(_ s: String) -> String? { re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)).flatMap { Range($0.range, in: s) }.map { String(s[$0]) } }
        func test(_ s: String) -> Bool { first(s) != nil }
        func replace(_ s: String, _ with: String) -> String { re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: with) }
        func split(_ s: String) -> [String] { replace(s, "\u{1}").components(separatedBy: "\u{1}") }
    }
    private static let bullet = Rx(#"^\s*(?:[●•▪▫◦‣⁃∙·○■□◆◇➢➤➔►▶✓✔✦★*\uf0b7\uf0a7\uf076]|[-–—](?=\s)|o(?=\s+[A-Z]))\s*"#)
    private static let heads: [(String, Rx)] = [
        ("experience", #"^(?:(?:work|professional|relevant|clinical|employment|career|industry|teaching|other|volunteer(?:ing)?|voluntary|additional|internship) )*(?:experience|employment|work history|employment history|career history|internships?|placements?|volunteering|voluntary work|berufserfahrung|praktika|experiencia(?: laboral| profesional)?|exp[ée]riences?(?: professionnelles?)?)$"#),
        ("projects", #"^(?:(?:personal|academic|selected|key|university|side|technical|relevant|notable) )*(?:projects?|portfolio|projekte|proyectos|projets)$"#),
        ("education", #"^(?:education(?: (?:and|&) (?:training|qualifications))?|academic (?:background|history|qualifications)|qualifications|training|ausbildung|studium|formaci[óo]n(?: acad[ée]mica)?|formation|[ée]ducation)$"#),
        ("skills", #"^(?:(?:technical|key|core|professional|clinical|relevant|it|computer) )*(?:skills?|competenc(?:ies|es)|technologies|tools|expertise|kenntnisse|f[äa]higkeiten|habilidades|comp[ée]tences)(?: (?:and|&) \w+)*$"#),
        ("summary", #"^(?:(?:personal|professional|career|executive) )?(?:summary|profile|statement|objective|about(?: me)?|profil|perfil)$"#),
        ("other", #"^(?:(?:honou?rs|awards?|achievements?|certifications?|certificates?|licen[cs]es|interests|hobbies|languages|activities|societies|references|referees|publications|memberships|leadership|extracurricular(?: activities)?|additional information|sprachen|idiomas|langues)(?: ?(?:,|and|&|/) ?\w+)*)$"#),
    ].map { ($0.0, Rx($0.1, .caseInsensitive)) }
    private static let month = #"(?:jan|feb|mar|m[äa]r|apr|may|mai|jun|jul|aug|sep|sept|oct|okt|nov|dec|dez)[a-zé]*\.?"#
    private static let point = "(?:(?:" + month + #",? ?|\d{1,2}[/.])?(?:19|20)\d\d|"# + month + "(?= ?(?:-|–|—|to)))"
    private static let dates = Rx(#"\(?\b"# + point + #"\s*(?:-|–|—|to|until|bis)\s*(?:"# + point + #"|present|now|current(?:ly)?|today|ongoing|heute)\b\)?|\(?\b(?:since |expected )?(?:"# + month + #",? )?(?:19|20)\d\d\b(?: ?(?:-|–|—) ?(?:\d\d\b|present|current))?\)?"#, .caseInsensitive)
    private static let hidden = Rx(#"\S+@\S+\.\S+|(?:https?://|www\.)\S+|\b(?:linkedin|github|gitlab)\.com/\S*|(?<![\w.])(?!(?:19|20)\d\d ?- ?(?:19|20)\d\d\b)\+?\d[\d ()-]{8,}\d(?!\w)|\b[A-Z]{1,2}\d[A-Z\d]? \d[A-Z]{2}\b"#)
    private static let place = Rx(#"^(?:remote|[\p{L} .'-]+,\s*(?:ireland|uk|united kingdom|england|scotland|wales|germany|france|spain|italy|netherlands|usa|us|canada|india|[A-Z]{2}))$"#, .caseInsensitive)
    /// Lines that belong to the course above them, not a new one.
    private static let grade = Rx("^(?:expected|predicted|current|final|graduat|grade|gpa|result|modules|relevant)", .caseInsensitive)
    private static let spaces = Rx("[\u{a0}\t ]+"), headTail = Rx(#"[:_|–—-]+\s*$"#), headStart = Rx(#"^[^\p{L}]+"#)
    private static let spaced = Rx(#"^(?:\p{L} ){3,}\p{L}$"#), spacedWord = Rx("(?<=.)(experience|history|skills|projects|summary|statement|profile|background)$", .caseInsensitive)
    private static let ended = Rx("[.!?:;]$"), label = Rx("^[^,]{2,32}:"), lower = Rx(#"^[\p{Ll}(&,]"#), hanging = Rx("[,–-]$"), hyphen = Rx(#"\p{L}-$"#), colon = Rx(#":\s*$"#)
    private static let emptyBrackets = Rx(#"\(\s*\)"#), openBracket = Rx(#"\(([^()]*?)[,\s]+$"#), looseBracket = Rx(#"\(([^()]*?)[,\s]+\)"#), trail = Rx(#"[\s|,·–—-]+$"#)
    private static let parts = Rx(#" ?\| ?| {2,}"#), bar = Rx(#" ?\| ?"#), twoNames = Rx(" [–—-] | at "), skillLabel = Rx(#"^[^,:()]{2,40}:\s*"#)
    private static let barsEnd = Rx(#"(?: ?\| ?)+$"#), barsStart = Rx(#"^(?: ?\| ?)+"#), fill = Rx("[()|, –-]"), lineMark = Rx(" [●•▪] "), blanks = Rx("\n{3,}")

    private static func squeeze(_ s: String) -> String { spaces.replace(s, " ").trimmingCharacters(in: .whitespacesAndNewlines) }
    /// What's left of a line once its dates are gone: no empty or half-open brackets, no trailing separators.
    private static func tidy(_ s: String) -> String {
        trail.replace(squeeze(emptyBrackets.replace(looseBracket.replace(openBracket.replace(emptyBrackets.replace(s, " "), "($1)"), "($1)"), "")), "")
    }
    static func heading(_ line: String) -> String? {
        let t = squeeze(headStart.replace(headTail.replace(line, ""), ""))
        guard !t.isEmpty, t.utf16.count <= 46 else { return nil }
        let plain = spaced.test(t) ? spacedWord.replace(t.replacingOccurrences(of: " ", with: ""), " $1") : t
        return heads.first { $0.1.test(plain) }?.0
    }

    // MARK: text

    /// One idea per line: bullets all start "- ", and sentences that wrapped onto the next line are joined back up.
    static func clean(_ text: String) -> String {
        var raw = [String]()
        for l in text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\u{ad}", with: "").components(separatedBy: .newlines) {
            let t = squeeze(l)
            if !t.isEmpty || raw.last?.isEmpty == false { raw.append(t) }
        }
        let sizes = raw.map { $0.utf16.count }.sorted(by: >), wide = max(55, Double(sizes.isEmpty ? 0 : sizes[sizes.count / 12]) * 0.72)
        var out = [String](), last = 0, blank = true, open = false, section = ""
        for t in raw {
            if t.isEmpty {
                blank = true
                if !open, let l = out.last, !l.isEmpty { out.append("") }
                continue
            }
            if let mark = bullet.first(t) {
                let rest = squeeze(String(t.dropFirst(mark.count)))
                open = rest.isEmpty
                if !rest.isEmpty { out.append("- " + rest) }
                last = t.utf16.count; blank = false
                continue
            }
            if open {
                while out.last?.isEmpty == true { out.removeLast() }
                out.append("- " + t)
                open = false; last = t.utf16.count; blank = false
                continue
            }
            if let kind = heading(t) {
                section = kind
                if let l = out.last, !l.isEmpty { out.append("") }
                out.append(colon.replace(t, "")); last = 0; blank = false
                continue
            }
            let prev = out.last ?? "", done = ended.test(prev), long = Double(last) >= wide
            let header = dates.test(t) || t.contains(" | ") || (section == "skills" && label.test(t))
            let joins = !blank && last > 0 && !prev.isEmpty && (prev.hasPrefix("- ") || long || section == "skills")
                && ((lower.test(t) && !done) || hanging.test(prev) || (!done && !header && long))
            if joins { out[out.count - 1] = hyphen.test(prev) ? prev + t : prev + " " + t } else { out.append(t) }
            last = t.utf16.count; blank = false
        }
        return blanks.replace(out.joined(separator: "\n"), "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "Software Intern | IBM, Dublin Mar 2026 – Sept 2026" → "Software Intern, IBM"
    private static func name(_ line: String, _ kind: String) -> String {
        let bare = undated(lineMark.split(line)[0])
        let p = parts.split(bare).map(tidy).filter { !$0.isEmpty }, first = p.first ?? tidy(bare)
        if kind == "projects" || p.count < 2 || place.test(p[1]) || twoNames.test(first) { return first }
        return first + ", " + p[1].components(separatedBy: ",")[0].trimmingCharacters(in: .whitespaces)
    }
    private static func undated(_ s: String) -> String {
        guard let d = dates.first(s), let r = s.range(of: d) else { return s }
        return s.replacingCharacters(in: r, with: " ")
    }
    private static func skillList(_ lines: [String]) -> [String] {
        var out = [String]()
        for line in lines {
            var depth = 0, word = ""
            for ch in skillLabel.replace(line.hasPrefix("- ") ? String(line.dropFirst(2)) : line, "") + "," {
                if ch == "(" { depth += 1 }
                if ch == ")" { depth -= 1 }
                if depth <= 0, ",;|•·".contains(ch) {
                    var s = squeeze(word); if s.hasSuffix(".") { s.removeLast() }
                    if s.count > 1 || ["C", "R", "D"].contains(s), s.count < 60, !out.contains(where: { $0.lowercased() == s.lowercased() }) { out.append(s) }
                    word = ""; depth = 0
                } else { word.append(ch) }
            }
        }
        return Array(out.prefix(60))
    }

    // MARK: reading

    init() {}
    init(_ text: String) {
        var section = "", current: Int?, gap = false, skill = [String](), about = [String]()
        for line in Self.clean(text).components(separatedBy: "\n") {
            if line.isEmpty { gap = true; continue }
            if let kind = Self.heading(line) { section = kind; current = nil; gap = false; continue }
            let t = Self.barsStart.replace(Self.barsEnd.replace(Self.squeeze(Self.hidden.replace(line, " ")), ""), "")
            if t.isEmpty || t == "-" { continue }
            defer { gap = false }
            // "Skills: Excel, Sage" on one line. "Tools: Python" under a project stays with the project.
            let bare = t.hasPrefix("- ") ? String(t.dropFirst(2)) : t
            if section != "skills", let c = bare.firstIndex(of: ":") {
                let label = String(bare[..<c]), rest = Self.squeeze(String(bare[bare.index(after: c)...]))
                if (3...30).contains(label.count), !rest.isEmpty, Self.heading(label) == "skills", current == nil || label.lowercased().contains("skill") {
                    section = "skills"; current = nil; skill.append(rest); continue
                }
            }
            if section == "skills" { skill.append(t); continue }
            if section == "summary" { about.append(t.hasPrefix("- ") ? String(t.dropFirst(2)) : t); continue }
            guard ["experience", "projects", "education"].contains(section) else { continue }
            var when = Self.dates.first(t) ?? ""
            let only = !when.isEmpty && Self.fill.replace(Self.squeeze(Self.undated(t)), "").isEmpty
            if when.hasPrefix("(") { when.removeFirst() }
            if when.hasSuffix(")") { when.removeLast() }
            when = when.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("- ") {
                if current == nil { entries.append(Entry(kind: section, title: "")); current = entries.count - 1 }
                entries[current!].points.append(String(t.dropFirst(2)))
            } else if let i = current, only {
                if entries[i].dates.isEmpty { entries[i].dates = when }
            } else if let i = current, section == "education", Self.grade.test(t) {
                entries[i].detail = [entries[i].detail, t].filter { !$0.isEmpty }.joined(separator: " · ")
            } else if let i = current, t.utf16.count > 90, when.isEmpty {
                entries[i].points.append(t)
            } else if let i = current, entries[i].points.isEmpty, entries[i].dates.isEmpty || when.isEmpty,
                      !(gap && (!entries[i].dates.isEmpty || section == "projects")), !(section == "education" && t.contains(" | ")) {
                entries[i].detail = [entries[i].detail, Self.tidy(Self.undated(t))].filter { !$0.isEmpty }.joined(separator: " · ")
                if entries[i].dates.isEmpty { entries[i].dates = when }
            } else {
                let rest = Self.bar.split(t).dropFirst().joined(separator: ", ")
                entries.append(Entry(kind: section, title: Self.name(t, section), detail: section == "projects" ? Self.tidy(Self.undated(rest)) : "", dates: when))
                current = entries.count - 1
            }
        }
        entries = Array(entries.filter { !$0.title.isEmpty || !$0.points.isEmpty }.prefix(40))
        skills = Self.skillList(skill)
        summary = String(about.joined(separator: " ").prefix(900))
    }
    private static var latest: (String, CVDigest)?
    private static let lock = NSLock()
    /// Views ask on every redraw, so the last CV read is kept in memory.
    static func of(_ text: String) -> CVDigest {
        lock.lock(); defer { lock.unlock() }
        if let l = latest, l.0 == text { return l.1 }
        let d = CVDigest(text)
        latest = text.isEmpty ? nil : (text, d)
        return d
    }

    /// The CV as the AI gets it. The header with the name and contact details is never kept.
    var text: String {
        guard !isEmpty else { return "" }
        func block(_ kind: String, _ label: String) -> String {
            let e = entries.filter { $0.kind == kind }
            return e.isEmpty ? "" : label + ":\n" + e.map { x in
                [x.title.isEmpty ? "Untitled" : x.title, x.detail, x.dates].filter { !$0.isEmpty }.joined(separator: " · ") + x.points.map { "\n  - " + $0 }.joined()
            }.joined(separator: "\n")
        }
        return String([summary.isEmpty ? "" : "Summary: " + summary, block("experience", "Experience"), block("projects", "Projects"), block("education", "Education"),
                       skills.isEmpty ? "" : "Skills: " + skills.joined(separator: ", ")].filter { !$0.isEmpty }.joined(separator: "\n").prefix(12000))
    }

    /// "3 jobs, 4 projects and 32 skills"
    var found: String {
        func n(_ k: String) -> Int { entries.filter { $0.kind == k }.count }
        let p = [(n("experience"), "job"), (n("projects"), "project"), (skills.count, "skill")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)\($0.0 == 1 ? "" : "s")" }
        return p.count < 2 ? p.joined() : p.dropLast().joined(separator: ", ") + " and " + p.last!
    }

    private static let dull = Set("communication leadership management project product research support customer engineering software data machine learning testing analysis design programming cloud".components(separatedBy: " "))
    /// The jobs and projects that fit this role best, each with its strongest line.
    func picks(_ role: Role, _ guide: InterviewGuide?) -> [Pick] {
        let wanted = Set(role.jobTerms ?? []).union(CVTailor.tokens(([role.title ?? ""] + (guide?.prepare ?? []) + (guide?.stages ?? []).flatMap { $0 }).joined(separator: " ")))
        func shared(_ s: String) -> [String] { CVTailor.tokens(s).intersection(wanted).sorted() }
        func worth(_ s: [String]) -> Int { s.reduce(0) { $0 + (Self.dull.contains($1) ? 1 : 3) } }
        let work = entries.filter { $0.kind != "education" && !$0.points.isEmpty }
        let scored = work.enumerated().map { i, e -> (pick: Pick, score: Int, i: Int) in
            let all = shared(([e.title, e.detail] + e.points).joined(separator: " "))
            let best = e.points.enumerated().max { a, b in let x = worth(shared(a.element)), y = worth(shared(b.element)); return x == y ? a.offset > b.offset : x < y }!.element
            return (Pick(title: e.title.isEmpty ? "Your experience" : e.title, line: best, shared: all), worth(all), i)
        }
        let good = scored.filter { $0.score > 0 }.sorted { $0.score == $1.score ? $0.i < $1.i : $0.score > $1.score }.prefix(3).map(\.pick)
        // Nothing in common on paper: the latest job is still worth talking about.
        if good.isEmpty, let w = work.first { return [Pick(title: w.title.isEmpty ? "Your experience" : w.title, line: w.points[0], shared: [])] }
        return good
    }
}

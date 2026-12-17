import SwiftUI

struct LinkedInInterest: Codable, Hashable {
    let label: String
    let at: Double // Unix milliseconds on both platforms
    var manual: Bool? = nil

    struct Metric {
        let n: Int
        let clicks: Bool
        let bound: Bool
        var band: String {
            if clicks || (bound && n <= 75) { return "" }
            return n <= 25 ? "Low" : n <= 75 ? "Moderate" : "High"
        }
    }
    static let pattern = try? NSRegularExpression(pattern: #"^(over )?([0-9]{1,3}(?:,[0-9]{3})+|[0-9]{1,7})(\+)? (applicants?|(?:(?:people|person) )?clicked apply)$"#,options:.caseInsensitive)
    static func parse(_ raw: String) -> Metric? {
        guard raw.count <= 100 else { return nil }
        let s = raw.split(whereSeparator:\.isWhitespace).joined(separator:" ")
        guard let hit = pattern?.firstMatch(in:s,range:NSRange(s.startIndex...,in:s)),
              let range = Range(hit.range(at:2),in:s),
              let n = Int(s[range].replacingOccurrences(of:",",with:"")) else { return nil }
        let over = hit.range(at:1).location != NSNotFound
        let plus = hit.range(at:3).location != NSNotFound
        if over && plus { return nil }
        return Metric(n:n, clicks:s.lowercased().contains("clicked"), bound:over || plus)
    }
    static func card(_ html:String) -> String? {
        let re = try? NSRegularExpression(pattern:#"<(?:span|div|strong|p)\b[^>]*>\s*([^<>]{1,100})\s*</"#,options:.caseInsensitive)
        guard let re else { return nil }
        let labels = re.matches(in:html,range:NSRange(html.startIndex...,in:html)).compactMap { m -> String? in
            guard let r = Range(m.range(at:1),in:html) else { return nil }
            let label = ScanEngine.plain(String(html[r]))
            return parse(label) == nil ? nil : label
        }
        return labels.count == 1 ? labels[0] : nil
    }
    static func valid(_ link:String) -> Bool {
        guard let url = URL(string:link), let host = url.host?.lowercased(), url.scheme == "https", url.user == nil, url.password == nil else { return false }
        return (host == "linkedin.com" || host.hasSuffix(".linkedin.com")) && url.path.hasPrefix("/jobs/view/") && url.path.count > 11
    }
    static func listing(_ job:Posting, in group:[Posting]) -> Posting? {
        let candidates = group.filter { p in
            p.provider == "LinkedIn" && valid(p.url) && (job.url == p.url ||
            (!job.company.isEmpty && !job.location.isEmpty && job.location.lowercased() == p.location.lowercased() && job.title.lowercased() == p.title.lowercased() && job.company.lowercased() == p.company.lowercased()))
        }
        return candidates.first(where:{$0.url == job.url}) ?? (Set(candidates.map(\.url)).count == 1 ? candidates.first : nil)
    }
    static func current(_ role:Role,_ data:Records) -> Self? {
        guard let link = role.linkedinUrl,valid(link) else { return nil }
        return [role.interest,data.interest?[link]].compactMap{$0}.max{$0.at < $1.at}
    }
    var date:Date { Date(timeIntervalSince1970:at/1000) }
    var exact:Int? {
        guard (0..<86400).contains(Date().timeIntervalSince(date)), let p = Self.parse(label), !p.bound, !p.clicks else { return nil }
        return p.n
    }
}

struct InterestRow:View {
    let r:Role
    @ObservedObject var tracker = Tracker.shared
    @ModelState private var draft = ""
    @ModelState private var editing = false
    var body: some View {
        let s = RoleDetailWindow.config().sources
        if s.linkedin && s.linkedin_counts, let key = r.linkedinUrl, LinkedInInterest.valid(key), let url = URL(string:key) {
            let item = LinkedInInterest.current(r,tracker.data)
            VStack(alignment:.leading,spacing:4) {
                HStack {
                    Link("LinkedIn ↗",destination:url)
                    if let item, let metric = LinkedInInterest.parse(item.label) {
                        if !metric.band.isEmpty { Text(metric.band).bold().foregroundStyle(metric.band == "Low" ? Color.green : metric.band == "High" ? Color.orange : Color.secondary) }
                        Text(item.label + " · " + (item.manual == true ? "Entered " : "Checked ") + item.date.formatted(date:.abbreviated,time:.shortened))
                    }
                    Button(editing ? "Cancel" : item == nil ? "Add count" : "Update count"){editing.toggle()}.controlSize(.small)
                }
                if editing {
                    Text("Paste the label on this job. Apply clicks are not submitted applications.")
                    HStack {
                        TextField("12 applicants or 35 people clicked apply", text:$draft).textFieldStyle(.roundedBorder)
                        Button("Save count"){
                            let item = LinkedInInterest(label:draft.split(whereSeparator:\.isWhitespace).joined(separator:" "),at:Date().timeIntervalSince1970*1000,manual:true)
                            if tracker.edit({if $0.interest == nil {$0.interest = [:]}; $0.interest?[key] = item}) { draft = ""; editing = false }
                        }.disabled(LinkedInInterest.parse(draft) == nil)
                        if tracker.data.interest?[key] != nil {
                            Button("Remove"){if tracker.edit({$0.interest?[key] = nil}) {editing = false}}
                        }
                    }
                }
            }.font(.caption).foregroundStyle(.secondary)
        }
    }
}
struct InterestSettings: View {
    @Binding var s:Config.Sources
    var body: some View {
        Toggle("Show LinkedIn counts when available", isOn:$s.linkedin_counts)
        if s.linkedin_counts {
            Toggle("Show fewest applicants first",isOn:$s.linkedin_sort)
            Toggle("Alert me to fewer than 25 applicants",isOn:$s.linkedin_alert)
            Text("Most listings omit counts. You can paste a label from LinkedIn. Low means up to 25, moderate 26–75 and high 76+. Sorting and alerts use exact applicant counts from the last 24 hours. Clicks are separate.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

import SwiftUI

extension Deadline {
    var invitation: String {
        if let gmail, URL(string:gmail)?.host == "mail.google.com", gmail.hasPrefix("https://") { return Self.openableGmail(gmail) }
        var link = URLComponents(string: Self.gmailBase)!
        // Search broadly: only the company name, in all folders, from the last 3 months.
        // Words like "closes" or "assessment" may not be in the email, so they could hide it.
        let name = (company ?? "").trimmingCharacters(in: .whitespaces)
        let term = name.contains(" ") ? "\"\(name)\"" : name
        link.fragment = "search/" + [term, "in:anywhere", "newer_than:90d"].filter { !$0.isEmpty }.joined(separator: " ")
        return link.url!.absoluteString
    }
    /// Gmail's web app only opens a thread from its decimal "thread-f:" id. Links built from the
    /// Gmail API's hex thread id (…#all/1a211c30faca9d35) land on the inbox, so convert them.
    /// Gmail's own way to pick an account: ?authuser=<address>. Without it, /u/0/ opens whichever
    /// account is first in the browser, which shows "The conversation could not be loaded".
    static var gmailBase: String {
        let a = (RoleDetailWindow.config().gmail_account).trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty, let e = a.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return "https://mail.google.com/mail/u/0/" }
        return "https://mail.google.com/mail/?authuser=" + e
    }
    static func openableGmail(_ link: String) -> String {
        guard let hash = link.firstIndex(of: "#") else { return link }
        var fragment = String(link[link.index(after: hash)...])
        // Gmail's web app only opens a thread from its decimal "thread-f:" id, not the API's hex id.
        let parts = fragment.split(separator: "/", maxSplits: 1).map(String.init)
        if parts.count == 2, !parts[1].hasPrefix("thread-f:"), !parts[1].contains("search"),
           parts[1].count >= 12, parts[1].allSatisfy({ $0.isHexDigit }), let id = UInt64(parts[1], radix: 16) {
            fragment = "all/thread-f:\(id)"
        }
        // Keep an account the link already names; otherwise use the address from Settings.
        let base = link.contains("authuser=") || !gmailBase.contains("authuser=") ? String(link[..<hash]) : gmailBase
        return base + "#" + fragment
    }
    var direct: URL? {
        guard let url, let link = URL(string:url), link.scheme == "https", link.host != nil, link.user == nil else { return nil }
        return link
    }
}
final class AssessmentDraft: ObservableObject {
    @Published var adding = false
    @Published var company = ""; @Published var title = ""; @Published var link = ""; @Published var email = ""; @Published var status = ""
    @Published var date = Date()
    @Published var finished = false
    func save(_ kind: String) {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm z"
        let task = Deadline(company:company,what:title,due:f.string(from:date),url:link,gmail:email,kind:kind)
        if !link.isEmpty && task.direct == nil { status = "Use an HTTPS invitation link."; return }
        if !email.isEmpty && task.invitation != email { status = "Paste the full Gmail conversation link."; return }
        if Tracker.shared.edit({ $0.tasks[task.id] = task }) {
            adding = false; company = ""; title = ""; link = ""; email = ""; status = ""; date = Date()
        }
    }
}
struct AssessmentActions: View {
    let task: Deadline
    var body: some View {
        HStack {
            if task.isAssessment, let company = task.company, !company.isEmpty {
                Button("Prepare") { RoleDetailWindow.open(Role(company: company, title: task.what, url: task.url), tab: "interview") }.help("How this company interviews")
            }
            if let link = task.direct {
                Button("Open link ↗") {
                    let alert = NSAlert()
                    alert.messageText = "Open \(link.host ?? "this website")?"
                    alert.informativeText = "An assessment may start when you open the link. Check the invitation and time limit first."
                    alert.addButton(withTitle:"Cancel")
                    alert.addButton(withTitle:"Open website")
                    if alert.runModal() == .alertSecondButtonReturn { openURL(link.absoluteString) }
                }
            }
            Button(task.gmail?.isEmpty == false ? "View invitation ↗" : "Search Gmail ↗") { openURL(task.invitation) }
        }.buttonStyle(InkLink()).font(.callout).lineLimit(1).fixedSize()
    }
}
/// Which part of the Applications page is open. Today, reminders and role pages can point it at one.
final class TrackTab: ObservableObject {
    static let shared = TrackTab()
    @Published var tab = Deadline.Category.application
}
/// Everything you're following, split three ways: applications, assessments and interviews.
struct ApplicationsPage: View {
    let config: Config
    var day = today()   // passed in so the page redraws when the date changes
    @ObservedObject var tracker = Tracker.shared
    @ObservedObject var open = TrackTab.shared
    @StateObject private var draft = AssessmentDraft()
    @StateObject private var state = ContactSheetState()

    func soonest(_ a: Deadline, _ b: Deadline) -> Bool { (daysUntil(a.due, from: day) ?? 999) < (daysUntil(b.due, from: day) ?? 999) }
    var body: some View {
        let all = tracker.tasks(config), todo = all.filter { !tracker.isDone($0) }
        let roles = tracker.data.entries.values.sorted { $0.updated != $1.updated ? $0.updated > $1.updated : $0.id < $1.id }
        // Roles at the Interview stage that don't have a date yet.
        let waiting = roles.filter { r in r.stage == .interview && !all.contains { $0.category == .interview && ($0.company ?? "").lowercased() == (r.role.company ?? "").lowercased() } }
        let tab = open.tab
        let list = all.filter { $0.category == tab && tracker.isDone($0) == (tab != .application && draft.finished) }.sorted(by: soonest)
        let count: (Deadline.Category) -> Int = { c in c == .application ? roles.count : todo.filter { $0.category == c }.count + (c == .interview ? waiting.count : 0) }
        VStack(spacing:0) {
            Header(title:"Applications",subtitle:"Everything you've applied for, and what's next",icon:"briefcase")
            HStack {
                Picker("Show",selection:$open.tab) {
                    ForEach(Deadline.Category.allCases,id:\.self) { c in Text("\(c.rawValue)s" + (count(c) > 0 ? "  \(count(c))" : "")).tag(c) }
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
                Spacer()
                if tab == .application {
                    Picker("Stage",selection:$state.filter) {
                        Text("All stages").tag("All")
                        ForEach(Stage.allCases,id:\.self) { Text($0.rawValue).tag($0.rawValue) }
                    }.labelsHidden().fixedSize()
                } else {
                    Picker("Status",selection:$draft.finished) { Text("To do").tag(false); Text("Completed").tag(true) }.labelsHidden().fixedSize()
                    Button(draft.adding ? "Cancel" : "Add \(tab.rawValue.lowercased())…") { draft.adding.toggle() }
                }
            }.padding(.horizontal,24).padding(.vertical,12)
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    if draft.adding && tab != .application { form(tab) }
                    TaskUndo()
                    if tab == .application {
                        if !list.isEmpty && state.filter == "All" {
                            Text("Closing dates").font(.title3.bold())
                            deadlines(list)
                            if !roles.isEmpty { Text("Your applications").font(.title3.bold()).padding(.top,8) }
                        }
                        ForEach(roles.filter { state.filter == "All" || $0.stage.rawValue == state.filter }) { role($0) }
                    } else {
                        deadlines(list)
                        if tab == .interview && !draft.finished && !waiting.isEmpty {
                            Text("No date yet").font(.title3.bold()).padding(.top,8)
                            ForEach(waiting) { role($0) }
                        }
                    }
                    if empty(tab,list,roles,waiting) && !draft.adding { nothing(tab) }
                    if let gone = tracker.data.dismissed, !gone.isEmpty {
                        Button("Restore everything you dismissed") { tracker.edit { $0.dismissed = nil }; tracker.lastTask = nil }.controlSize(.small)
                    }
                    if tab == .application && !tracker.data.hidden.isEmpty {
                        Button("Restore all hidden roles (\(tracker.data.hidden.count))") { tracker.edit { $0.hidden.removeAll() }; tracker.lastHidden = nil }.controlSize(.small)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).textFieldStyle(.roundedBorder).padding(.horizontal,24).padding(.bottom,24)
            }
        }
    }
    func empty(_ tab: Deadline.Category, _ list: [Deadline], _ roles: [Entry], _ waiting: [Entry]) -> Bool {
        switch tab {
        case .application: return state.filter == "All" ? list.isEmpty && roles.isEmpty : !roles.contains { $0.stage.rawValue == state.filter }
        case .assessment: return list.isEmpty
        case .interview: return list.isEmpty && (draft.finished || waiting.isEmpty)
        }
    }
    @ViewBuilder func nothing(_ tab: Deadline.Category) -> some View {
        let words = tab == .application ? ("No roles here yet","Save a role from Today or History. Change its stage as your application moves on.")
            : draft.finished ? ("Nothing completed yet","") : ("No \(tab.rawValue.lowercased())s yet","Add one or check back after a scan.")
        ContentUnavailableView(words.0,systemImage:tab == .application ? "bookmark" : "calendar",description:Text(words.1)).frame(maxWidth:.infinity).padding(.top,60)
    }
    @ViewBuilder func deadlines(_ list: [Deadline]) -> some View {
        ForEach(list) { d in DeadlineRow(d:d,day:day,labelled:false); Divider() }
    }
    @ViewBuilder func role(_ entry: Entry) -> some View {
        VStack(alignment:.leading,spacing:4) {
            RoleCard(r:entry.role)
            if let d = tracker.data.contacts[entry.id] {
                Label((d.contacted ? "Contacted" : "Draft saved") + " · " + d.name, systemImage:"person.crop.circle")
                    .font(.callout).foregroundStyle(.secondary).padding(.bottom,8)
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    @ViewBuilder func form(_ tab: Deadline.Category) -> some View {
        let interview = tab == .interview
        TextField("Company",text:$draft.company)
        TextField(interview ? "Which interview, e.g. First interview with the hiring manager" : "What you have to do, e.g. Online test",text:$draft.title)
        DatePicker(interview ? "When" : "Due",selection:$draft.date)
        TextField(interview ? "Meeting link (optional)" : "Assessment link (optional)",text:$draft.link)
        TextField("Gmail conversation link (optional)",text:$draft.email)
        if !draft.status.isEmpty { Text(draft.status) }
        Button("Save \(tab.rawValue.lowercased())") { draft.save(interview ? "interview" : "assessment"); draft.finished = false }
            .disabled(draft.company.isEmpty || draft.title.isEmpty)
        Divider()
    }
}
struct ReminderSettings: View {
    @ObservedObject var t = Tracker.shared
    var body: some View {
        Toggle("Remind me before deadlines",isOn:Binding(get:{t.data.reminders},set:{ value in t.edit { $0.reminders = value } }))
        Toggle("Skip summaries when nothing's new",isOn:Binding(get:{t.data.muteEmpty},set:{ value in t.edit { $0.muteEmpty = value } }))
    }
}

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
    func save() {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm z"
        let task = Deadline(company:company,what:title,due:f.string(from:date),url:link,gmail:email,kind:"assessment")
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
        }.buttonStyle(.link).font(.callout).lineLimit(1).fixedSize()
    }
}
struct AssessmentsPage: View {
    let config: Config
    @ObservedObject var tracker = Tracker.shared
    @StateObject private var draft = AssessmentDraft()
    var body: some View {
        let list = tracker.tasks(config).filter { $0.isAssessment && tracker.data.completed.contains($0.id) == draft.finished }
        VStack(spacing:0) {
            Header(title:"Assessments",subtitle:"Tests, tasks and interviews to do",icon:"calendar")
            HStack {
                Picker("Show",selection:$draft.finished) {
                    Text("To do").tag(false); Text("Completed").tag(true)
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
                Spacer()
                Button(draft.adding ? "Cancel" : "Add assessment…") { draft.adding.toggle() }
            }.padding(.horizontal,24).padding(.vertical,12)
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    if draft.adding {
                        TextField("Company",text:$draft.company)
                        TextField("Assessment, interview or next action",text:$draft.title)
                        DatePicker("Due",selection:$draft.date)
                        TextField("Assessment link (optional)",text:$draft.link)
                        TextField("Gmail conversation link (optional)",text:$draft.email)
                        if !draft.status.isEmpty { Text(draft.status) }
                        Button("Save assessment") { draft.save(); draft.finished = false }
                            .disabled(draft.company.isEmpty || draft.title.isEmpty)
                        Divider()
                    }
                    if list.isEmpty && !draft.adding {
                        ContentUnavailableView(draft.finished ? "No completed assessments" : "No assessments yet",systemImage:"calendar",description:Text("Add one or check back after a scan. Application closing dates are on Today."))
                            .frame(maxWidth:.infinity).padding(.top,60)
                    }
                    ForEach(list.sorted { (daysUntil($0.due) ?? 999) < (daysUntil($1.due) ?? 999) }) { d in
                        DeadlineRow(d:d)
                        HStack {
                            Button(draft.finished ? "Reopen" : "Mark complete") {
                                tracker.edit { r in
                                    if draft.finished { r.completed.remove(d.id) } else { r.completed.insert(d.id) }
                                }
                            }
                            if tracker.data.tasks[d.id] != nil && !(RunStore.summary(for:today(),config)?.deadlines ?? []).contains(where: { $0.id == d.id }) {
                                Button("Remove") { tracker.edit { $0.tasks[d.id] = nil; $0.completed.remove(d.id) } }
                            }
                        }.controlSize(.small)
                        Divider()
                    }
                }.textFieldStyle(.roundedBorder).padding(.horizontal,24).padding(.bottom,24)
            }
        }
    }
}
struct ReminderSettings: View {
    @ObservedObject var t = Tracker.shared
    var body: some View {
        Toggle("Remind me the day before and on the due date while Scout is running",isOn:Binding(get:{t.data.reminders},set:{ value in t.edit { $0.reminders = value } }))
        Toggle("Skip summaries with no new roles, deadlines or errors",isOn:Binding(get:{t.data.muteEmpty},set:{ value in t.edit { $0.muteEmpty = value } }))
        Text("These two switches save immediately.").font(.caption).foregroundStyle(.secondary)
    }
}

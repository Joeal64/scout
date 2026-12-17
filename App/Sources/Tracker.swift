import SwiftUI

enum Stage: String, Codable, CaseIterable {
    case saved = "Saved", applied = "Applied", interview = "Interview", offer = "Offer", rejected = "Rejected"
}
extension Role {
    var key: String {
        if let url, !url.isEmpty { return url }
        return [company,title,location].map { $0 ?? "" }.joined(separator:"|")
    }
}
struct Entry: Codable, Identifiable {
    var role: Role
    var stage: Stage
    var updated = Date()
    var id: String { role.key }
}
struct Outreach: Codable {
    var name = "", contact = "", detail = "", message = "", note = ""
    var contacted = false
}
struct Records: Codable {
    var interest: [String:LinkedInInterest]?
    var entries: [String:Entry] = [:]
    var hidden = Set<String>()
    var tasks: [String:Deadline] = [:]
    var completed = Set<String>()
    var contacts: [String:Outreach] = [:]
    var muteEmpty = false
    var reminders = true
    var reminded = Set<String>()
}
final class Tracker: ObservableObject {
    static let shared = Tracker()
    let file: URL
    @Published private(set) var data = Records()
    @Published var warning = ""
    @Published var lastHidden: Role?
    private var locked = false
    init(folder: String = Paths.support) {
        file = URL(fileURLWithPath:folder).appendingPathComponent("marks.json")
        guard FileManager.default.fileExists(atPath:file.path) else { return }
        do { data = try JSONDecoder().decode(Records.self,from:Data(contentsOf:file)) }
        catch { locked = true; warning = "Scout couldn’t read your tracker. The original file has been preserved. Check marks.json in Application Support." }
    }
    @discardableResult func edit(_ update: (inout Records)->Void) -> Bool {
        guard !locked else { return false }
        var copy = data
        update(&copy)
        do {
            try JSONEncoder().encode(copy).write(to:file,options:.atomic)
            data = copy; warning = ""; return true
        } catch { warning = "Couldn’t save changes. Check disk space and try again."; return false }
    }
    func mark(_ role: Role, _ stage: Stage) {
        if edit({ $0.entries[role.key] = Entry(role:role,stage:stage); $0.hidden.remove(role.key) }) { UsageTotals.record(scan:false) }
    }
    func hide(_ role: Role) {
        if edit({ $0.hidden.insert(role.key) }) { lastHidden = role }
    }
    func undo() {
        if let role = lastHidden, edit({ $0.hidden.remove(role.key) }) { lastHidden = nil }
    }
    func collect(_ c: Config) {
        guard let items = RunStore.summary(for: today(),c)?.deadlines, !items.isEmpty else { return }
        let missing = items.filter { data.tasks[$0.id] == nil && !c.deadlines.contains($0) }
        if !missing.isEmpty { edit { records in for item in missing { records.tasks[item.id] = item } } }
    }
    func tasks(_ c: Config) -> [Deadline] {
        var items = Dictionary((c.deadlines + (RunStore.summary(for: today(),c)?.deadlines ?? [])).map { ($0.id,$0) },uniquingKeysWith:{ _,new in new })
        items.merge(data.tasks,uniquingKeysWith:{ _,new in new })
        // The same deadline can arrive twice with different wording (e.g. from two reviews).
        // Keep one per company and due date, preferring the entry with a direct link.
        var best: [String: Deadline] = [:]
        for d in items.values {
            let key = (d.company ?? "").lowercased() + "|" + (d.due ?? "")
            if let cur = best[key], cur.url?.isEmpty == false, d.url?.isEmpty != false { continue }
            if let cur = best[key], (cur.url?.isEmpty == false) == (d.url?.isEmpty == false), (cur.what ?? "").count >= (d.what ?? "").count { continue }
            best[key] = d
        }
        return best.values.sorted { ($0.due ?? "9999") < ($1.due ?? "9999") }
    }
}

struct RoleActions: View {
    let r: Role
    @ObservedObject var tracker = Tracker.shared
    @StateObject private var sheet = ContactSheetState()
    var body: some View {
        HStack {
            if let entry = tracker.data.entries[r.key] {
                Menu(entry.stage.rawValue) {
                    ForEach(Stage.allCases,id:\.self) { stage in Button(stage.rawValue) { tracker.mark(r,stage) } }
                    Divider()
                    Button("Stop tracking and remove draft") { tracker.edit { $0.entries[r.key] = nil; $0.contacts[r.key] = nil } }
                }.fixedSize()
            } else {
                Button("Save") { tracker.mark(r,.saved) }
                Button("Mark applied") { tracker.mark(r,.applied) }
                Button("Hide") { tracker.hide(r) }
            }
            Button("Recruiter draft…") { sheet.open = true }
        }.controlSize(.small)
        .sheet(isPresented:$sheet.open) { ContactEditor(role:r) }
    }
}
final class ContactSheetState: ObservableObject {
    @Published var open = false
    @Published var draft = Outreach()
    @Published var status = ""
    @Published var filter = "All"
}
struct ContactEditor: View {
    let role: Role
    @StateObject private var state = ContactSheetState()
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Recruiter outreach").font(.title2.bold())
            Text([role.title,role.company].compactMap{$0}.joined(separator:" · ")).foregroundStyle(.secondary)
            TextField("Recruiter name",text:$state.draft.name)
            TextField("Recruiter email or LinkedIn profile URL",text:$state.draft.contact)
            TextField("One relevant skill or project, in your own words",text:$state.draft.detail)
            Button("Create connection note and message") {
                let d = state.draft
                let hi = d.name.isEmpty ? "Hello" : "Hi " + d.name
                let job = (role.title ?? "role") + " at " + (role.company ?? "your company")
                let work = d.detail.isEmpty ? "" : " My relevant experience includes " + d.detail + "."
                state.draft.note = "\(hi), I’m interested in the \(job) position. Would you be open to connecting?"
                state.draft.message = "\(hi),\n\nI’m interested in the \(job) position.\(work) Which skills would you most like applicants to demonstrate?\n\nThanks for your time."
            }
            Text("Connection note").font(.headline)
            TextField("Edit your note",text:$state.draft.note,axis:.vertical).lineLimit(1...3)
            Text("Message").font(.headline)
            TextEditor(text:$state.draft.message).frame(height:100).border(Color.secondary.opacity(0.3))
            HStack {
                Button("Copy note") { copy(state.draft.note) }.disabled(state.draft.note.isEmpty)
                Button("Copy message") { copy(state.draft.message) }.disabled(state.draft.message.isEmpty)
                if let u = URL(string:state.draft.contact), u.scheme == "https", ["linkedin.com","www.linkedin.com"].contains(u.host ?? "") {
                    Button("Open profile ↗") { openURL(u.absoluteString) }
                } else if state.draft.contact.range(of:#"^[^\s@?&#/]+@[^\s@?&#/]+\.[a-zA-Z]+$"#,options:.regularExpression) != nil {
                    Button("Open email draft") {
                        var url = URLComponents()
                        url.scheme = "mailto"; url.path = state.draft.contact
                        url.queryItems = [URLQueryItem(name:"subject",value:role.title),URLQueryItem(name:"body",value:state.draft.message)]
                        if let u = url.url { NSWorkspace.shared.open(u) }
                    }
                }
            }
            Toggle("I’ve contacted this recruiter",isOn:$state.draft.contacted)
            Text(state.status.isEmpty ? "Scout never sends this for you." : state.status).foregroundStyle(.secondary)
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Save draft") {
                    let t = Tracker.shared
                    if t.edit({ records in
                        records.contacts[role.key] = state.draft
                        if records.entries[role.key] == nil { records.entries[role.key] = Entry(role:role,stage:.saved) }
                    }) { dismiss() } else { state.status = t.warning }
                }
            }
        }.textFieldStyle(.roundedBorder).padding(22).frame(width:510)
        .onAppear { state.draft = Tracker.shared.data.contacts[role.key] ?? Outreach() }
    }
    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text,forType:.string)
        state.status = "Copied to clipboard."
    }
}

struct ApplicationsPage: View {
    @ObservedObject var tracker = Tracker.shared
    @StateObject private var state = ContactSheetState()
    var body: some View {
        let entries = tracker.data.entries.values.filter { state.filter == "All" || $0.stage.rawValue == state.filter }.sorted { $0.updated != $1.updated ? $0.updated > $1.updated : ($0.role.title ?? "") < ($1.role.title ?? "") }
        VStack(spacing:0) {
            Header(title:"Applications",subtitle:"Track progress and follow up with recruiters",icon:"briefcase")
            Picker("Filter by stage",selection:$state.filter) {
                Text("All").tag("All")
                ForEach(Stage.allCases,id:\.self) { stage in Text(stage.rawValue).tag(stage.rawValue) }
            }.pickerStyle(.segmented).labelsHidden().frame(maxWidth:560,alignment:.leading)
                .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,24).padding(.vertical,12)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0) {
                    if entries.isEmpty {
                        ContentUnavailableView("No roles here yet",systemImage:"bookmark",description:Text("Save a role from Today or History. Change its stage as your application progresses."))
                            .frame(maxWidth:.infinity).padding(.top,60)
                    }
                    ForEach(entries) { entry in
                        VStack(alignment:.leading,spacing:4) {
                            RoleCard(r:entry.role)
                            if let d = tracker.data.contacts[entry.id] {
                                Label((d.contacted ? "Contacted" : "Draft saved") + " · " + d.name, systemImage:"person.crop.circle")
                                    .font(.callout).foregroundStyle(.secondary).padding(.bottom,8)
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                    if !tracker.data.hidden.isEmpty {
                        Button("Restore all hidden roles (\(tracker.data.hidden.count))") { tracker.edit { $0.hidden.removeAll() }; tracker.lastHidden = nil }
                            .padding(.top,12)
                    }
                }.padding(.horizontal,24).padding(.bottom,24)
            }
        }
    }
}

// Settings: what to look for, where, sources, schedule, AI review, notifications.
import SwiftUI

final class SettingsModel: ObservableObject {
    let store: ConfigStore
    @Published var c: Config
    @Published var status = ""
    @Published var launchAtLogin = LoginItem.enabled
    let agents = AgentsModel()
    init(store: ConfigStore) { self.store = store; c = store.config }
    func save() -> Bool {
        store.config = c
        status = store.save()
        LoginItem.set(launchAtLogin)
        return status.hasPrefix("Saved")
    }
}

/// Edits a list as comma-separated text and shows it as chips.
struct ListField: View {
    let label: String; @Binding var items: [String]; let hint: String
    @StateObject private var draft = BriefDraft()
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12, weight: .semibold))
            TextField(hint, text: $draft.titles).textFieldStyle(.roundedBorder)
                .onAppear { draft.titles = items.joined(separator:", ") }
                .onChange(of:items) { _,list in
                    if BriefDraft.terms(draft.titles) != list { draft.titles = list.joined(separator:", ") }
                }
                .onChange(of:draft.titles) { _,value in items = BriefDraft.terms(value) }
            let rows = stride(from: 0, to: items.count, by: 4).map { Array(items[$0..<min($0 + 4, items.count)]) }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(rows.indices, id: \.self) { i in HStack(spacing: 4) { ForEach(rows[i], id: \.self) { Pill(text: $0, color: i % 2 == 0 ? teal : violet) } } }
            }
        }
    }
}

struct CompaniesEditor: View {
    @Binding var companies: [Company]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Company job boards (Greenhouse, Lever or Ashby)").font(.system(size: 12, weight: .semibold))
            ForEach(companies.indices, id: \.self) { i in
                HStack {
                    TextField("Name", text: $companies[i].name).textFieldStyle(.roundedBorder).frame(width: 130)
                    Picker("", selection: $companies[i].ats) {
                        Text("Greenhouse").tag("greenhouse"); Text("Lever").tag("lever"); Text("Ashby").tag("ashby")
                    }.labelsHidden().frame(width: 120)
                    TextField("Board id, e.g. stripe", text: $companies[i].board).textFieldStyle(.roundedBorder)
                    Button { companies.remove(at: i) } label: { Image(systemName: "minus.circle.fill").foregroundColor(.red) }.buttonStyle(.plain)
                }
            }
            Button { companies.append(Company()) } label: { Label("Add company", systemImage: "plus.circle.fill") }.buttonStyle(.plain).foregroundColor(teal)
            Text("The board id is the name in the careers link, e.g. boards.greenhouse.io/**stripe**.").font(.system(size: 10)).foregroundColor(.secondary)
        }
    }
}

struct SettingsForm: View {
    @ObservedObject var model: SettingsModel
    var body: some View {
        VStack(spacing: 12) {
            Card(title: "What you're looking for", icon: "target") {
                SearchBrief(model: model)
                Picker("Level", selection: $model.c.profile.level) {
                    Text("Student / internship").tag("student"); Text("Graduate").tag("graduate"); Text("Junior").tag("junior")
                    Text("Mid-level").tag("mid"); Text("Senior").tag("senior")
                }.onChange(of:model.c.profile.level) { _,level in
                    SearchProposal(level:level).apply(to:&model.c)
                }
                HStack {
                    VStack(alignment: .leading) { Text("Graduating (optional)").font(.system(size: 11)); TextField("May 2027", text: $model.c.profile.graduation).textFieldStyle(.roundedBorder) }
                    VStack(alignment: .leading) { Text("Available from").font(.system(size: 11)); TextField("June 2027", text: $model.c.profile.available_from).textFieldStyle(.roundedBorder) }
                }
            }
            Card(title: "Where", icon: "mappin.and.ellipse") {
                ListField(label: "Locations (priority order)", items: $model.c.locations, hint: "Dublin, Ireland, London")
                ListField(label: "Exclude locations", items: $model.c.exclude_locations, hint: "e.g. a country you can't work in")
                Toggle("Include remote roles", isOn: $model.c.remote_ok)
            }
            Card(title: "Roles", icon: "briefcase") {
                ListField(label: "Level words in the job title (any)", items: $model.c.title_include, hint: "graduate, junior, entry")

                ListField(label: "Skip titles containing", items: $model.c.title_exclude, hint: "senior, manager")
                Stepper("Skip roles asking for more than \(model.c.max_years_experience) year\(model.c.max_years_experience == 1 ? "" : "s") experience", value: $model.c.max_years_experience, in: 0...15)
                Picker("Posted within", selection: $model.c.posted_within_days) {
                    Text("Last 24 hours").tag(1); Text("Last 7 days").tag(7); Text("Last 30 days").tag(30); Text("Any time").tag(0)
                }
                ListField(label: "Other rules for the AI reviewer", items: $model.c.exclude_rules, hint: "e.g. no roles needing a Master's")
                Toggle("Include internships at big firms", isOn: $model.c.big_firm_internships)
            }
            Card(title: "Sources", icon: "network") {
                Toggle("Arbeitnow (Europe-wide job board)", isOn: $model.c.sources.arbeitnow)
                Toggle("Remotive (remote software jobs)", isOn: $model.c.sources.remotive)
                PackPicker(selected: $model.c.sources.packs)
                DisclosureGroup("Your own companies (\(model.c.sources.companies.count))") { CompaniesEditor(companies: $model.c.sources.companies) }
                if !model.c.usesWorkspace {
                    Divider()
                    Toggle("LinkedIn (slower, can be rate-limited)", isOn: $model.c.sources.linkedin)
                    if model.c.sources.linkedin {
                        TextField("LinkedIn location, e.g. Ireland", text: $model.c.sources.linkedin_location).textFieldStyle(.roundedBorder)
                        Label("LinkedIn often limits how fast it can be read, so Scout waits 8 seconds between pages and backs off when it's blocked. Scans with LinkedIn can take several minutes, and timeouts are likely. LinkedIn's terms don't allow automated access, so use this at your own risk. LinkedIn results skip the description checks (years of experience, flags).",
                              systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if model.c.usesWorkspace {
                    Divider()
                    Text("Workspace scanner").font(.system(size: 12, weight: .semibold))
                    Toggle("Generic job platforms only (no single-employer boards)", isOn: $model.c.sources.generic_platforms_only)
                    Toggle("GradIreland", isOn: $model.c.sources.gradireland)
                    Toggle("LinkedIn", isOn: $model.c.sources.linkedin)
                    if model.c.sources.linkedin {
                        HStack {
                            TextField("LinkedIn location", text: $model.c.sources.linkedin_location).textFieldStyle(.roundedBorder)
                            Stepper("Last \(model.c.sources.linkedin_days) days", value: $model.c.sources.linkedin_days, in: 1...14)
                        }
                    }
                    Toggle("Local part-time check", isOn: $model.c.local_part_time.enabled)
                    if model.c.local_part_time.enabled {
                        TextField("Areas", text: $model.c.local_part_time.areas).textFieldStyle(.roundedBorder)
                        Stepper("Within \(model.c.local_part_time.radius_km) km", value: $model.c.local_part_time.radius_km, in: 5...60, step: 5)
                    }
                }
            }
            Card(title: "Schedule", icon: "sunrise") {
                Toggle("Scan once a day, on first login, wake or unlock", isOn: $model.c.schedule.enabled)
                Stepper("Not before \(model.c.schedule.earliest_hour):00", value: $model.c.schedule.earliest_hour, in: 0...12)
                Toggle("Open Scout when you log in", isOn: $model.launchAtLogin)
            }
            Card(title: "Setup", icon: "wand.and.stars") {
                Text("Go through the first-run setup again: AI agents, the browser extension, roles, locations and sources.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Run setup again") { NotificationCenter.default.post(name: .scoutRunSetup, object: nil) }
            }
            Card(title: "Email links", icon: "envelope") {
                TextField("The Gmail address your job emails go to", text: $model.c.gmail_account).textFieldStyle(.roundedBorder)
                Text("Scout adds this to every \"View invitation\" link so Gmail opens the right account, even if another Google account is your browser's default.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Card(title: "Your projects", icon: "hammer") {
                Text("List things you've built, with links. When Scout suggests project ideas for a recruiter message, it checks these first, so you can share something you already have instead of building a new demo.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                TextEditor(text: $model.c.portfolio).font(.system(size: 12)).frame(height: 80)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }
            Card(title: "AI review (optional)", icon: "sparkles") {
                SetupSearchButton(model: model)
                AgentSetup(agents: model.agents, mode: $model.c.ai.mode, quick: $model.c.ai.quick_review)
                Text("Extra instructions for the reviewer").font(.system(size: 12, weight: .semibold))
                TextEditor(text: $model.c.extra_instructions).font(.system(size: 12)).frame(height: 60)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }
            Card(title: "Notifications", icon: "bell.badge") {
                ReminderSettings()
                Toggle("Summary popup when the run finishes", isOn: $model.c.notify.summary_popup)
                Toggle("Error popup when something fails", isOn: $model.c.notify.error_popup)
                Toggle("Play a sound", isOn: $model.c.notify.sound)
            }
            Card(title: "Advanced", icon: "folder.badge.gearshape") {
                HStack {
                    TextField("Workspace folder (leave empty for the built-in engine)", text: $model.c.workspace).textFieldStyle(.roundedBorder)
                    Button("Choose…") {
                        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false
                        if p.runModal() == .OK, let u = p.url { model.c.workspace = u.path }
                    }
                }
                Text("A workspace is your own scanner folder with morning.sh and scan_progress.sh. Scout then shows its progress and results instead.")
                    .font(.system(size: 10)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SettingsPage: View {
    @StateObject var model: SettingsModel
    let onSaved: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Settings", subtitle: model.c.usesWorkspace ? "Changes also update your agents' scan prompt" : "What Scout looks for each morning", icon: "slider.horizontal.3")
            ScrollView { SettingsForm(model: model).padding(14) }
            Divider()
            HStack {
                Text(model.status).font(.system(size: 11)).foregroundColor(model.status.hasPrefix("Saved") ? .green : .red)
                Spacer()
                Button("Save") { if model.save() { onSaved() } }.keyboardShortcut("s")
            }.padding(12)
        }
    }
}

extension Notification.Name { static let scoutRunSetup = Notification.Name("ScoutRunSetup") }


/// Tick ready-made company lists instead of typing board ids.
struct PackPicker: View {
    @Binding var selected: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Company lists").font(.system(size: 12, weight: .semibold))
            Text("Scout checks every company's own job board in the lists you tick. Each board was checked to be live when the list was made.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach(Packs.all) { pack in
                Toggle(isOn: Binding(get: { selected.contains(pack.id) },
                                     set: { on in if on { selected.append(pack.id) } else { selected.removeAll { $0 == pack.id } } })) {
                    HStack {
                        Text(pack.title)
                        Text("\(pack.companies.count) companies").font(.caption).foregroundStyle(.secondary)
                    }
                }.help(pack.companies.prefix(12).map(\.name).joined(separator: ", ") + (pack.companies.count > 12 ? "…" : ""))
            }
            let total = Set(Packs.all.filter { selected.contains($0.id) }.flatMap { $0.companies.map { $0.ats + $0.board } }).count
            Text("\(total) companies selected. More companies make the scan take longer (about 1 second each).").font(.caption).foregroundStyle(.secondary)
        }
    }
}

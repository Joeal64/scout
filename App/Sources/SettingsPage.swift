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

/// A plain-English line under a setting.
struct Explain: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View { Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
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
                Explain("Changing the level resets the title words and experience limit below to sensible ones for that level.")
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
                Explain("A job title needs at least one of these words. This is how Scout tells a graduate role from a senior one.")
                ListField(label: "Skip titles containing", items: $model.c.title_exclude, hint: "senior, manager")
                Stepper("Skip roles asking for more than \(model.c.max_years_experience) year\(model.c.max_years_experience == 1 ? "" : "s") experience", value: $model.c.max_years_experience, in: 0...15)
                Picker("Posted within", selection: $model.c.posted_within_days) {
                    Text("Last 24 hours").tag(1); Text("Last 7 days").tag(7); Text("Last 30 days").tag(30); Text("Any time").tag(0)
                }
                Explain("Older roles are hidden. Some boards don't say when a role was posted, so those are always kept.")
                ListField(label: "Other rules for the AI", items: $model.c.exclude_rules, hint: "e.g. no roles needing a Master's")
                Explain("Only used when Claude Code or Codex runs the scan. Write them how you'd say them to a friend.")
                Toggle("Include internships at big firms", isOn: $model.c.big_firm_internships)
            }
            Card(title: "Where Scout looks", icon: "network") {
                SourcesPicker(c: $model.c)
                WideDisclosure("Your own companies (\(model.c.sources.companies.count))") { CompaniesEditor(companies: $model.c.sources.companies) }
                if model.c.usesWorkspace {
                    Divider()
                    Text("Workspace scanner").font(.system(size: 12, weight: .semibold))
                    Toggle("Generic job platforms only (no single-employer boards)", isOn: $model.c.sources.generic_platforms_only)
                    Toggle("GradIreland", isOn: $model.c.sources.gradireland)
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
            Card(title: "Who runs the scan", icon: "sparkles") {
                AgentSetup(agents: model.agents, ai: $model.c.ai, quick: $model.c.ai.quick_review, workspace: model.c.usesWorkspace)
                SetupSearchButton(model: model)
                Text("Extra instructions for the AI").font(.system(size: 12, weight: .semibold))
                TextEditor(text: $model.c.extra_instructions).font(.system(size: 12)).frame(height: 60)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }
            Card(title: "Schedule", icon: "sunrise") {
                Toggle("Scan once a day, on first login, wake or unlock", isOn: $model.c.schedule.enabled)
                Stepper("Not before \(model.c.schedule.earliest_hour):00", value: $model.c.schedule.earliest_hour, in: 0...12)
                Explain("Scout runs the first time you use your Mac each day, after this hour. You can always run it yourself with ⌘R.")
                Toggle("Open Scout when you log in", isOn: $model.launchAtLogin)
                Explain("Needed for the daily scan. Scout only sits in the menu bar until there's something to show.")
            }
            Card(title: "Email links", icon: "envelope") {
                TextField("The Gmail address your job emails go to", text: $model.c.gmail_account).textFieldStyle(.roundedBorder)
                Explain("If you have more than one Google account, Gmail opens the first one by default and says it can't find the email. Add the address here and \"View invitation\" opens the right account.")
            }
            Card(title: "Your projects", icon: "hammer") {
                Explain("List things you've built, with links. When Scout suggests projects to mention to a recruiter, it checks these first, so you can share something you already have instead of building a new demo.")
                TextEditor(text: $model.c.portfolio).font(.system(size: 12)).frame(height: 80)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }
            Card(title: "Notifications", icon: "bell.badge") {
                ReminderSettings()
                Toggle("Summary popup when the run finishes", isOn: $model.c.notify.summary_popup)
                Toggle("Error popup when something fails", isOn: $model.c.notify.error_popup)
                Toggle("Play a sound", isOn: $model.c.notify.sound)
            }
            Card(title: "Setup", icon: "wand.and.stars") {
                Button("Run setup again") { NotificationCenter.default.post(name: .scoutRunSetup, object: nil) }
            }
            Card(title: "Advanced", icon: "folder.badge.gearshape") {
                HStack {
                    TextField("Workspace folder (leave empty for the built-in engine)", text: $model.c.workspace).textFieldStyle(.roundedBorder)
                    Button("Choose…") {
                        let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false
                        if p.runModal() == .OK, let u = p.url { model.c.workspace = u.path }
                    }
                }
                Explain("Most people should leave this empty. It's for people who wrote their own scanner scripts and want Scout to show their results.")
            }
        }
    }
}

/// Job boards, company lists and web search, with what each one means. Used in Settings and setup.
struct SourcesPicker: View {
    @Binding var c: Config
    static let webSites = [("ie.indeed.com", "Indeed"), ("irishjobs.ie", "IrishJobs"), ("gradireland.com", "GradIreland"),
                           ("jobs.ie", "Jobs.ie"), ("glassdoor.ie", "Glassdoor"), ("uk.indeed.com", "Indeed UK")]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Job boards Scout reads").font(.system(size: 12, weight: .semibold))
            Explain("Scout downloads every listing from these itself. It's fast, free and doesn't miss anything on the board.")
            Toggle("Simplify's new-grad list (graduate roles, worldwide)", isOn: $c.sources.simplify)
            if c.sources.simplify { Explain("A free list on GitHub that Simplify and volunteers keep up to date by hand. It's one of the best sources for graduate tech roles. Scout only reads it, it isn't connected to Simplify.") }
            Toggle("Arbeitnow (jobs across Europe)", isOn: $c.sources.arbeitnow)
            Toggle("Remotive (remote software jobs)", isOn: $c.sources.remotive)
            Toggle("RemoteOK (remote jobs)", isOn: $c.sources.remoteok)
            Toggle("Himalayas (remote jobs)", isOn: $c.sources.himalayas)
            Toggle("Jobicy (remote jobs)", isOn: $c.sources.jobicy)
            Toggle("Working Nomads (remote jobs)", isOn: $c.sources.workingnomads)
            if c.sources.remoteok || c.sources.himalayas || c.sources.jobicy || c.sources.workingnomads || c.sources.remotive {
                Explain("Heads up: the remote boards are mostly experienced roles. They rarely have graduate jobs, so expect few matches from them.")
            }
            Toggle("LinkedIn (slower)", isOn: $c.sources.linkedin)
            if c.sources.linkedin {
                if !c.usesWorkspace { TextField("LinkedIn location, e.g. Ireland", text: $c.sources.linkedin_location).textFieldStyle(.roundedBorder) }
                Label("No LinkedIn login needed: Scout reads LinkedIn's public job pages. LinkedIn limits how fast it can be read, so Scout waits between pages and backs off when it's blocked. Scans can take several minutes and timeouts are likely. LinkedIn's terms don't allow automated access, so use it at your own risk. Scout can't read LinkedIn descriptions, so the experience and dealbreaker checks are skipped for these.",
                      systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            PackPicker(selected: $c.sources.packs)
            Divider()
            Text("Web search by your AI").font(.system(size: 12, weight: .semibold))
            Explain("Some sites, like Indeed and IrishJobs, block apps from reading them, so Scout can't download their listings. Instead, Claude Code or Codex searches them the way you would on Google and opens the roles it finds. That's slower, it uses your AI plan, and it only finds what shows up in search, so it can miss roles. It only works when Claude Code or Codex runs the scan.")
            ForEach(Self.webSites, id: \.0) { site in
                Toggle(site.1, isOn: Binding(get: { c.sources.agent_sites.contains(site.0) },
                                             set: { on in if on { c.sources.agent_sites.append(site.0) } else { c.sources.agent_sites.removeAll { $0 == site.0 } } }))
                    .disabled(!["claude","codex"].contains(c.ai.mode))
            }
            if !["claude","codex"].contains(c.ai.mode) { Explain("Pick Claude Code or Codex under \"Who runs the scan\" to use these.").foregroundStyle(.orange) }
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

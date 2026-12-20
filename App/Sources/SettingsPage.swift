// Settings: what to look for, where, sources, schedule, AI review, notifications.
import SwiftUI

final class SettingsModel: ObservableObject {
    let store: ConfigStore
    @Published var c: Config
    @Published var status = ""
    @Published var shareUsage = UsageTotals.enabled
    @Published var launchAtLogin = LoginItem.enabled
    let agents = AgentsModel()
    init(store: ConfigStore) { self.store = store; c = store.config }
    var dirty:Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(c)) != (try? encoder.encode(store.config)) ||
            shareUsage != UsageTotals.enabled || launchAtLogin != LoginItem.enabled
    }
    func revert() {
        c = store.config
        shareUsage = UsageTotals.enabled
        launchAtLogin = LoginItem.enabled
        status = ""
    }
    func save() -> Bool {
        store.config = c
        status = store.save()
        LoginItem.set(launchAtLogin)
        if status.hasPrefix("Saved") { UsageTotals.enabled = shareUsage }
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
                ForEach(rows.indices, id: \.self) { i in HStack(spacing: 4) { ForEach(rows[i], id: \.self) { Pill(text: $0, color: i % 2 == 0 ? ink : violet) } } }
            }
        }
    }
}

struct CompaniesEditor: View {
    @Binding var companies: [Company]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Company job boards").font(.system(size: 12, weight: .semibold))
            ForEach(companies.indices, id: \.self) { i in
                HStack {
                    TextField("Name", text: $companies[i].name).textFieldStyle(.roundedBorder).frame(width: 130)
                    Picker("", selection: $companies[i].ats) {
                        Text("Greenhouse").tag("greenhouse"); Text("Lever").tag("lever"); Text("Ashby").tag("ashby"); Text("SmartRecruiters").tag("smartrecruiters"); Text("Workable").tag("workable"); Text("Workday").tag("workday")
                    }.labelsHidden().frame(width: 120)
                    TextField("Board id, e.g. stripe", text: $companies[i].board).textFieldStyle(.roundedBorder)
                    Button { companies.remove(at: i) } label: { Image(systemName: "minus.circle.fill").foregroundColor(.red) }.buttonStyle(.plain)
                }
            }
            Button { companies.append(Company()) } label: { Label("Add company", systemImage: "plus.circle.fill") }.buttonStyle(.plain).foregroundColor(ink)
            Text("Use the name from the careers link, like boards.greenhouse.io/**stripe**. For Workday, use the start and end of the link, like **stryker.wd1/StrykerCareers**.").font(.system(size: 10)).foregroundColor(.secondary)
        }
    }
}

/// A plain-English line under a setting.
struct Explain: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View { Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
}

/// A comma-separated list as one Settings row: label on the left, text on the right.
struct CommaField: View {
    let label: String; @Binding var items: [String]; let hint: String
    @StateObject private var draft = BriefDraft()
    var body: some View {
        TextField(label, text: $draft.titles, prompt: Text(hint))
            .onAppear { draft.titles = items.joined(separator: ", ") }
            .onChange(of: items) { _, list in if BriefDraft.terms(draft.titles) != list { draft.titles = list.joined(separator: ", ") } }
            .onChange(of: draft.titles) { _, value in items = BriefDraft.terms(value) }
    }
}

/// A switch with a short grey line under its name, like System Settings.
struct SubToggle: View {
    let title: String; let detail: String; @Binding var isOn: Bool
    init(_ title: String, _ detail: String = "", isOn: Binding<Bool>) { self.title = title; self.detail = detail; _isOn = isOn }
    var body: some View {
        Toggle(isOn: $isOn) {
            Text(title)
            if !detail.isEmpty { Text(detail) }
        }
    }
}

struct SettingsForm: View {
    @ObservedObject var model: SettingsModel
    @StateObject private var brief = BriefDraft()
    var body: some View {
        Form {
            Section {
                CommaField(label: "Job titles", items: $model.c.field_keywords, hint: "Nurse, Accountant, Designer")
                TextField("Ideal role", text: $model.c.profile.looking_for, prompt: Text("Optional"), axis: .vertical).lineLimit(1...3)
                LabeledContent("Set up with AI") { Button("Describe your search or add a CV…") { brief.presented = true } }
            } header: { Text("Search") }
            Section {
                Picker("Level", selection: $model.c.profile.level) {
                    Text("Student or internship").tag("student"); Text("Graduate").tag("graduate"); Text("Junior").tag("junior")
                    Text("Mid-level").tag("mid"); Text("Senior").tag("senior"); Text("Any level").tag("any")
                }.onChange(of: model.c.profile.level) { _, level in SearchProposal(level: level).apply(to: &model.c) }
                TextField("Graduating", text: $model.c.profile.graduation, prompt: Text("Month and year"))
                TextField("Available from", text: $model.c.profile.available_from, prompt: Text("Month and year"))
            } header: { Text("You") } footer: { Text("Changing the level also updates the title words and experience below.") }
            Section {
                CommaField(label: "Locations", items: $model.c.locations, hint: "Manchester, Berlin")
                CommaField(label: "Exclude", items: $model.c.exclude_locations, hint: "None")
                Toggle("Include remote roles", isOn: $model.c.remote_ok)
            } header: { Text("Location") } footer: { Text("List locations in order of preference.") }
            Section {
                CommaField(label: "Title must include", items: $model.c.title_include, hint: "graduate, junior")
                CommaField(label: "Skip titles with", items: $model.c.title_exclude, hint: "senior, manager")
                Stepper("Up to \(model.c.max_years_experience) year\(model.c.max_years_experience == 1 ? "" : "s") of experience", value: $model.c.max_years_experience, in: 0...15)
                Picker("Posted within", selection: $model.c.posted_within_days) {
                    Text("24 hours").tag(1); Text("7 days").tag(7); Text("30 days").tag(30); Text("Any time").tag(0)
                }
                Toggle("Include internships at big firms", isOn: $model.c.big_firm_internships)
                CommaField(label: "Other rules for the AI", items: $model.c.exclude_rules, hint: "No roles needing a Master's")
            } header: { Text("Roles") }
            Section {
                SubToggle("Simplify new-grad list", "Graduate tech roles worldwide", isOn: $model.c.sources.simplify)
                SubToggle("GradIreland", "Graduate jobs in Ireland, with closing dates", isOn: $model.c.sources.gradireland)
                SubToggle("Arbeitnow", "Jobs across Europe", isOn: $model.c.sources.arbeitnow)
                SubToggle("Remotive", "Remote jobs", isOn: $model.c.sources.remotive)
                SubToggle("RemoteOK", "Remote jobs", isOn: $model.c.sources.remoteok)
                SubToggle("Himalayas", "Remote jobs", isOn: $model.c.sources.himalayas)
                SubToggle("Jobicy", "Remote jobs", isOn: $model.c.sources.jobicy)
                SubToggle("Working Nomads", "Remote jobs", isOn: $model.c.sources.workingnomads)
                SubToggle("LinkedIn", "Slower, and LinkedIn sometimes blocks it", isOn: $model.c.sources.linkedin)
                if model.c.sources.linkedin && !model.c.usesWorkspace {
                    InterestSettings(s:$model.c.sources)
                    TextField("LinkedIn location", text: $model.c.sources.linkedin_location, prompt: Text("Your first location"))
                }
            } header: { Text("Job boards") } footer: {
                Text(model.c.sources.linkedin ? "LinkedIn doesn't allow apps to read its jobs, so use it at your own risk. Its roles skip the experience check." : "The remote boards rarely have graduate roles.")
            }
            Section {
                ForEach(Packs.all) { pack in
                    Toggle(isOn: Binding(get: { model.c.sources.packs.contains(pack.id) },
                                         set: { on in if on { model.c.sources.packs.append(pack.id) } else { model.c.sources.packs.removeAll { $0 == pack.id } } })) {
                        Text(pack.title); Text("\(pack.companies.count) companies")
                    }.help(pack.companies.prefix(12).map(\.name).joined(separator: ", ") + (pack.companies.count > 12 ? "…" : ""))
                }
                DisclosureGroup("Your own companies (\(model.c.sources.companies.count))") { CompaniesEditor(companies: $model.c.sources.companies) }
            } header: { Text("Companies") } footer: {
                let total = Set(Packs.all.filter { model.c.sources.packs.contains($0.id) }.flatMap { $0.companies.map { $0.ats + $0.board } }).count
                Text("\(total) companies. Each one adds about a second to the scan.")
            }
            Section {
                ForEach(SourcesPicker.webSites, id: \.0) { site in
                    Toggle(site.1, isOn: Binding(get: { model.c.sources.agent_sites.contains(site.0) },
                                                 set: { on in if on { model.c.sources.agent_sites.append(site.0) } else { model.c.sources.agent_sites.removeAll { $0 == site.0 } } }))
                }.disabled(!["claude","codex"].contains(model.c.ai.mode))
            } header: { Text("Searched by your AI") } footer: {
                Text(["claude","codex"].contains(model.c.ai.mode)
                     ? "These sites don't let apps read them, so your AI searches them instead. It's slower and can miss roles."
                     : "Choose Claude Code or Codex on the AI page to search these.")
            }
            if model.c.usesWorkspace {
                Section {
                    Toggle("Job platforms only", isOn: $model.c.sources.generic_platforms_only)
                    if model.c.sources.linkedin {
                        TextField("LinkedIn location", text: $model.c.sources.linkedin_location)
                        Stepper("LinkedIn: last \(model.c.sources.linkedin_days) days", value: $model.c.sources.linkedin_days, in: 1...14)
                    }
                    Toggle("Local part-time jobs", isOn: $model.c.local_part_time.enabled)
                    if model.c.local_part_time.enabled {
                        TextField("Areas", text: $model.c.local_part_time.areas)
                        Stepper("Within \(model.c.local_part_time.radius_km) km", value: $model.c.local_part_time.radius_km, in: 5...60, step: 5)
                    }
                } header: { Text("Your scanner") }
            }
            Section {
                Toggle("Scan automatically each day", isOn: $model.c.schedule.enabled)
                Picker("Not before", selection: $model.c.schedule.earliest_hour) {
                    ForEach(0...12, id: \.self) { h in Text(String(format: "%02d:00", h)).tag(h) }
                }.disabled(!model.c.schedule.enabled)
                Toggle("Open at login", isOn: $model.launchAtLogin)
            } header: { Text("Schedule") } footer: { Text("Scout scans the first time you use your Mac each day.") }
            Section {
                ReminderSettings()
                Toggle("Show a summary when a scan finishes", isOn: $model.c.notify.summary_popup)
                Toggle("Show problems when a scan fails", isOn: $model.c.notify.error_popup)
                Toggle("Play a sound", isOn: $model.c.notify.sound)
            } header: { Text("Notifications") }
            Section {
                Toggle("Share usage totals",isOn:$model.shareUsage)
            } header: { Text("Privacy") } footer: { Text("Sends a count of your scans and saved roles. No IDs or job details.").font(.caption) }
            Section {
                TextField("Gmail address", text: $model.c.gmail_account, prompt: Text("Optional"))
            } header: { Text("Email") } footer: { Text("Opens your invitations in the right Google account.") }
            Section {
                TextEditor(text: $model.c.portfolio).font(.body).frame(minHeight: 70)
            } header: { Text("Your projects") } footer: { Text("Things you've built, with links. Scout suggests these when you need a project to talk about.") }
            Section {
                LabeledContent("Scanner folder") {
                    HStack {
                        Text(model.c.workspace.isEmpty ? "Built in" : (model.c.workspace as NSString).lastPathComponent).foregroundStyle(.secondary)
                        Button("Choose…") {
                            let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false
                            if p.runModal() == .OK, let u = p.url { model.c.workspace = u.path }
                        }
                        if !model.c.workspace.isEmpty { Button("Use built in") { model.c.workspace = "" } }
                    }
                }
                LabeledContent("Setup") { Button("Run setup again") { NotificationCenter.default.post(name: .scoutRunSetup, object: nil) } }
            } header: { Text("Advanced") } footer: { Text("Only change the scanner folder if you have your own scanner scripts.") }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $brief.presented) { BriefEditor(model: model) }
    }
}

/// Job boards, company lists and web search, with what each one means. Used in Settings and setup.
struct SourcesPicker: View {
    @Binding var c: Config
    static let webSites = [("ie.indeed.com", "Indeed"), ("irishjobs.ie", "IrishJobs"),
                           ("jobs.ie", "Jobs.ie"), ("glassdoor.ie", "Glassdoor"), ("uk.indeed.com", "Indeed UK")]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Job boards Scout reads").font(.system(size: 12, weight: .semibold))
            Toggle("Simplify's new-grad list (graduate roles, worldwide)", isOn: $c.sources.simplify)
            if c.sources.simplify { Explain("A free list of graduate tech roles, kept up to date by volunteers.") }
            Toggle("GradIreland (graduate jobs in Ireland)", isOn: $c.sources.gradireland)
            Toggle("Arbeitnow (jobs across Europe)", isOn: $c.sources.arbeitnow)
            Toggle("Remotive (remote jobs)", isOn: $c.sources.remotive)
            Toggle("RemoteOK (remote jobs)", isOn: $c.sources.remoteok)
            Toggle("Himalayas (remote jobs)", isOn: $c.sources.himalayas)
            Toggle("Jobicy (remote jobs)", isOn: $c.sources.jobicy)
            Toggle("Working Nomads (remote jobs)", isOn: $c.sources.workingnomads)
            if c.sources.remoteok || c.sources.himalayas || c.sources.jobicy || c.sources.workingnomads || c.sources.remotive {
                Explain("These boards rarely have graduate roles.")
            }
            Toggle("LinkedIn (slower)", isOn: $c.sources.linkedin)
            if c.sources.linkedin {
                if !c.usesWorkspace { InterestSettings(s:$c.sources); TextField("LinkedIn location (your first location if empty)", text: $c.sources.linkedin_location).textFieldStyle(.roundedBorder) }
                Label("No login needed. Scans take a few minutes longer and LinkedIn sometimes blocks them. It's against LinkedIn's terms, so use it at your own risk. LinkedIn roles skip the experience check.",
                      systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            PackPicker(selected: $c.sources.packs)
            Divider()
            Text("Web search by your AI").font(.system(size: 12, weight: .semibold))
            Explain("Your AI searches these sites for you. It's slower and uses your plan.")
            ForEach(Self.webSites, id: \.0) { site in
                Toggle(site.1, isOn: Binding(get: { c.sources.agent_sites.contains(site.0) },
                                             set: { on in if on { c.sources.agent_sites.append(site.0) } else { c.sources.agent_sites.removeAll { $0 == site.0 } } }))
                    .disabled(!["claude","codex"].contains(c.ai.mode))
            }
            if !["claude","codex"].contains(c.ai.mode) { Explain("Choose Claude Code or Codex on the AI page to use these.").foregroundStyle(.orange) }
        }
    }
}

struct SettingsPage: View {
    @ObservedObject var model: SettingsModel
    let onSaved: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Settings", subtitle: model.c.usesWorkspace ? "Changes also update your agents' scan prompt" : "What Scout looks for each morning", icon: "slider.horizontal.3")
            SettingsForm(model: model)
            Divider()
            HStack {
                Text(model.status).font(.system(size: 11)).foregroundColor(model.status.hasPrefix("Saved") ? .green : .red)
                Spacer()
                if model.dirty {
                    Text("Unsaved changes").font(.caption).foregroundStyle(.secondary)
                    Button("Revert") { model.revert() }
                }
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
            Text("Tick the lists of companies you want Scout to check.")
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
            Text("\(total) companies selected. The Workday list adds about 10 minutes. The others take about a second per company.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

// First-run setup: optional integrations, then the first scan.
import SwiftUI

final class OnboardingModel: ObservableObject {
    @Published var step = 0
    let settings: SettingsModel
    init(store: ConfigStore) {
        settings = SettingsModel(store: store)
        if store.isFirstRun { settings.c.profile.looking_for = "" }
    }
}

struct OnboardingView: View {
    @ObservedObject var m: OnboardingModel
    @ObservedObject var s: SettingsModel
    let finish: (_ runNow: Bool) -> Void
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                VStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
                    Text(["Welcome to Scout", "AI setup (optional)", "Browser extension (optional)", "What are you looking for?", "Where?", "You're set"][m.step])
                        .font(.system(size: 20, weight: .bold)).foregroundColor(.primary)
                    HStack(spacing: 6) { ForEach(0..<6) { i in Capsule().fill(i <= m.step ? teal : Color.secondary.opacity(0.25)).frame(width: 26, height: 4) } }
                }
            }.frame(height: 118)
            VStack(alignment: .leading, spacing: 14) {
                ScrollView { VStack(alignment: .leading, spacing: 12) {
                switch m.step {
                case 0:
                    Text("Every morning Scout checks job boards for roles that fit you and shows only what's new, with links and upcoming deadlines, in your menu bar.")
                    Label("No Scout account needed. Optional AI sends text to your provider.", systemImage: "lock.shield")
                    Label("Uses public job board APIs, politely paced.", systemImage: "network")
                    Label("Optional: let Claude Code or Codex double-check the results.", systemImage: "sparkles")
                case 1:
                    Text("Choose a reviewer or continue without AI. To sign in, launch the installed tool once in Terminal and follow its prompts.")
                    SetupSearchButton(model: s)
                    AgentSetup(agents: s.agents, mode: $s.c.ai.mode, quick: $s.c.ai.quick_review)
                case 2:
                    ExtensionSetup()
                case 3:
                    SearchBrief(model: s)
                    Picker("Level", selection: $s.c.profile.level) {
                        Text("Student / internship").tag("student"); Text("Graduate").tag("graduate"); Text("Junior").tag("junior"); Text("Mid-level").tag("mid"); Text("Senior").tag("senior")
                    }.onChange(of:s.c.profile.level) { _,level in
                        SearchProposal(level:level).apply(to:&s.c)
                    }

                case 4:
                    ListField(label: "Locations", items: $s.c.locations, hint: "Dublin, Ireland, London")
                    Toggle("Include remote roles", isOn: $s.c.remote_ok)
                    Picker("Posted within", selection: $s.c.posted_within_days) {
                        Text("Last 24 hours").tag(1); Text("Last 7 days").tag(7); Text("Last 30 days").tag(30); Text("Any time").tag(0)
                    }
                    PackPicker(selected: $s.c.sources.packs)
                    Toggle("Also check LinkedIn (slower)", isOn: $s.c.sources.linkedin)
                    if s.c.sources.linkedin {
                        Text("No LinkedIn login is needed: Scout reads LinkedIn's public job pages. It waits between pages, so scans take a few minutes, and LinkedIn often rate-limits, so timeouts are likely. LinkedIn's terms don't allow automated access, so use this at your own risk.")
                            .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                    }
                    TextField("Gmail address for job emails (optional)", text: $s.c.gmail_account).textFieldStyle(.roundedBorder)
                    Toggle("Scan automatically once a day", isOn: $s.c.schedule.enabled)
                    Toggle("Open Scout when you log in", isOn: $s.launchAtLogin)
                default:
                    Text("You can change anything later in Settings, including which company job boards to watch and an optional AI reviewer.")
                    Text("Run your first scan now? It takes about a minute.").foregroundColor(.secondary)
                }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(4) }.id(m.step)
                if !s.status.isEmpty { Text(s.status).foregroundStyle(.secondary) }
                HStack {
                    if m.step > 0 { Button("Back") { m.step -= 1 } }
                    Spacer()
                    if (1...2).contains(m.step) { Button("Skip for now") { if m.step == 1 { s.c.ai.mode = "none" }; m.step += 1 } }
                    if m.step < 5 { Button(m.step == 0 ? "Get started" : "Continue") { m.step += 1 }.keyboardShortcut(.defaultAction) }
                    else {
                        Button("Later") { if s.save() { finish(false) } }
                        Button("Run first scan") { if s.save() { finish(true) } }.keyboardShortcut(.defaultAction)
                    }
                }
            }.padding(22).font(.system(size: 13))
        }.frame(width: 550, height: 590)
    }
}

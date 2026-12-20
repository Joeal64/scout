// First-run setup: optional integrations, then the first scan.
import SwiftUI

final class OnboardingModel: ObservableObject {
    @Published var step = 0
    let settings: SettingsModel
    init(store: ConfigStore) {
        settings = SettingsModel(store: store)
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
                    HStack(spacing: 6) { ForEach(0..<6) { i in Capsule().fill(i <= m.step ? ink : Color.secondary.opacity(0.25)).frame(width: 26, height: 4) } }
                }
            }.frame(height: 118)
            VStack(alignment: .leading, spacing: 14) {
                ScrollView { VStack(alignment: .leading, spacing: 12) {
                switch m.step {
                case 0:
                    Text("Every morning Scout checks job boards for roles that fit you and shows only what's new, with links and upcoming deadlines, in your menu bar.")
                    Label("No account needed.", systemImage: "lock.shield")
                    Label("Free, and your results stay on your Mac.", systemImage: "network")
                    Label("Claude Code or Codex can check the results if you have them.", systemImage: "sparkles")
                case 1:
                    Text("Pick one, or carry on without AI. You can change this later.")
                    SetupSearchButton(model: s)
                    AgentSetup(agents: s.agents, ai: $s.c.ai, quick: $s.c.ai.quick_review, workspace: s.c.usesWorkspace)
                case 2:
                    ExtensionSetup()
                case 3:
                    SearchBrief(model: s)
                    Picker("Level", selection: $s.c.profile.level) {
                        Text("Student / internship").tag("student"); Text("Graduate").tag("graduate"); Text("Junior").tag("junior"); Text("Mid-level").tag("mid"); Text("Senior").tag("senior"); Text("Any level").tag("any")
                    }.onChange(of:s.c.profile.level) { _,level in
                        SearchProposal(level:level).apply(to:&s.c)
                    }

                case 4:
                    ListField(label: "Locations", items: $s.c.locations, hint: "Manchester, Berlin, Canada")
                    Toggle("Include remote roles", isOn: $s.c.remote_ok)
                    Picker("Posted within", selection: $s.c.posted_within_days) {
                        Text("Last 24 hours").tag(1); Text("Last 7 days").tag(7); Text("Last 30 days").tag(30); Text("Any time").tag(0)
                    }
                    SourcesPicker(c: $s.c)
                    TextField("Gmail address for job emails (optional)", text: $s.c.gmail_account).textFieldStyle(.roundedBorder)
                    Toggle("Scan automatically once a day", isOn: $s.c.schedule.enabled)
                    Toggle("Open Scout when you log in", isOn: $s.launchAtLogin)
                default:
                    Text("You can change all of this later in Settings.")
                    Text("Run your first scan now? It takes about a minute.").foregroundColor(.secondary)
                }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(4) }.id(m.step)
                if !s.status.isEmpty { Text(s.status).foregroundStyle(.secondary) }
                if m.step == 5 && !s.c.hasScanSources {
                    Text("Go back and choose a job board or company source before running a scan.").foregroundStyle(.secondary)
                }
                HStack {
                    if m.step > 0 { Button("Back") { m.step -= 1 } }
                    Spacer()
                    if (1...2).contains(m.step) { Button("Skip for now") { if m.step == 1 { s.c.ai.mode = "none" }; m.step += 1 } }
                    if m.step < 5 { Button(m.step == 0 ? "Get started" : "Continue") { m.step += 1 }.keyboardShortcut(.defaultAction)
                        .disabled(m.step == 3 && s.c.field_keywords.isEmpty).help(m.step == 3 && s.c.field_keywords.isEmpty ? "Add a job title first" : "") }
                    else {
                        Button("Later") { if s.save() { finish(false) } }
                        Button("Run first scan") { if s.save() { finish(true) } }.keyboardShortcut(.defaultAction).disabled(!s.c.hasScanSources)
                    }
                }
            }.padding(22).font(.system(size: 13))
        }.frame(width: 550, height: 590)
    }
}

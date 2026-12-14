// First-run setup: three short steps, then the first scan.
import SwiftUI

final class OnboardingModel: ObservableObject {
    @Published var step = 0
    let settings: SettingsModel
    init(store: ConfigStore) { settings = SettingsModel(store: store) }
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
                    Text(["Welcome to Dawnroles", "What are you looking for?", "Where?", "AI review (optional)", "You're set"][m.step])
                        .font(.system(size: 20, weight: .bold)).foregroundColor(.primary)
                    HStack(spacing: 6) { ForEach(0..<5) { i in Capsule().fill(i <= m.step ? teal : Color.secondary.opacity(0.25)).frame(width: 26, height: 4) } }
                }
            }.frame(height: 150)
            VStack(alignment: .leading, spacing: 14) {
                switch m.step {
                case 0:
                    Text("Every morning Dawnroles checks job boards for roles that fit you and shows only what's new, with links and upcoming deadlines, in your menu bar.")
                    Label("No account and no tracking. Everything stays on this Mac.", systemImage: "lock.shield")
                    Label("Uses public job board APIs, politely paced.", systemImage: "network")
                    Label("Optional: let Claude Code or Codex double-check the results.", systemImage: "sparkles")
                case 1:
                    TextField("e.g. Graduate software and AI roles", text: $s.c.profile.looking_for).textFieldStyle(.roundedBorder)
                    Picker("Level", selection: $s.c.profile.level) {
                        Text("Student / internship").tag("student"); Text("Graduate").tag("graduate"); Text("Junior").tag("junior"); Text("Mid-level").tag("mid"); Text("Senior").tag("senior")
                    }
                    ListField(label: "Field words in job titles", items: $s.c.field_keywords, hint: "software, data, AI")
                case 2:
                    ListField(label: "Locations", items: $s.c.locations, hint: "Dublin, Ireland, London")
                    Toggle("Include remote roles", isOn: $s.c.remote_ok)
                    Toggle("Scan automatically once a day", isOn: $s.c.schedule.enabled)
                    Toggle("Open Dawnroles when you log in", isOn: $s.launchAtLogin)
                case 3:
                    AgentSetup(agents: s.agents, mode: $s.c.ai.mode, quick: $s.c.ai.quick_review)
                default:
                    Text("You can change anything later in Settings, including which company job boards to watch and an optional AI reviewer.")
                    Text("Run your first scan now? It takes about a minute.").foregroundColor(.secondary)
                }
                Spacer()
                HStack {
                    if m.step > 0 && m.step < 4 { Button("Back") { m.step -= 1 } }
                    Spacer()
                    if m.step < 4 { Button(m.step == 0 ? "Get started" : "Continue") { m.step += 1 }.keyboardShortcut(.defaultAction) }
                    else {
                        Button("Later") { _ = s.save(); finish(false) }
                        Button("Run first scan") { _ = s.save(); finish(true) }.keyboardShortcut(.defaultAction)
                    }
                }
            }.padding(22).font(.system(size: 13))
        }.frame(width: 520, height: 540)
    }
}

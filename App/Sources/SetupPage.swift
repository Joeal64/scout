// A checklist for getting Scout ready, with a short clip and the exact steps for each part.
import SwiftUI
import AVKit

/// A silent clip that plays on a loop. The same files are on the website.
struct SetupClip: NSViewRepresentable {
    let name: String
    static func url(_ name: String) -> URL? { Bundle.main.url(forResource: name, withExtension: "mp4", subdirectory: "Setup") }
    final class Holder { var loop: AVPlayerLooper?; var player: AVQueuePlayer? }
    func makeCoordinator() -> Holder { Holder() }
    func makeNSView(context: Context) -> AVPlayerView {
        let v = AVPlayerView(); v.controlsStyle = .none; v.videoGravity = .resizeAspect
        if let u = Self.url(name) {
            let p = AVQueuePlayer(); p.isMuted = true
            context.coordinator.loop = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: u)); context.coordinator.player = p
            v.player = p; p.play()
        }
        return v
    }
    func updateNSView(_ v: AVPlayerView, context: Context) {}
    static func dismantleNSView(_ v: AVPlayerView, coordinator: Holder) { coordinator.player?.pause(); v.player = nil }
}

/// A command to paste, with a copy button.
struct CommandLineBox: View {
    let command: String
    @ModelState private var copied = false
    var body: some View {
        HStack {
            Text(command).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
            Spacer()
            Button(copied ? "Copied" : "Copy") {
                NSPasteboard.general.clearContents(); NSPasteboard.general.setString(command, forType: .string)
                copied = true; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
            }.controlSize(.small)
        }.padding(10).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
    }
}

struct SetupStep<Content: View>: View {
    let title: String; let done: Bool; var optional = false; let clip: String
    @ViewBuilder let content: () -> Content
    @ModelState private var watching = false
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(done ? Color.green : Color.secondary)
                .accessibilityLabel(done ? "Done" : "Not done")
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title).font(.headline)
                    if optional { Text("Optional").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    if SetupClip.url(clip) != nil { Button(watching ? "Hide video" : "Watch how") { watching.toggle() }.controlSize(.small) }
                }
                if watching { SetupClip(name: clip).aspectRatio(16 / 10, contentMode: .fit).frame(maxWidth: 560).clipShape(RoundedRectangle(cornerRadius: 8)) }
                content()
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
    }
}

struct SetupPage: View {
    @ObservedObject var m: AppModel
    @StateObject private var agents = AgentsModel()
    @ModelState private var pick = "claude"
    static let install = ["claude": "curl -fsSL https://claude.ai/install.sh | bash", "codex": "curl -fsSL https://chatgpt.com/codex/install.sh | sh"]
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Setup", subtitle: "Only the first scan is needed. The rest is up to you.", icon: "checklist")
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SetupStep(title: "Open Scout", done: true, clip: "open") {
                        Text("You’ve done this one. After an update your Mac might warn you again. If it does, go to System Settings → Privacy & Security and click Open Anyway.").foregroundStyle(.secondary)
                    }
                    SetupStep(title: "Connect an AI", done: agents.list.contains { $0.ready }, optional: true, clip: "agent") { agentSteps }
                    SetupStep(title: "Add the browser extension", done: false, optional: true, clip: "extension") { ExtensionSetup() }
                    SetupStep(title: "Run your first scan", done: !m.history.isEmpty, clip: "scan") {
                        Text("Pick what you’re looking for in Settings, then run a scan. It takes a minute or two.").foregroundStyle(.secondary)
                        HStack {
                            Button("Open Settings") { m.page = "settings" }
                            Button("Go to Today") { m.page = "today" }
                            Button("Use the setup guide") { NotificationCenter.default.post(name: .scoutRunSetup, object: nil) }
                        }
                    }
                }.padding(24)
            }
        }
        .onAppear { agents.check() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in agents.check() }
    }
    @ViewBuilder var agentSteps: some View {
        Text("An AI reads each role and drops the ones that don’t fit. You need a paid Claude plan (Pro or Max) or a ChatGPT plan that includes Codex. Scout works without one too.").foregroundStyle(.secondary)
        Picker("", selection: $pick) { Text("Claude Code").tag("claude"); Text("Codex").tag("codex") }.pickerStyle(.segmented).labelsHidden().frame(width: 240)
        if let a = agents.list.first(where: { $0.key == pick }) {
            if !a.installed {
                Text("1. Open Terminal, paste this and press Return.")
                CommandLineBox(command: Self.install[pick] ?? "")
                Button("Open Terminal") { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")) }.controlSize(.small)
                Text("It’s the official installer. It’s finished when you can type again.").font(.caption).foregroundStyle(.secondary)
                Text("2. Come back here. Scout finds it and shows a Sign in button.")
            } else if a.signed != true {
                Text("Click Sign in. Terminal opens, then your browser. Sign in there and come back here. This changes to Ready by itself.")
            }
            AgentCard(a: a, agents: agents)
            if a.ready && a.limit == nil && m.config.ai.mode != pick { Button("Choose who runs the scan") { m.page = "ai" } }
        } else { ProgressView().controlSize(.small) }
    }
}

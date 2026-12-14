// Finds the optional Claude Code and Codex command-line tools for AI review.
import Foundation

struct AgentStatus: Identifiable {
    var id: String { key }
    let key: String; let name: String; let path: String?; let version: String?
    var ready: Bool { path != nil }
    var state: String { path == nil ? "Not installed" : "Installed\(version.map { " · \($0)" } ?? "") · sign-in not checked" }
    var installURL: String { key == "claude" ? "https://docs.claude.com/en/docs/claude-code/setup" : "https://github.com/openai/codex" }
}

enum Agents {
    static let dirs = ["\(NSHomeDirectory())/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(NSHomeDirectory())/.npm-global/bin", "/usr/bin"]

    static func find(_ bin: String) -> String? {
        #if SCOUT_TEST
        return Paths.support + "/fake-" + bin
        #else
        return dirs.map { "\($0)/\(bin)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
        #endif
    }

    /// Checks both tools. Runs `--version` only, which does not use any account quota.
    static func check() -> [AgentStatus] {
        [("claude", "Claude Code"), ("codex", "Codex")].map { key, name in
            let p = find(key)
            let v = p.map { shell("'\($0)' --version 2>/dev/null | head -1") }.flatMap { $0.isEmpty ? nil : String($0.prefix(40)) }
            return AgentStatus(key: key, name: name, path: p, version: v)
        }
    }
}

import SwiftUI

final class AgentsModel: ObservableObject {
    @Published var list: [AgentStatus] = []
    @Published var checking = false
    func check() {
        checking = true
        DispatchQueue.global().async { let l = Agents.check(); DispatchQueue.main.async { self.list = l; self.checking = false } }
    }
}

/// Shows Claude Code / Codex status and lets the user pick who reviews each scan.
struct AgentSetup: View {
    @ObservedObject var agents: AgentsModel
    @Binding var ai:Config.AI
    var mode:String { ai.mode }
    @Binding var quick: Bool
    var workspace = false
    var body: some View {
        let ready = agents.list.filter { $0.ready }.map { $0.key }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ForEach(agents.list) { a in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: a.ready ? "checkmark.circle.fill" : "xmark.circle").foregroundColor(a.ready ? .green : .secondary)
                            Text(a.name).font(.system(size: 12, weight: .bold))
                        }
                        Text(a.state).font(.system(size: 10)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                        if !a.ready { Button("How to install ↗") { openURL(a.installURL) }.buttonStyle(.plain).font(.system(size: 10, weight: .semibold)).foregroundColor(teal) }
                    }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(Color.primary.opacity(0.05)).clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            HStack { Button(agents.checking ? "Checking…" : "Check again") { agents.check() }.disabled(agents.checking); Spacer() }
            Picker("Who runs the scan?", selection: $ai.mode) {
                Text("No AI (fastest)").tag("none")
                Text("Claude Code").tag("claude")
                Text("Codex").tag("codex")
                if !workspace {
                    Text("Ollama · local").tag("ollama")
                    Text("LM Studio · local").tag("lmstudio")
                    Text("Hosted model · paid").tag("hosted")
                }
                if workspace { Text("Alternate each day").tag("alternate") }
            }
            .onChange(of:mode) { ai.model = "" }
            if ModelClient.names[mode] != nil {
                ModelSetup(ai:$ai).id(mode)
            } else {
            Text(mode == "none"
                 ? "Scout downloads the listings and filters them with your rules: title words, location, how recent, years of experience. It takes about a minute and costs nothing, but it can't judge things like a \"graduate\" role that really wants 3 years."
                 : "Scout downloads the listings first, then \(mode == "codex" ? "Codex" : mode == "claude" ? "Claude Code" : "your agent") opens each one, drops the ones that don't really fit (you'll see why under Ruled out) and writes why the rest match. It can also search sites like Indeed for you. It takes a few minutes and uses your AI plan.")
                .font(.system(size: 10)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            if mode != "none" && !ready.isEmpty && !(mode == "alternate" ? ready.count == 2 : ready.contains(mode)) {
                Text("That agent isn't installed yet, so Scout will run without AI until it is.").font(.system(size: 10)).foregroundColor(.orange)
            }
            if workspace && ready.count == 2 && mode != "none" { Toggle("Ask the other agent for a quick second check", isOn: $quick) }
            Text("This uses your own Claude Code or Codex account, so you sign in there, not in Scout. Scout never sees your password. See what it's used on the AI page.")
                .font(.system(size: 10)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { if agents.list.isEmpty { agents.check() } }
    }
}

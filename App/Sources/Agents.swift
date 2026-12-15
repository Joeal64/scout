// Finds the optional Claude Code and Codex command-line tools for AI review.
import Foundation

struct AgentStatus: Identifiable {
    var id: String { key }
    let key: String; let name: String; let path: String?; let version: String?
    var signed: Bool? = nil          // nil when the tool couldn't say
    var limit: String? = nil         // "Out of usage until 4:14 PM"
    var installed: Bool { path != nil }
    /// Good to use. An unclear sign-in check doesn't block a run, a clear "signed out" does.
    var ready: Bool { installed && signed != false }
    var installURL: String { key == "claude" ? "https://docs.claude.com/en/docs/claude-code/setup" : "https://github.com/openai/codex" }
}

enum Agents {
    static let keys = ["claude", "codex"]
    static let dirs: [String] = {
        let h = NSHomeDirectory(), nvm = h + "/.nvm/versions/node"
        let node = ((try? FileManager.default.contentsOfDirectory(atPath: nvm)) ?? []).sorted(by: >).map { "\(nvm)/\($0)/bin" }
        return ["\(h)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "\(h)/.npm-global/bin", "\(h)/.claude/local", "\(h)/.bun/bin", "\(h)/.volta/bin", "/opt/local/bin"] + node + ["/usr/bin"]
    }()

    /// Places the user picked, or that only their Terminal knew about. Shared with the scan process.
    static var file: String { Paths.support + "/agents.json" }
    static func saved() -> [String: String] {
        FileManager.default.contents(atPath: file).flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
    }
    static func remember(_ key: String, _ path: String) {
        var all = saved(); all[key] = path
        try? FileManager.default.createDirectory(atPath: Paths.support, withIntermediateDirectories: true)
        try? JSONEncoder().encode(all).write(to: URL(fileURLWithPath: file), options: .atomic)
    }

    static func find(_ bin: String) -> String? {
        #if SCOUT_TEST
        let fake = Paths.support + "/fake-" + bin
        return FileManager.default.isExecutableFile(atPath: fake) ? fake : nil
        #else
        if let p = saved()[bin], FileManager.default.isExecutableFile(atPath: p) { return p }
        return dirs.map { "\($0)/\(bin)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
        #endif
    }

    /// Apps opened from Finder get a very short PATH, so tools that need Node wouldn't start without this.
    static func environment(_ path: String) -> [String: String] {
        var e = ProcessInfo.processInfo.environment
        e["PATH"] = ([(path as NSString).deletingLastPathComponent] + dirs + [e["PATH"] ?? "", "/bin", "/usr/sbin", "/sbin"]).filter { !$0.isEmpty }.joined(separator: ":")
        if e["USER"] == nil { e["USER"] = NSUserName() }
        return e
    }

    /// Runs a quick status command and gives up after a few seconds.
    static func probe(_ path: String, _ args: [String], timeout: Double = 10) -> String {
        let p = Process(), out = Pipe(), done = DispatchSemaphore(value: 0)
        p.executableURL = URL(fileURLWithPath: path); p.arguments = args; p.environment = environment(path)
        p.currentDirectoryURL = FileManager.default.temporaryDirectory
        p.standardInput = FileHandle.nullDevice; p.standardOutput = out; p.standardError = out
        let log = FileManager.default.temporaryDirectory.appendingPathComponent("scout-probe-" + UUID().uuidString)
        guard FileManager.default.createFile(atPath: log.path, contents: nil, attributes: [.posixPermissions: 0o600]),
              let h = FileHandle(forWritingAtPath: log.path) else { return "" }
        defer { try? h.close(); try? FileManager.default.removeItem(at: log) }
        p.standardOutput = h; p.standardError = h
        p.terminationHandler = { _ in done.signal() }
        do { try p.run() } catch { return "" }
        if done.wait(timeout: .now() + timeout) == .timedOut { p.terminate(); if done.wait(timeout: .now() + 1) == .timedOut { kill(p.processIdentifier, SIGKILL) }; return "" }
        return String(decoding: FileManager.default.contents(atPath: log.path)?.prefix(8000) ?? Data(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Some installs are only on the Terminal's PATH. Ask the user's own shell once and remember the answer.
    static func findInShell(_ key: String) -> String? {
        #if SCOUT_TEST
        return nil
        #else
        let sh = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let p = probe(sh, ["-lic", "command -v \(key)"], timeout: 6).split(separator: "\n").map(String.init).last { $0.hasPrefix("/") && FileManager.default.isExecutableFile(atPath: $0) }
        if let p { remember(key, p) }
        return p
        #endif
    }

    static func status(_ key: String) -> AgentStatus {
        let path = find(key) ?? findInShell(key)
        let v = path.map { probe($0, ["--version"]).split(separator: "\n").first.map { String($0.prefix(40)) } ?? "" }
        return AgentStatus(key: key, name: AgentRun.name(key), path: path, version: v.flatMap { $0.isEmpty ? nil : $0 },
                           signed: path.flatMap { AgentLogin.signedIn(key, $0) }, limit: AgentRun.limited(key))
    }
    /// Checks both tools with their own version and sign-in commands, which don't use any of the plan.
    static func check() -> [AgentStatus] { keys.map(status) }

    /// Why this agent can't be used right now, or nil if it can.
    static func problem(_ key: String) -> String? {
        guard let path = find(key) else { return "\(AgentRun.name(key)) isn’t installed, or Scout can’t find it. Check the AI page." }
        return AgentLogin.signedIn(key, path) == false ? "You’re signed out of \(AgentRun.name(key)). Sign in on the AI page, then try again." : nil
    }

    /// The agent today's work belongs to. "Alternate" follows whoever is leading today's workspace scan.
    static func selected(_ c: Config) -> String? {
        if keys.contains(c.ai.mode) { return c.ai.mode }
        guard c.ai.mode == "alternate" else { return nil }
        // Without a workspace, take turns by date, so the scan, research and Ask agent all agree on whose day it is.
        if !c.usesWorkspace { return keys[(Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0) % 2] }
        let lead = (try? String(contentsOfFile: c.workspace + "/runs/morning_last_lead.txt", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
        return lead.flatMap { keys.contains($0) ? $0 : nil }
    }
}

import SwiftUI

final class AgentsModel: ObservableObject {
    @Published var list: [AgentStatus] = []
    @Published var checking = false
    @Published var note: [String: String] = [:]
    /// Lets the user point at a tool Scout couldn't find. It has to answer like the real one.
    func locate(_ key: String) {
        let panel = NSOpenPanel()
        panel.message = "Choose the \(key) command. In Terminal, “which \(key)” shows where it is."
        panel.showsHiddenFiles = true; panel.canChooseDirectories = false; panel.treatsFilePackagesAsDirectories = true
        guard panel.runModal() == .OK, let u = panel.url else { return }
        DispatchQueue.global().async {
            let ok = FileManager.default.isExecutableFile(atPath: u.path) && Agents.probe(u.path, ["--version"]).localizedCaseInsensitiveContains(key)
            DispatchQueue.main.async {
                if ok { Agents.remember(key, u.path); self.note[key] = nil; self.check() }
                else { self.note[key] = "That file isn’t \(AgentRun.name(key)). Pick the file called “\(key)”." }
            }
        }
    }
    func check() {
        guard !checking else { return }
        checking = true
        DispatchQueue.global().async { let l = Agents.check(); DispatchQueue.main.async { self.list = l; self.checking = false } }
    }
}

/// One agent's state with the next thing to do. The same card is used in setup and on the AI page.
struct AgentCard: View {
    let a: AgentStatus
    @ObservedObject var agents: AgentsModel
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(a.name).font(.headline)
                Spacer()
                if agents.checking { Text("Checking…").foregroundStyle(.secondary) }
                else if !a.installed { Text("Not found").foregroundStyle(.secondary) }
                else if let l = a.limit { Label(l, systemImage: "exclamationmark.circle.fill").foregroundStyle(.red) }
                else if a.signed == true { Label("Ready", systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                else if a.signed == false { Label("Signed out", systemImage: "exclamationmark.circle").foregroundStyle(.orange) }
                else { Label("Couldn’t check sign-in", systemImage: "questionmark.circle").foregroundStyle(.orange) }
            }.font(.caption)
            if let v = a.version { Text(v).font(.caption).foregroundStyle(.secondary) }
            if !a.installed {
                Text(a.key == "claude" ? "Needs a Claude Pro or Max plan, or an API key." : "Needs a ChatGPT plan or an OpenAI API key.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if let p = a.path { Button(a.signed == true ? "Switch account" : "Sign in") { AgentLogin.openSignIn(a.key, p) } }
                else {
                    Button("How to install ↗") { openURL(a.installURL) }
                    Button("Locate…") { agents.locate(a.key) }.help("Choose the \(a.key) file yourself if it's installed somewhere unusual")
                }
            }.controlSize(.small)
            if let n = agents.note[a.key] { Text(n).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Shows Claude Code / Codex status and lets the user pick who reviews each scan.
struct AgentSetup: View {
    @ObservedObject var agents: AgentsModel
    @Binding var ai:Config.AI
    var mode:String { ai.mode }
    @Binding var quick: Bool
    var workspace = false
    var showAgents = true
    var body: some View {
        let ready = agents.list.filter { $0.ready }.map { $0.key }
        VStack(alignment: .leading, spacing: 10) {
            if showAgents {
            HStack(alignment: .top, spacing: 10) {
                ForEach(agents.list) { a in
                    AgentCard(a: a, agents: agents).padding(10)
                        .background(Color.primary.opacity(0.05)).clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            HStack { Button(agents.checking ? "Checking…" : "Check again") { agents.check() }.disabled(agents.checking); Spacer() }
            }
            Picker("Runs the scan", selection: $ai.mode) {
                Text("No AI (fastest)").tag("none")
                Text("Claude Code").tag("claude")
                Text("Codex").tag("codex")
                if !workspace {
                    Text("Ollama · local").tag("ollama")
                    Text("LM Studio · local").tag("lmstudio")
                    Text("Hosted model · paid").tag("hosted")
                }
                Text("Alternate each day").tag("alternate")
            }
            .onChange(of:mode) { ai.model = "" }
            if ModelClient.names[mode] != nil {
                ModelSetup(ai:$ai).id(mode)
            } else {
            Text(mode == "none"
                 ? "Free and takes about a minute. It only uses your filters, so a \"graduate\" role that really wants 3 years can slip through."
                 : "\(mode == "codex" ? "Codex" : mode == "claude" ? "Claude Code" : "Your AI") reads each role, drops the ones that don't fit and says why the rest match. Takes a few minutes and uses your plan.")
                .font(.system(size: 10)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            if !agents.checking, !agents.list.isEmpty {
                ForEach(agents.list.filter { (!$0.ready || $0.limit != nil) && (mode == $0.key || mode == "alternate") }) { a in
                    Label(a.ready ? "\(a.name) is out of usage. Scout will still find your matches, and you can have them checked later." : a.installed ? "Sign in to \(a.name) before your next scan." : "\(a.name) isn’t installed yet.", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            if ready.count == 2 && mode != "none" { Toggle("Have the other AI do a second check", isOn: workspace ? $quick : $ai.second_check) }
            }
        }
        .onAppear { if agents.list.isEmpty { agents.check() } }
        // Coming back from the Terminal sign-in updates the state by itself.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in agents.check() }
    }
}

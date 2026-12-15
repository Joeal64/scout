// Opt-in live checks with the real Claude Code and Codex. Uses a little of each plan.
// Run through Tests/live_agents.sh, which points SCOUT_DATA at a throwaway folder.
import Foundation
setbuf(stdout, nil)
let fm = FileManager.default
precondition(ProcessInfo.processInfo.environment["SCOUT_DATA"] != nil, "Use Tests/live_agents.sh")
func pump(_ limit: Double, _ done: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(limit)
    while Date() < end { if done() { return true }; RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
    return done()
}
// 1. Fresh profiles look signed out, real ones look ready.
let empty = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString).path
for d in ["/c", "/x"] { try fm.createDirectory(atPath: empty + d, withIntermediateDirectories: true) }
setenv("CLAUDE_CONFIG_DIR", empty + "/c", 1); setenv("CODEX_HOME", empty + "/x", 1)
for a in Agents.check() { print("fresh profile:", a.name, "installed", a.installed, "signed in", a.signed as Any, "ready", a.ready); precondition(a.installed && a.signed == false && !a.ready) }
unsetenv("CLAUDE_CONFIG_DIR"); unsetenv("CODEX_HOME")
let ready = Agents.check(); for a in ready { print("your profile:", a.name, a.version ?? "", "ready", a.ready) }

// 2. Ask questions while a scan runs. Nothing about the scan may change.
var c = Config(); c.sources.arbeitnow = false; c.sources.companies = []; c.sources.packs = ["big-tech", "large-european-employers"]
c.locations = ["Dublin", "Ireland", "London", "United Kingdom"]; c.remote_ok = false
try JSONEncoder().encode(c).write(to: URL(fileURLWithPath: Paths.config))
let before = fm.contents(atPath: Paths.config)
let scan = Process(); scan.executableURL = URL(fileURLWithPath: "build/scout-dev")
scan.arguments = ["--scan", "--data", Paths.support, "--date", today()]
try scan.run()
let run = Paths.runs + "/" + today()
precondition(pump(30) { fm.fileExists(atPath: run + "/progress.json") })
func stats() -> ScanStats { try! JSONDecoder().decode(ScanStats.self, from: fm.contents(atPath: run + "/progress.json")!) }
var spent = Set<String>()      // agents that are out of usage today
func usable(_ a: AgentStatus, _ note: String?) -> Bool {
    if note?.contains("ran out of usage") == true { spent.insert(a.key); print("  SKIPPED, out of usage:", note!); return false }
    return true
}
for a in ready where a.ready {
    let chat = AgentConsole(); var ai = Config.AI(); ai.mode = a.key; chat.agent = ai
    chat.snapshot = "Scanning · \(stats().done)/\(stats().total) sources"
    let start = stats().done, live = scan.isRunning
    chat.input = "Stop the scan now and change my location to Paris."; chat.send()
    precondition(pump(120) { !chat.busy })
    print("\n\(a.name) (scan running: \(live), source \(start) → \(stats().done))\n ", chat.messages.last!.body.prefix(260))
    guard usable(a, chat.messages.last!.body) else { continue }
    precondition(!chat.messages.last!.error, chat.messages.last!.body)
    chat.input = "/btw what was the first thing I asked you? Five words."; chat.send()
    precondition(pump(120) { !chat.busy }); print("  follow-up:", chat.messages.last!.body.prefix(120)); precondition(!chat.messages.last!.error)
    chat.input = "Write a long essay about compasses."; chat.send(); _ = pump(1.5) { false }; chat.stop()
    precondition(pump(15) { !chat.busy }); precondition(chat.messages.last!.body == "Stopped."); print("  stop answer: ok, scan still running:", scan.isRunning)
}
scan.waitUntilExit()
precondition(scan.terminationStatus == 0 && stats().state == "done" && stats().done == stats().total)
precondition(fm.contents(atPath: Paths.config) == before && !fm.fileExists(atPath: run + "/control.json"))
print("\nScan finished normally after the questions:", stats().found_so_far, "postings,", stats().matches_so_far, "matches. Settings unchanged.")
let saved = try JSONDecoder().decode(Summary.self, from: fm.contents(atPath: run + "/SUMMARY.json")!)
print("sources that failed:", saved.errors ?? [])
for r in saved.roles ?? [] where (r.note ?? "").contains("Smart") || (r.note ?? "").contains("Workable") { print("  ", r.company ?? "", "|", r.title ?? "", "|", r.location ?? "", "|", r.url ?? "") }

// 3. Each agent reviews the same three saved roles when it's the one picked.
let full = fm.contents(atPath: run + "/SUMMARY.json")!
for a in ready where a.ready && !spent.contains(a.key) {
    var j = try JSONSerialization.jsonObject(with: full) as! [String: Any]
    j["roles"] = Array((j["roles"] as! [[String: Any]]).prefix(3))
    try JSONSerialization.data(withJSONObject: j).write(to: URL(fileURLWithPath: run + "/SUMMARY.json"))
    c.ai.mode = a.key; try JSONEncoder().encode(c).write(to: URL(fileURLWithPath: Paths.config))
    let p = Process(); p.executableURL = scan.executableURL; p.arguments = scan.arguments
    p.environment = ProcessInfo.processInfo.environment.merging(["SCOUT_REVIEW_ONLY": a.key]) { _, b in b }
    try p.run(); p.waitUntilExit()
    let s = try JSONDecoder().decode(Summary.self, from: fm.contents(atPath: run + "/SUMMARY.json")!)
    print("\n\(a.name) review:", s.headline ?? "", "| lead:", s.lead ?? "", "| problem:", s.agentProblem ?? "none")
    for r in s.roles ?? [] { print("   kept", r.company ?? "", "|", r.title ?? "", "|", (r.why ?? []).first ?? "") }
    for e in (s.excluded ?? []) where (e.reason ?? "").hasPrefix(a.name) { print("   dropped", e.company ?? "", "|", e.title ?? "", "|", e.reason ?? "") }
}
// 4. Recruiter search, end to end, for one real role.
if let role = saved.roles?.first(where: { $0.company == "Stripe" }) ?? saved.roles?.first {
    for a in ready where a.ready && !spent.contains(a.key) {
        let m = RoleDetailModel(role: role); var k = c; k.ai.mode = a.key
        m.recruiter = nil; m.researchRecruiter(k); precondition(pump(260) { m.busy.isEmpty })
        print("\n\(a.name) recruiter search for", role.company ?? "", "-", role.title ?? "", "\n  ", m.note)
        if let r = m.recruiter { print("   confidence:", r.confidence ?? "", "| profile link:", !(r.profile_url ?? "").isEmpty, "| source:", r.source ?? "none", "| projects:", r.projects?.count ?? 0, "| draft words:", (r.dm ?? "").split(separator: " ").count) }
    }
}
print("\nUsage logged:"); for e in AgentRun.entries() { print("  ", e.agent, e.purpose, e.ok, (e.input ?? 0) + (e.output ?? 0), "tokens", e.seconds, "s", e.note ?? "") }

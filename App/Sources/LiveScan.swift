import SwiftUI

struct ScanStats: Codable, Equatable {
    var current = "Starting scan"
    var done = 0, total = 0, found_so_far = 0, matches_so_far = 0
    var recent: [String] = []
    var state = "running"
    var percent = 0
    var phase = "scanning"
    var updated = ""
    var reviewing: Bool? = nil      // true while an AI is checking the matches
}
final class ScanSession {
    static var active: ScanSession?
    let dir: String
    var stats = ScanStats()
    var stopped = false
    init(_ dir:String,_ count:Int) {
        self.dir = dir; stats.total = count
        try? FileManager.default.removeItem(atPath:dir+"/control.json")
    }
    var action:String {
        guard let d = FileManager.default.contents(atPath:dir+"/control.json") else { return "" }
        return (try? JSONDecoder().decode([String:String].self,from:d))?["action"] ?? ""
    }
    /// The user chose to keep the matches without waiting for the AI.
    var skipping:Bool { stats.reviewing == true && action == "skip" }
    func publish(_ message:String, state:String = "running", event:Bool = true) {
        stats.current = message; stats.state = state
        stats.phase = state == "done" ? "done" : message
        stats.percent = state == "done" ? 100 : stats.done * 100 / (stats.total + 1)
        if event && stats.recent.last != message { stats.recent = Array((stats.recent + [message]).suffix(8)) }
        stats.updated = ISO8601DateFormatter().string(from:Date())
        try? JSONEncoder().encode(stats).write(to:URL(fileURLWithPath:dir+"/progress.json"),options:.atomic)
    }
    @discardableResult func checkpoint() -> Bool {
        if stopped { return false }
        let previous = stats.current
        var paused = false
        while action == "pause" {
            if !paused { publish("Scan paused",state:"paused"); paused = true }
            Thread.sleep(forTimeInterval:0.5)
        }
        if action == "stop" { stopped = true; publish("Saving results so far",state:"stopping"); return false }
        if paused { publish(previous) }
        return true
    }
    static func wait(_ seconds:Double,_ note:String) -> Bool {
        let until = Date().addingTimeInterval(seconds)
        active?.publish(note)
        while Date() < until {
            if active?.checkpoint() == false { return false }
            Thread.sleep(forTimeInterval:0.25)
        }
        return true
    }
}
extension AppModel {
    func control(_ action:String) {
        guard busy, canControl else { return }
        if config.usesWorkspace {
            do { try action.write(toFile:config.workspace + "/runs/\(scanDay)_morning.control",atomically:true,encoding:.utf8); refresh() }
            catch { launchError = "Couldn’t update the scan. Check that the workspace folder is available." }
            return
        }
        let url = URL(fileURLWithPath:RunStore.folder(for:scanDay,config)+"/control.json")
        do { try JSONEncoder().encode(["action":action]).write(to:url,options:.atomic); refresh() }
        catch { launchError = "Couldn’t update the scan. Check that the run folder is available." }
    }
}
extension AppModel {
    /// Your own scanner can only be paused if its script knows how.
    var canControl:Bool {
        !config.usesWorkspace || (!live.isReview && (try? String(contentsOfFile:config.workspace+"/morning.sh",encoding:.utf8))?.contains("_morning.control") == true)
    }
    var reviewing:Bool { config.usesWorkspace ? live.isReview : live.stats.reviewing == true }
    private var skipFile:String { config.workspace + "/runs/\(scanDay)_morning.skip" }
    /// Your own scanner has to support it too. Scout checks before offering the button.
    var canSkip:Bool {
        guard busy, reviewing else { return false }
        return !config.usesWorkspace || ((try? String(contentsOfFile:config.workspace+"/morning.sh",encoding:.utf8))?.contains("_morning.skip") == true && !FileManager.default.fileExists(atPath:skipFile))
    }
    func skipReview() {
        pace.spoil()
        if !config.usesWorkspace { control("skip") }
        else if FileManager.default.createFile(atPath:skipFile,contents:nil) { refresh() }
        else { launchError = "Couldn’t skip the review. Check that the workspace folder is available." }
    }
}
struct LiveScan: View {
    @ObservedObject var model: AppModel
    @ModelState private var pending:String? = nil
    var body: some View {
        let s = model.live.stats
        let paused = s.state == "paused" || s.state == "pausing"
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(model.config.usesWorkspace ? model.live.detail : s.current).font(.headline).fixedSize(horizontal:false,vertical:true)
                Spacer()
                if model.canSkip { Button("Skip review") { pending = "Skipping review…"; model.skipReview() }.help("Keep the matches now without waiting for the AI") }
                Button("Scan log") { model.console.open(model,terminal:true) }
                if model.canControl {
                    Button(paused ? "Resume" : "Pause") { pending = paused ? "Resuming…" : "Pausing…"; model.control(paused ? "resume" : "pause") }
                    Button("Stop",role:.destructive) { pending = "Stopping…"; model.control("stop") }
                }
            }.disabled(pending != nil || s.state == "pausing" || s.state == "stopping")
            .onChange(of:s.state) { _,_ in pending = nil }
            .onChange(of:model.reviewing) { _,_ in pending = nil }
            .onChange(of:model.launchError) { _,_ in if !model.launchError.isEmpty { pending = nil } }
            if let pending { Text(pending).font(.callout).foregroundStyle(.secondary) }
            if let p = model.live.pace {
                BarView(fraction:Double(p.percent)/100,label:"\(p.percent)%")
                Text(Pace.words(p)).monospacedDigit()
            } else if model.config.usesWorkspace && (model.live.raw.contains("DONE (exit ") || model.live.isReview || model.live.percent == 0) {
                ProgressView().progressViewStyle(.linear)
            } else if model.config.usesWorkspace {
                ProgressView(value:Double(model.live.percent),total:100).progressViewStyle(.linear)
            } else {
                BarView(fraction:Double(model.live.percent)/100,label:"\(model.live.percent)%")
            }
            if model.live.pace == nil, !model.launching { Text("Time left will show from your next scan.").foregroundStyle(.secondary).font(.callout) }
            if !model.config.usesWorkspace {
                Text("\(s.done) of \(s.total) sources    ·    \(s.found_so_far) postings    ·    \(s.matches_so_far) matches").monospacedDigit()
                ScrollView { VStack(alignment:.leading,spacing:5) {
                    ForEach(Array(s.recent.reversed().enumerated()),id:\.offset) { _,line in Text(line).font(.callout).foregroundStyle(.secondary) }
                }.frame(maxWidth:.infinity,alignment:.leading) }.frame(maxHeight:116)
            }
        }.padding(16).background(Color.primary.opacity(0.04),in:RoundedRectangle(cornerRadius:9))
    }
}

struct ReviewRecovery: View {
    let message:String
    let key:String
    let retry:(String)->Void
    @StateObject private var usage = UsageModel()
    var body: some View {
        let other = key == "claude" ? "codex" : "claude"
        VStack(alignment:.leading,spacing:9) {
            Label(message,systemImage:"exclamationmark.triangle").fixedSize(horizontal:false,vertical:true)
            HStack {
                Button(message.hasPrefix("You skipped") ? "Check them now" : message.contains("checking by") ? "Check the rest" : "Retry review") { retry(key) }
                if case .some(.some(true)) = usage.login[other] {
                    Button("Try with " + AgentRun.name(other)) { retry(other) }
                }
            }
        }.padding(14).frame(maxWidth:.infinity,alignment:.leading)
            .background(.orange.opacity(0.13),in:RoundedRectangle(cornerRadius:9)).onAppear { usage.load() }
    }
}

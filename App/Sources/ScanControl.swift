import SwiftUI

enum LaunchPolicy {
    static func showDashboard(firstRun: Bool, login: Bool, arguments: [String]) -> Bool {
        let special = ["--settings","--page","--summary","--onboarding","--no-onboarding"]
        return !firstRun && !login && !special.contains(where:arguments.contains)
    }
}

enum ManualScan {
    static func running(_ day: String, _ c: Config) -> Bool {
        let path = RunStore.folder(for:day,c)
        let fm = FileManager.default
        if !c.usesWorkspace { return fm.fileExists(atPath:path + "/.active") }
        if [".running",".launching"].contains(where:{fm.fileExists(atPath:path + "/" + $0)}) { return true }
        let status = (try? String(contentsOfFile:RunStore.statusFile(day,c),encoding:.utf8)) ?? ""
        return RunStore.alreadyRan(day,c) && !status.hasPrefix("done")
    }

    // Only called after a user confirms a new run. Keep every prior workspace file.
    static func archive(_ day:String, _ c:Config) throws -> [(URL,URL)] {
        let fm = FileManager.default
        guard c.usesWorkspace, !running(day,c) else { throw CocoaError(.fileWriteNoPermission) }
        let root = URL(fileURLWithPath:c.workspace).appendingPathComponent("runs")
        let folder = root.appendingPathComponent("archive/\(day)-\(UUID().uuidString)")
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        var moved:[(URL,URL)] = []
        do {
            for name in ["\(day)_full_rescan","\(day)_morning.status","\(day)_morning.errors","\(day)_morning.log","\(day)_morning.skip","\(day)_morning.control",".morning_\(day)"] {
                let from = root.appendingPathComponent(name), to = folder.appendingPathComponent(name)
                if fm.fileExists(atPath:from.path) {
                    try fm.moveItem(at:from,to:to)
                    moved.append((from,to))
                }
            }
        } catch { restore(moved); throw error }
        return moved
    }
    static func restore(_ moved:[(URL,URL)]) {
        for (original,archive) in moved.reversed() { try? FileManager.default.moveItem(at:archive,to:original) }
    }
}

struct ScanControl: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let busy = model.busy
        let paused = model.live.stats.state == "paused"
        VStack(alignment:.trailing,spacing:4) {
            Button { model.manualScan() } label: {
                Label(busy ? (paused ? "Paused" : model.reviewing ? "Reviewing…" : "Scanning…") : model.live.isDone ? "Run Scan Again" : "Run Scan",
                      systemImage: busy ? (paused ? "pause.fill" : "clock") : model.live.isDone ? "arrow.clockwise" : "play.fill")
                    .font(.headline).frame(minWidth:110)
            }.controlSize(.large).buttonStyle(InkButton()).keyboardShortcut("r",modifiers:.command)
                .disabled(busy).accessibilityHint("Checks your selected job sources now")
        }.padding(.trailing,model.page == "today" ? 18 : 0)
    }
}

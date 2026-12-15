// Exercise the same AppModel, child process, commands, history and report used by Today.
import AppKit
import SwiftUI

if let i = CommandLine.arguments.firstIndex(of:"--scan") {
    precondition(i + 4 < CommandLine.arguments.count)
    exit(ScanEngine.run(data:CommandLine.arguments[i+2],date:CommandLine.arguments[i+4]))
}
let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
defer { try? FileManager.default.removeItem(at:dir) }
setenv("SCOUT_DATA",dir.path,1)
let app = NSApplication.shared
let model = AppModel()
var config = Config()
config.schedule.enabled = false
config.sources.arbeitnow = false
config.sources.packs = ["ireland"]
config.sources.companies = []
config.locations = []; config.field_keywords = []; config.title_include = []
model.store.config = config
precondition(model.store.save().contains("Saved"))
let view = NSHostingView(rootView:DashboardView(m:model))
view.frame = NSRect(x:0,y:0,width:820,height:590)
func until(_ check:()->Bool) {
    let end = Date().addingTimeInterval(100)
    repeat {
        precondition(Date()<end,"Timed out at \(model.live.stats.current): \(model.launchError)")
        model.refresh()
        RunLoop.current.run(until:Date().addingTimeInterval(0.15))
        view.layoutSubtreeIfNeeded()
    } while !check()
}
model.manualScan()
until { model.busy && model.live.stats.matches_so_far > 0 }
model.control("pause")
until { model.live.stats.state == "paused" }
let done = model.live.stats.done
model.control("resume")
until { model.live.stats.done > done }
model.control("stop")
until { model.live.isDone }
let saved = RunStore.summary(for:today(),config)!
precondition(saved.headline?.contains("Stopped early") == true && saved.roles?.isEmpty == false)
precondition(model.history.first?.date == today())
model.showReport(today())
precondition(model.page == "report" && FileManager.default.fileExists(atPath:model.reportPath(today())))
model.startRun(repeatRun:true)
until { !model.busy && model.live.isDone }
let final = RunStore.summary(for:today(),config)!
precondition(Set(saved.roles!.map(\.id)).isSubset(of:Set(final.roles!.map(\.id))))
precondition(model.live.stats.done == 10 && model.live.stats.total == 10)
print("Today → Pause → Resume → Stop → Report → Run Again passed. Kept all \(saved.roles!.count) earlier matches.")
let cvFile = dir.appendingPathComponent("source.txt")
try "Alex Example\nSkills: SQL, Python, data, software, engineering, management, finance, customer support, sales".write(to:cvFile,atomically:true,encoding:.utf8)
let cv = try CVImport.read(cvFile)
let studio = model.kit.studio
studio.replace(cv,source:cvFile)
studio.shortlist(final.roles!)
until { !studio.ranking }
precondition(!studio.results.isEmpty && studio.results.count <= 10 && studio.results.count == studio.drafts.count)
let fit = studio.results[0]
let exported = dir.appendingPathComponent("draft.pdf")
try CVExport.pdf(studio.drafts[fit.id]!).write(to:exported)
let roundTrip = try CVImport.read(exported)
let original = try CVImport.read(cvFile)
precondition(roundTrip.contains("Alex Example") && original == cv)
let savedAgain = RunStore.summary(for:today(),config)!
precondition(savedAgain.roles == final.roles)
print("Scan → import CV → rank → \(studio.drafts.count) drafts → PDF → text extraction passed. CV and scan unchanged.")

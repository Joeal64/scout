import SwiftUI
import AppKit

let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
defer { try? FileManager.default.removeItem(at:folder) }
setenv("SCOUT_DATA",folder.path,1)
let app = NSApplication.shared
app.applicationIconImage = NSImage(contentsOfFile:"App/Resources/AppIcon.icns")
let model = AppModel()
let store = Tracker.shared
let demo = [Role(company:"North Quay",title:"Graduate Software Engineer",location:"Dublin, Ireland",url:"https://example.org/1"),Role(company:"Larch Studio",title:"Junior Data Analyst",location:"Cork, Ireland",url:"https://example.org/2"),Role(company:"Fieldwork",title:"Associate Developer",location:"London, UK",url:"https://example.org/3")]
let task = Deadline(company:"North Quay",what:"Coding assessment",due:today(),url:"https://example.org/test")
let summary = Summary(date:today(),headline:"Three new roles and one assessment",roles:demo,deadlines:[task])
let dir = URL(fileURLWithPath:RunStore.folder(for:today(),model.config))
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
try JSONEncoder().encode(summary).write(to:dir.appendingPathComponent("SUMMARY.json"))
try "# Today’s matches\n\nThree new roles.\n## Dublin\nGraduate Software Engineer".write(to:dir.appendingPathComponent("REPORT.md"),atomically:true,encoding:.utf8)
store.mark(demo[0],.interview); store.mark(demo[1],.saved); store.mark(demo[2],.applied)
model.live.phase = "done"; model.history = RunStore.history(model.config); model.selectedRun = today()
let out = URL(fileURLWithPath:"build/render")
try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
func render<V:View>(_ v:V,_ name:String,_ width:Int,_ height:Int,_ dark:Bool) throws {
    let appearance = NSAppearance(named:dark ? .darkAqua : .aqua)!
    let content = v.frame(width:CGFloat(width),height:CGFloat(height)).background(Color(nsColor:.windowBackgroundColor)).environment(\.colorScheme,dark ? .dark : .light)
    let view = NSHostingView(rootView:content)
    view.appearance = appearance
    view.frame = NSRect(x:0,y:0,width:width,height:height)
    view.layoutSubtreeIfNeeded()
    guard let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds) else { fatalError() }
    view.cacheDisplay(in:view.bounds,to:rep)
    let bytes = rep.representation(using:.png,properties:[:])!
    try bytes.write(to:out.appendingPathComponent(name + (dark ? "-dark" : "") + ".png"))
}
for dark in [false,true] {
    model.page = "today"
    for phase in ["idle","scanning","done"] {
        model.live.phase = phase
        try render(ScanControl(model:model),"button-" + phase,220,68,dark)
    }
    for page in ["today","applications","assessments","report","history","kit","settings","feedback","about"] {
        model.page = page
        try render(DashboardView(m:model),page,860,640,dark)
    }
    for i in 0...5 {
        let o = OnboardingModel(store:model.store)
        o.step = i
        o.settings.agents.list = [AgentStatus(key:"claude",name:"Claude Code",path:nil,version:nil),AgentStatus(key:"codex",name:"Codex",path:nil,version:nil)]
        try render(OnboardingView(m:o,s:o.settings,finish:{ _ in }),"step-\(i)",550,590,dark)
    }
    try render(SummaryPopup(s:summary,extraErrors:[],openReport:{},openApp:{},close:{}),"summary",470,620,dark)
}
for dark in [false,true] {
    model.page = "today"
    model.live = LiveState(stats:ScanStats(current:"Scan paused",done:5,total:10,found_so_far:350,matches_so_far:3,recent:["Reading company listings","Scan paused"],state:"paused"),percent:45,phase:"scanning")
    try render(DashboardView(m:model),"paused",820,590,dark)
    model.live.phase = "done"
    var saved = summary
    saved.agentProblem = "Codex ran out of usage. Results so far are kept. Try again at 6:22 PM."
    saved.failedAgent = "codex"
    saved.roles?[0].unchecked = true
    try JSONEncoder().encode(saved).write(to:dir.appendingPathComponent("SUMMARY.json"))
    try render(DashboardView(m:model),"limit",820,590,dark)
}

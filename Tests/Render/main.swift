import SwiftUI
import AppKit

let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
defer { try? FileManager.default.removeItem(at:folder) }
setenv("SCOUT_DATA",folder.path,1)
useMonochromeControls()
let app = NSApplication.shared
app.applicationIconImage = NSImage(contentsOfFile:"App/Resources/AppIcon.icns")
let model = AppModel()
let store = Tracker.shared
let demo = [Role(company:"Monzo",title:"Graduate Credit Analyst",location:"London, UK",url:"https://example.org/1",facts:JobFacts(pay:"£30,000 to £35,000",office:"2 to 3 days a week in the office",holiday:"25 days' holiday")),Role(company:"Larch Studio",title:"Junior Data Analyst",location:"Toronto, ON",url:"https://example.org/2"),Role(company:"Fieldwork",title:"Associate Nurse",location:"Leeds, UK",url:"https://example.org/3")]
func inDays(_ n:Int) -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from:Date().addingTimeInterval(Double(n)*86400)) }
let task = Deadline(company:"North Quay",what:"Online numeracy test",due:today(),url:"https://example.org/test")
let extra = [Deadline(company:"Larch Studio",what:"First interview with the hiring manager",due:inDays(1),url:"https://example.org/call"),Deadline(company:"Harbour Health",what:"Assessment centre exercise",due:inDays(9),url:"https://example.org/day"),Deadline(company:"Old Mill",what:"Online test",due:inDays(-6),url:"https://example.org/old")]
let summary = Summary(date:today(),headline:"Three new roles and one assessment",roles:demo,deadlines:extra + [task,Deadline(company:"Harbour Bank",what:"Graduate programme applications close",due:today(),url:"https://example.org/close")])
let dir = URL(fileURLWithPath:RunStore.folder(for:today(),model.config))
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
try JSONEncoder().encode(summary).write(to:dir.appendingPathComponent("SUMMARY.json"))
try "# Today’s matches\n\nThree new roles.\n## London\nGraduate Credit Analyst".write(to:dir.appendingPathComponent("REPORT.md"),atomically:true,encoding:.utf8)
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
    for page in ["today","applications","report","history","kit","settings","feedback","about","setup"] {
        model.page = page
        try render(DashboardView(m:model),page,860,640,dark)
        if page == "applications" {
            for c in [Deadline.Category.assessment,.interview] { TrackTab.shared.tab = c; try render(DashboardView(m:model),"track-" + c.rawValue.lowercased(),860,640,dark) }
            TrackTab.shared.tab = .application
        }
        if page == "today" { try render(DashboardView(m:model),"today-tall",860,1100,dark) }
    }
    for i in 0...5 {
        let o = OnboardingModel(store:model.store)
        o.step = i
        o.settings.agents.list = [AgentStatus(key:"claude",name:"Claude Code",path:nil,version:nil),AgentStatus(key:"codex",name:"Codex",path:nil,version:nil)]
        try render(OnboardingView(m:o,s:o.settings,finish:{ _ in }),"step-\(i)",550,590,dark)
    }
    try render(SummaryPopup(s:summary,extraErrors:[],openReport:{},openApp:{},close:{}),"summary",470,620,dark)
}
let cards = AgentsModel()
cards.list = [AgentStatus(key:"claude",name:"Claude Code",path:"/x",version:"2.1.347",signed:false),AgentStatus(key:"codex",name:"Codex",path:"/x",version:"0.177.4",signed:true,limit:"Out of usage until 4:14 PM")]
Guides.bundled = "Engine/guides.json"
RoleDetailWindow.cv = { "Alex Example\nExperience\n- Built an Excel model that forecast credit risk for a student loan project\n- Helped customers with finance questions in a bank branch" }
for dark in [false,true] {
    for (name,tab,r) in [("job","apply",demo[0]),("company","company",demo[0]),("interview","interview",demo[0]),("recruiter","recruiter",demo[0]),("noguide","interview",demo[1])] {
        var r = r; if name == "recruiter" { r.contact = "sam.lee@example.org" }
        let m = RoleDetailModel(role:r); m.tab = tab
        try render(RoleDetailView(m:m,config:Config()),"role-" + name,560,name == "interview" ? 900 : 560,dark)
    }
}
var codexAI = Config.AI(); codexAI.mode = "codex"
for dark in [false,true] { try render(AgentSetup(agents:cards,ai:.constant(codexAI),quick:.constant(true)).padding(20),"agent-states",520,270,dark) }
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
let testCV = """
Alex Example
alex@example.org

Experience
• Created weekly dashboards
• Built a Python API and wrote SQL queries

Education
BSc Computer Science
"""
let studio = model.kit.studio
studio.replace(testCV,source:nil)
let cvRoles = [Role(company:"North Quay",title:"Junior Data Analyst",url:"https://example.org/1",jobTerms:["python","sql","git","api"]),Role(company:"Example",title:"Junior Analyst",url:"https://example.org/2",jobTerms:["sql","excel"])]
studio.shortlist(cvRoles)
for dark in [false, true] { try! render(CVReadView(studio:studio).padding(20),"cv-read",620,420,dark) }
while studio.ranking { RunLoop.current.run(until:Date().addingTimeInterval(0.1)) }
var chatConfig = Config()
chatConfig.ai.mode = "codex"
model.console.configure(chatConfig)
model.console.observe(LiveState(stats:ScanStats(done:7,total:12,matches_so_far:3),percent:58,phase:"scanning"))
for dark in [false,true] {
    try render(CVStudio(studio:studio,kit:model.kit,roles:cvRoles),"tailor",780,520,dark)
    try render(ConsoleView(chat:model.console,model:model),"agent",650,460,dark)
}

try Data().write(to:folder.appendingPathComponent("morning.sh"))
model.store.config.workspace = folder.path
let sampleStatus = "[############........] 63% | 1991/3124 actions | stages 19/19 ok | LinkedIn 11/40 pages | DONE (all stages ok)"
model.live = LiveState(raw:sampleStatus,percent:63,phase:"scanning",detail:RunStore.workspaceMessage(sampleStatus,phase:"scanning"))
try render(LiveScan(model:model),"workspace",680,140,true)

// A running scan with the time left.
model.live = LiveState(stats:ScanStats(current:"Reading LinkedIn listings",done:41,total:46,found_so_far:8120,matches_so_far:23,recent:["Example Bank · 212 postings"]),percent:60,phase:"scanning",pace:PaceEstimate(left:250,percent:60,late:false))
for dark in [false,true] { try! render(LiveScan(model:model).padding(20),"time-left",700,300,dark) }

import Foundation

let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
defer { try? FileManager.default.removeItem(at:dir) }
let tracker = Tracker(folder:dir.path)
let role = Role(company:"Example",title:"Graduate engineer",url:"https://example.org/careers/1")
tracker.hide(role)
precondition(tracker.data.hidden.contains(role.key))
tracker.undo()
precondition(!tracker.data.hidden.contains(role.key))
for stage in Stage.allCases {
    tracker.mark(role,stage)
    precondition(Tracker(folder:dir.path).data.entries[role.key]?.stage == stage)
}
let task = Deadline(company:"Example",what:"Assessment",due:today(),url:"https://example.org/test")
precondition(task.direct?.host == "example.org" && task.invitation.contains("mail.google.com"))
precondition(Deadline(url:"file:///example").direct == nil)
let gmail = "https://mail.google.com/mail/u/0/#inbox/example"
precondition(Deadline(gmail:gmail).invitation == gmail)
for w in ["Online assessment due at noon","Take-home task assignment","Follow-up call","HireVue video interview"] { precondition(Deadline(what:w).isAssessment, w) }
for w in ["Graduate Software Engineer, London (1234)","Graduate Software Tester, Dublin","Part Time Sales Assistant, Cork","Graduate Developer, Galway","Junior Engineer, 23:59 CET"] { precondition(!Deadline(what:w).isAssessment, w) }
precondition(Deadline(what:"Graduate Developer",kind:"assessment").isAssessment)
tracker.edit { r in r.completed.insert(task.id); r.contacts[role.key] = Outreach(name:"Lee"); r.tasks[task.id] = task }
let restored = Tracker(folder:dir.path)
precondition(restored.data.completed.contains(task.id) && restored.data.contacts[role.key]?.name == "Lee")
let draft = KitProfile.extract("sample@example.com +353 87 000 0000\ngithub.com/example")
precondition(draft["email"] == "sample@example.com" && draft["github"] == "https://github.com/example")
let raw = try KitProfile.payload(["first":"Lee","last":"Example","cv":"private"])
precondition(!raw.contains("private") && raw.contains("Lee Example"))
precondition(daysUntil(today()) == 0)
try "broken".write(to:tracker.file,atomically:true,encoding:.utf8)
let locked = Tracker(folder:dir.path)
precondition(!locked.edit { $0.entries = [:] })
print("Tracker, outreach, deadline, link and application kit checks passed")
var workspace = Config()
workspace.workspace = dir.path
let day = "2026-01-02"
let fm = FileManager.default
try Data().write(to:dir.appendingPathComponent("morning.sh"))
let run = dir.appendingPathComponent("runs/\(day)_full_rescan")
try fm.createDirectory(at:run,withIntermediateDirectories:true)
try Data("sample".utf8).write(to:run.appendingPathComponent("REPORT.md"))
try fm.createDirectory(at:dir.appendingPathComponent("runs/.morning_\(day)"),withIntermediateDirectories:true)
let status = dir.appendingPathComponent("runs/\(day)_morning.status")
try Data("scanning".utf8).write(to:status)
precondition(ManualScan.running(day,workspace))
precondition((try? ManualScan.archive(day,workspace)) == nil)
try Data("done".utf8).write(to:status)
let snapshot = try ManualScan.archive(day,workspace)
precondition(!RunStore.alreadyRan(day,workspace) && snapshot.count == 3)
ManualScan.restore(snapshot)
let restoredText = try String(contentsOf:run.appendingPathComponent("REPORT.md"),encoding:.utf8)
precondition(restoredText == "sample" && RunStore.alreadyRan(day,workspace))
print("Active scan guards, archival and rollback passed")

for args in [["Scout"],["Scout","--enable-login-item"],["Scout","-psn_0_123"]] {
    precondition(LaunchPolicy.showDashboard(firstRun:false,login:false,arguments:args))
    precondition(!LaunchPolicy.showDashboard(firstRun:true,login:false,arguments:args))
    precondition(!LaunchPolicy.showDashboard(firstRun:false,login:true,arguments:args))
}
precondition(!LaunchPolicy.showDashboard(firstRun:false,login:false,arguments:["Scout","--settings"]))
print("Launch checks passed")

import PDFKit
let cvSample = """
Alex Example
alex@example.org

Experience
Example Works · 2025
• Ran weekly training
• Built Python APIs with SQL

Education
BSc Computing
"""
let jobs = (0..<1000).map { i in Role(company:"Example \(i)",title:i == 712 ? "Python developer" : "Data analyst",url:"https://example.org/\(i)",jobTerms:i == 712 ? ["api","sql"] : ["sql","tableau","azure"]) }
let ranked = CVTailor.rank(jobs,cv:cvSample)
precondition(ranked.count == 1000 && ranked[0].role == jobs[712])
let tailored = CVTailor.draft(cvSample,for:ranked[0])
precondition(tailored.contains("• Built Python APIs with SQL\n• Ran weekly training"))
precondition(tailored.contains("Alex Example\nApplication for Python developer · Example 712"))
precondition(!tailored.contains("tableau"))
let tex = CVExport.latex("Alex\nR&D 100% C# $ ^ _ {a} \\input{untrusted}")
precondition(tex.contains("R\\&D 100\\% C\\#") && !tex.contains("\\input{"))
let pdf = try CVExport.pdf(tailored + String(repeating:"\nSample body text 123",count:120) + "\nFinal marker")
let pdfDoc = PDFDocument(data:pdf)!
precondition(pdfDoc.pageCount >= 2 && pdfDoc.string!.contains("Final marker") && pdfDoc.string!.contains("Python"))
let people = CVTailor.people("Example & Co",school:"TU Dublin")!
precondition(people.contains("%26") && !people.contains("alex"))
let progressLine = "[##...] 58% | 1835/3124 actions | stages 19/19 ok | LinkedIn 7/40 pages | DONE (all stages ok)"
precondition(!RunStore.workspaceMessage(progressLine,phase:"scanning").contains("DONE"))
precondition(RunStore.workspaceMessage(progressLine,phase:"review: Claude Code").contains("Claude Code"))
let chat = AgentConsole()
var aiConfig = Config()
aiConfig.ai.mode = "codex"
chat.configure(aiConfig)
chat.messages.append(AgentMessage(sender:"You",body:"Private test"))
aiConfig.ai.mode = "claude"
chat.configure(aiConfig)
precondition(chat.messages.isEmpty && chat.name == "Claude Code")
let fakeChat = dir.appendingPathComponent("chat")
try """
#!/bin/sh
cat >/dev/null
echo '{"type":"item.completed","item":{"type":"agent_message","text":"Plain chat reply"}}'
""".write(to:fakeChat,atomically:true,encoding:.utf8)
try FileManager.default.setAttributes([.posixPermissions:0o700],ofItemAtPath:fakeChat.path)
let answer = AgentRun.run("codex",fakeChat.path,[],"Private test",purpose:"Agent chat",timeout:4,chat:ChatCancellation())
precondition(answer.status == 0 && answer.text == "Plain chat reply")
let savedUsage = try String(contentsOfFile:AgentRun.log,encoding:.utf8)
precondition(!savedUsage.contains("Private test") && !savedUsage.contains("Plain chat reply"))
print("1,000-role CV ranking, evidence, PDF pagination, LaTeX escaping, referral URL, workspace status and private chat checks passed")

precondition(AgentConsole.question("/btw Why is it waiting?") == "Why is it waiting?")
precondition(AgentConsole.question("/stop") == nil && AgentConsole.question("/btw /run") == nil)
precondition(AgentConsole.question("Which skills match?") == "Which skills match?")

let exampleStatus = "[############........] 63% | 1991/3124 actions | stages 19/19 ok | LinkedIn 11/40 pages | DONE (all stages ok)"
let readable = RunStore.workspaceMessage(exampleStatus,phase:"scanning")
precondition(readable == "Checking LinkedIn · 11 of 40 pages checked")
chat.observe(LiveState(raw:exampleStatus,percent:63,phase:"scanning",detail:readable))
precondition(chat.snapshot.contains("63%") && chat.snapshot.contains("11 of 40") && !chat.snapshot.contains("DONE"))
precondition(chat.log.last?.contains("1991/3124") == true)

let hit = ISO8601DateFormatter().string(from:Calendar.current.date(bySettingHour:15,minute:0,second:0,of:Date())!)
let hitDate = ISO8601DateFormatter().date(from:hit)!
func spent(_ note:String?) -> [UsageEntry] { [UsageEntry(at:hit,agent:"codex",purpose:"Run the scan",seconds:1,ok:false,note:note)] }
let codexLimit = AgentRun.limit("codex","You’ve hit your usage limit. Try again at 4:14 PM.",now:hitDate)
precondition(AgentRun.limited("codex",spent(codexLimit),now:hitDate.addingTimeInterval(600)) == "Out of usage until 4:14 PM")
precondition(AgentRun.limited("codex",spent(codexLimit),now:hitDate.addingTimeInterval(5000)) == nil)
precondition(AgentRun.limited("claude",spent(codexLimit),now:hitDate) == nil)
precondition(AgentRun.limited("codex",spent(AgentRun.limit("codex","quota")),now:hitDate.addingTimeInterval(600)) != nil)
precondition(AgentRun.limited("codex",spent(nil),now:hitDate) == nil)
print("Usage limit shows and clears at its reset time")

let dated = AgentRun.resetDate("try again at Dec 18th, 2026 12:21 AM.",from:hitDate)!
let dc = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute],from:dated)
precondition(dc.year == 2026 && dc.month == 12 && dc.day == 18 && dc.hour == 0 && dc.minute == 21)
precondition(AgentRun.resetDate("Your limit resets 3pm (Europe/Dublin)",from:hitDate) != nil)
precondition(AgentRun.resetDate("Try again later. 429",from:hitDate) == nil && AgentRun.resetDate("try again in 5 minutes",from:hitDate) == nil)
let far = hitDate.addingTimeInterval(3*86400)
var weekly = spent(AgentRun.limit("codex","usage limit"))[0]
weekly.reset = ISO8601DateFormatter().string(from:far)
precondition(AgentRun.limited("codex",[weekly],now:hitDate.addingTimeInterval(86400))!.contains(", "))
precondition(AgentRun.limited("codex",[weekly],now:far.addingTimeInterval(60)) == nil)
precondition(AgentRun.limit("codex","usage limit, try again at Dec 18th, 2099 12:21 AM")!.hasSuffix("Try again on 18 Dec at 12:21 AM."))
let when = ISO8601DateFormatter().date(from:"2026-12-15T12:00:00Z")!
precondition(ScanEngine.workdayDate("Posted Today",now:when) == "2026-12-15" && ScanEngine.workdayDate("Posted 4 Days Ago",now:when) == "2026-12-11" && ScanEngine.workdayDate("Posted 30+ Days Ago",now:when) == "2026-11-14" && ScanEngine.workdayDate(nil) == nil)
precondition((try? ScanEngine.workday("bad id","X",Config())) == nil)
print("Reset dates and Workday parsing passed")

// Ask agent reads the run, never email links, and has no tools.
let seen = Summary(date:day,lead:"Claude Code",headline:"One role",roles:[Role(company:"Acme",title:"Graduate Developer",location:"Dublin",url:"https://example.org/7",why:["Asks for Python"])],deadlines:[Deadline(company:"Acme",what:"Test",due:"2026-01-05",gmail:"https://mail.google.com/mail/?authuser=x#all/thread-f:1")],excluded:[Excluded(company:"Beta",title:"Senior Dev",location:"Cork",reason:"Asks for 5+ years")])
try JSONEncoder().encode(seen).write(to:run.appendingPathComponent("SUMMARY.json"))
try "Invite: https://mail.google.com/mail/u/0/#all/thread-f:99 please read".write(to:run.appendingPathComponent("REPORT.md"),atomically:true,encoding:.utf8)
let runText = RunContext.text(workspace,LiveState(),["10:00 reading boards"])
for part in ["Graduate Developer at Acme","Asks for Python","Senior Dev at Beta","Asks for 5+ years","due 2026-01-05","reading boards","[email link] please read"] { precondition(runText.contains(part),part) }
precondition(!runText.contains("mail.google.com") && RunContext.text(workspace,LiveState(),[],limit:300).count <= 300)
print("Ask agent run context passed")

var soft = Config(); soft.locations = ["Ireland"]; soft.field_keywords = ["software","engineer","data"]; soft.title_include = ["graduate"]
func job(_ t:String,_ provider:String = "GradIreland") -> Posting { Posting(provider:provider,provider_url:"",company:"X",title:t,location:"Cork; Ireland",url:"https://example.org",posted:nil,remote:false,description:"") }
precondition(!ScanEngine.check(job("Graduate Civil Engineer"),soft).0 && ScanEngine.check(job("Graduate Civil Engineer"),soft).2 != nil)
precondition(ScanEngine.check(job("Software Engineer"),soft).0 && !ScanEngine.check(job("Software Engineer","Lever"),soft).0)
precondition(ScanEngine.check(job("Graduate Manufacturing Data Engineer"),soft).0)
soft.field_keywords = ["mechanical"]; precondition(ScanEngine.check(job("Graduate Mechanical Engineer"),soft).0)
let store2 = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:store2.appendingPathComponent("runs/2030-01-01"),withIntermediateDirectories:true)
try Data(#"{"deadlines":[{"company":"Old","due":"2030-02-01","url":"https://a","kind":"application"},{"company":"Gone","due":"2029-12-01","url":"https://b","kind":"application"}]}"#.utf8).write(to:store2.appendingPathComponent("runs/2030-01-01/SUMMARY.json"))
let due = ScanEngine.closing(["roles":[["company":"New","title":"Dev","closes":"2030-01-20","url":"https://c"],["company":"None","closes":"","url":"https://d"]]],data:store2.path,date:"2030-01-02")
precondition(due.compactMap { $0["company"] as? String } == ["New","Old"])
var turns = Config(); turns.ai.mode = "alternate"
precondition(Agents.keys.contains(Agents.selected(turns)!))
print("GradIreland rules, closing dates and taking turns passed")

func at(_ l:String,_ w:String...) -> Bool { ScanEngine.place(l,in:w) != nil }
precondition(at("Sheffield, UK","United Kingdom") && at("Leeds, England","UK") && at("London, United Kingdom","UK") && at("Cambridge, UK; Boston, MA","United Kingdom"))
precondition(!at("Dublin, CA","Dublin") && !at("Dublin, OH, United States","Dublin") && !at("London, ON","London") && at("Dublin, CA; Dublin, Ireland","Dublin"))
precondition(at("Dublin","Dublin") && at("Cork, County Cork, Ireland","Ireland") && at("Munich, Germany","Western Europe") && !at("Warsaw, Poland","Western Europe") && at("Warsaw, Poland","Europe"))
precondition(at("Austin, TX","Austin, TX") && at("San Francisco, CA, United States","United States") && !at("Kyiv, Ukraine","UK"))
var out = Config(); out.locations = ["Western Europe"]; out.exclude_locations = ["Poland"]; out.field_keywords = []; out.title_include = []
precondition(!ScanEngine.check(Posting(provider:"X",provider_url:"",company:"X",title:"Dev",location:"Warsaw, Poland",url:"u",posted:nil,remote:false,description:""),out).0)
var tech = Config(); tech.locations = ["United Kingdom"]; tech.field_keywords = ["software"]; tech.title_include = ["graduate"]
func uk(_ t:String) -> Posting { Posting(provider:"X",provider_url:"",company:"X",title:t,location:"Leeds, UK",url:"u",posted:nil,remote:false,description:"") }
precondition(ScanEngine.check(uk("Technology Graduate"),tech).0 && !ScanEngine.check(uk("Marketing Graduate"),tech).0)
print("Place names passed")

let liURL = "https://www.linkedin.com/jobs/view/12345"
precondition(LinkedInInterest.valid(liURL) && !LinkedInInterest.valid("https://linkedin.com.example.org/jobs/view/123"))
precondition(LinkedInInterest.card("<span>12 applicants</span>") == "12 applicants")
precondition(LinkedInInterest.card("<span>Be among the first 25 applicants</span>") == nil)
precondition(LinkedInInterest.parse("Over 100 applicants")?.band == "High")
precondition(LinkedInInterest.parse("1,234 people clicked apply")?.clicks == true)
precondition(LinkedInInterest.parse("15+ applicants")?.band == "")
precondition(LinkedInInterest.parse("5 applicants last month") == nil)
let liNow = Date().timeIntervalSince1970*1000
precondition(LinkedInInterest(label:"12 applicants",at:liNow).exact == 12)
precondition(LinkedInInterest(label:"12 applicants",at:liNow-90000000).exact == nil)
precondition(LinkedInInterest(label:"12 people clicked apply",at:liNow).exact == nil)
var liJob = job("Graduate Software Developer","LinkedIn")
liJob.url = liURL; liJob.company = "Example"; liJob.location = "Dublin"
var directJob = liJob; directJob.provider = "Lever"; directJob.url = "https://example.org/1"
precondition(LinkedInInterest.listing(directJob,in:[liJob,directJob])?.url == liURL)
liJob.location = "London"
precondition(LinkedInInterest.listing(directJob,in:[liJob,directJob]) == nil)
print("LinkedIn competition tests passed")
let usageName = "ScoutTest-"+UUID().uuidString
let usagePrefs = UserDefaults(suiteName:usageName)!
precondition(UsageTotals.events(scan:true,day:"a",defaults:usagePrefs).isEmpty)
usagePrefs.set(true,forKey:UsageTotals.key)
precondition(UsageTotals.events(scan:true,day:"a",defaults:usagePrefs) == ["first_scan","scan_day"])
precondition(UsageTotals.events(scan:true,day:"a",defaults:usagePrefs).isEmpty)
precondition(UsageTotals.events(scan:true,day:"b",defaults:usagePrefs) == ["scan_day"])
precondition(UsageTotals.events(scan:false,day:"b",defaults:usagePrefs) == ["first_save"])
usagePrefs.removePersistentDomain(forName:usageName)

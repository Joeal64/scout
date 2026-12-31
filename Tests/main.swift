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
precondition(daysUntil("2026-12-21", from: "2026-12-18") == 3 && daysUntil("2026-12-21", from: "2026-12-20") == 1)
precondition(daysUntil("2026-12-18", from: "2026-12-20") == -2 && daysUntil("2027-01-01", from: "2026-12-31") == 1)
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
let people = CVTailor.people("Example & Co",school:"Example University")!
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
// Changing the settings applies to roles a scan has already found.
var dublin = soft; dublin.locations = ["Dublin"]; dublin.field_keywords = ["software"]; dublin.remote_ok = false
func row(_ t:String,_ l:String) -> [String:Any] { ["title":t,"location":l,"company":"X","url":"u","provider":"Lever"] }
precondition(ScanEngine.recheck(row("Graduate Software Engineer","Dublin, Ireland"),dublin).0)
precondition(ScanEngine.recheck(row("Graduate Software Engineer","Leeds, UK (hybrid)"),dublin) == (false,"Not in your locations (Leeds, UK (hybrid))"))
precondition(!ScanEngine.recheck(row("Junior Software Engineer","Dublin, Ireland"),dublin).0 && !ScanEngine.recheck(row("Graduate Software Engineer","Remote"),dublin).0)
var added = row("Technology Analyst Programme","Dublin"); added["source"] = "reviewer"; precondition(ScanEngine.recheck(added,dublin).0)
added["location"] = "Leeds, UK"; precondition(!ScanEngine.recheck(added,dublin).0)
dublin.remote_ok = true; precondition(ScanEngine.recheck(row("Graduate Software Engineer","Remote"),dublin).0 && ScanEngine.recheck(row("Graduate Software Engineer",""),dublin).0)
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
let liNow = Date().timeIntervalSince1970*1000 - 1000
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

// Nothing about any one person ships as a default.
let blank = Config()
precondition(blank.field_keywords.isEmpty && blank.locations.isEmpty && blank.profile.looking_for.isEmpty && blank.sources.companies.isEmpty && blank.sources.linkedin_location.isEmpty)
precondition(ScanEngine.linkedinPlace(blank) == "Worldwide" && CVStudioModel().school.isEmpty)
var lp = Config(); lp.locations = ["Remote","Leeds"]; precondition(ScanEngine.linkedinPlace(lp) == "Leeds")
precondition(Deadline(what:"Sam | Lee Follow On, 2:30 pm UK").isAssessment)
for (text,code) in [("Leeds LS1 4AP","LS1 4AP"),("Toronto, ON M5V 2T6","M5V 2T6"),("Austin, TX 78701","78701"),("Dublin D02 X285","D02 X285")] { precondition(KitProfile.extract("a@example.org\n"+text)["postcode"] == code,text) }
let people16 = try People.failures("Tests/people.json")
people16.wrong.forEach { print("✖",$0) }
precondition(people16.wrong.isEmpty)
print("\(people16.count) made-up job seekers passed")

Guides.bundled = "Engine/guides.json"
precondition((Guides.file?.companies.count ?? 0) > 240)
func guide(_ c: String, _ u: String = "") -> String? { Guides.find(c, url: u)?.name }
precondition(guide("Monzo") == "Monzo" && guide("Monzo Ltd") == "Monzo" && guide("Deliveroo ") == "Deliveroo" && guide("Nobody Example Ltd") == nil)
// Several companies are called Runway or Notion. Only a job on the right board gets the guide.
precondition(guide("Runway") == nil && guide("Runway","https://jobs.ashbyhq.com/runway/123") == "Runway" && guide("Runway","https://example.org/runway") == nil)
precondition(guide("Visa","https://visa.wd5.myworkdayjobs.com/Visa/job/1") == "Visa" && guide("Solaris","https://example.org") == nil)
let monzo = Guides.find("Monzo",url:nil)!.guide, barclays = Guides.find("Barclays",url:nil)!.guide
precondition(monzo.interviews(for:"Senior Credit Risk Analyst").best?.role == "Credit and risk" && monzo.interviews(for:"Backend Engineer").best?.role == "Engineering" && monzo.interviews(for:"Office Manager").best == nil)
precondition(barclays.interviews(for:"Summer Intern, Markets").best?.role == "Internships and graduates" && barclays.interviews(for:"Branch Manager").best?.role == "Experienced hires")
for (n,g) in Guides.file!.companies { precondition(g.summary?.isEmpty == false && g.summary!.count < 340, n)
    for i in g.interviews ?? [] { precondition(["employer","candidates"].contains(i.by ?? "") && (i.stages?.count ?? 0) >= 2 && i.stages!.allSatisfy { $0.count == 2 } && i.sources?.isEmpty == false, n) } }
precondition(Guides.contact("Questions? Email anna.smith@example.com today") == "anna.smith@example.com")
for t in ["Need an adjustment? Write to jane.doe@example.com","Send to talent.team@example.com","careers@example.com","No unsolicited CVs to joe.bloggs@example.com"] { precondition(Guides.contact(t) == nil, t) }
precondition(Guides.glassdoor("A & B","Nurse").contains("%26"))
print("Company and interview guides passed")

// Overdue things can be finished or dismissed, and stay that way when a later scan rewords them.
let box = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try FileManager.default.createDirectory(at:box,withIntermediateDirectories:true)
try Data(#"{"entries":{},"hidden":[],"tasks":{},"completed":["old"],"contacts":{},"muteEmpty":false,"reminders":true,"reminded":[]}"#.utf8).write(to:box.appendingPathComponent("marks.json"))
let todo = Tracker(folder:box.path)
precondition(todo.warning.isEmpty && todo.data.completed.contains("old"),"A tracker saved by an older version must still open")
let late = Deadline(company:"Example",what:"Online test",due:"2026-12-14"), reworded = Deadline(company:"EXAMPLE",what:"Four online tests, due at noon",due:"2026-12-14")
let other = Deadline(company:"Other",what:"Interview",due:"2026-12-14")
todo.edit { $0.tasks[late.id] = late; $0.tasks[other.id] = other }
let quiet = Config()
precondition(todo.tasks(quiet).filter { ["Example","Other"].contains($0.company ?? "") }.count == 2)
todo.dismiss(late); precondition(!todo.tasks(quiet).contains { $0.company == "Example" } && todo.isDismissed(reworded) && !todo.isDismissed(other) && !todo.isDone(late))
precondition(Tracker(folder:box.path).isDismissed(late))
todo.reopen(late); precondition(todo.tasks(quiet).contains { $0.company == "Example" })
todo.finish(late); precondition(todo.isDone(reworded) && !todo.isDone(other)); todo.reopen(reworded); precondition(!todo.isDone(late))
print("Marking complete, dismissing and undo passed")

// One page, three lists.
for (text,kind,want) in [("Online test, 40 minutes",nil,"Assessment"),("Take-home task for the interview",nil,"Assessment"),("Sam | Lee Follow On, 2:30 pm UK",nil,"Interview"),("First interview with the ward manager",nil,"Interview"),
    ("Recorded video interview","assessment","Interview"),("Welcome day","interview","Interview"),("Welcome day","assessment","Assessment"),("Staff Nurse, Manchester",nil,"Application"),("Call Centre Adviser, interviews in May","application","Application")] as [(String,String?,String)] {
    precondition(Deadline(what:text,kind:kind).category.rawValue == want,text)
}
let queue = ["2026-12-14","2026-12-20","2026-12-21","2026-12-29","2026-12-31","2027-01-04"].map { Deadline(company:$0,what:"Online test",due:$0) }
precondition(DueSoon.top(queue.reversed(),from:"2026-12-20").map(\.due) == ["2026-12-20","2026-12-21","2026-12-29"],"Today shows the three soonest, nothing overdue")
precondition(DueSoon.top([queue[0]],from:"2026-12-20").isEmpty)
print("Applications page and Due soon passed")

// Pay, office days, contract and holiday, from the post only.
struct FactFile: Decodable { struct Case: Decodable { var text, location: String; var expect: JobFacts }; var cases: [Case] }
let factFile = try JSONDecoder().decode(FactFile.self,from:Data(contentsOf:URL(fileURLWithPath:"Tests/facts.json")))
for c in factFile.cases { let got = JobFacts.read(c.text,location:c.location); if got != c.expect { print("✖",c.text,"| got",got.all) }; precondition(got == c.expect) }
let ld = #"<html><script type="application/ld+json">{"@type":"JobPosting","description":"&lt;p&gt;Come in 2 days a week in the office&lt;/p&gt;","baseSalary":{"currency":"GBP","value":{"minValue":28000,"maxValue":32000,"unitText":"YEAR"}}}</script></html>"#
precondition(JobFacts.page(ld,location:"Leeds, UK") == JobFacts(pay:"£28,000 to £32,000",office:"2 days a week in the office"))
precondition(JobFacts.closed("https://www.linkedin.com/jobs/view/1") && JobFacts.closed("https://ie.indeed.com/x") && !JobFacts.closed("https://jobs.lever.co/a/1") && !JobFacts.closed("https://jobs.ashbyhq.com/a/1"))
print("\(factFile.cases.count) job facts passed")

// Interview prep from your own CV, with nothing that identifies you sent on.
let sampleCV = "Alex Example\nalex@example.org | +44 7700 900123\nLeeds LS1 4AP\nExperience\n- Built a Python API with automated testing for a library app\n- Organised the summer fair for two hundred people\n- Wrote SQL reports in Excel for the finance team"
let shown = Guides.anonymous(sampleCV)
precondition(!shown.contains("Alex") && !shown.contains("@") && !shown.contains("7700") && !shown.contains("LS1") && shown.contains("Built a Python API"))
let picks = Guides.fromCV(sampleCV,role:Role(company:"X",title:"Backend Engineer",jobTerms:["python","api","sql"]),guide:nil)
precondition(picks.first?.line.hasPrefix("Built a Python API") == true && picks.first!.shared.contains("python") && !picks.contains { $0.line.contains("summer fair") })
precondition(Guides.fromCV("",role:Role(company:"X",title:"Nurse"),guide:nil).isEmpty)
func origin(_ by:String,_ n:Int?) -> String { InterviewGuide(by:by,year:2026,reports:n).origin }
precondition(origin("candidates",2) == "Reported by 2 candidates · 2026" && origin("candidates",1) == "Reported by 1 candidate · 2026" && origin("candidates",nil) == "Reported by candidates · 2026" && origin("candidates",0) == "Reported by candidates · 2026" && origin("employer",5) == "From the employer · 2026")
print("Interview prep from your CV passed")

let prepRole = Role(company:"Deloitte",title:"Graduate Software Engineer",location:"Dublin, Ireland",jobTerms:["sql"])
let localGuide = Guides.find("Deloitte",url:nil)!.guide
precondition(localGuide.interviews(for:prepRole.title!,location:prepRole.location!).best != nil)
precondition(localGuide.interviews(for:prepRole.title!,location:"London").best == nil)
precondition(localGuide.interviews(for:prepRole.title!,location:"Dublin, Ohio").best == nil)
precondition(InterviewPractice.select(prepRole).contains{$0.prompt.contains("join")})
precondition(InterviewPractice.select(Role()).count >= 3)
precondition(InterviewPractice.searches(prepRole).contains{$0.query.contains("DevelEire")})
var otherLocation = prepRole
otherLocation.location = "London"
precondition(InterviewPractice.slot(prepRole) != InterviewPractice.slot(otherLocation))
print("Offline practice and location matching passed")

struct CVCase: Decodable {
    var name: String, lines: [String], contains: [String], skills: [String], best: String, role: Role
    var entries: [[Cell]]
    enum Cell: Decodable { case s(String), n(Int)
        init(from d: Decoder) throws { let c = try d.singleValueContainer(); if let n = try? c.decode(Int.self) { self = .n(n) } else { self = .s(try c.decode(String.self)) } }
        var text: String { switch self { case .s(let s): return s; case .n(let n): return String(n) } } }
}
let cvCases = try! JSONDecoder().decode([CVCase].self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/cvs.json")))
for c in cvCases {
    let raw = c.lines.joined(separator: "\n"), d = CVDigest(raw)
    precondition(d.entries.map { [$0.kind, $0.title, $0.dates, String($0.points.count)] } == c.entries.map { $0.map(\.text) }, "\(c.name): \(d.entries)")
    precondition(d.skills == c.skills, "\(c.name): \(d.skills)")
    for x in c.contains { precondition(d.text.contains(x), "\(c.name) lost: \(x)") }
    precondition((d.picks(c.role, nil).first?.title ?? "") == c.best, "\(c.name): \(d.picks(c.role, nil))")
    precondition(d.text.range(of: "example\\.com|07700|353|sampledev|M1 1AA|Sample ", options: .regularExpression) == nil, "\(c.name) kept private details")
    precondition(CVDigest(CVDigest.clean(raw)) == d, "\(c.name) changes when read twice")
}
print("\(cvCases.count) made-up CVs read correctly")

let previousStage = tracker.data.entries[role.key]?.stage
tracker.mark(role, .offer)
precondition(tracker.data.entries[role.key]?.stage == .offer)
tracker.undoStage()
precondition(tracker.data.entries[role.key]?.stage == previousStage)

struct PaceCase: Decodable { var name: String, runs: [PaceRun], mark: Double, inMark: Double, elapsed: Double, shown: Int?, left: Double?, percent: Int?, late: Bool?, words: String? }
let paceCases = try! JSONDecoder().decode([PaceCase].self, from: Data(contentsOf: URL(fileURLWithPath: "Tests/pace.json")))
for c in paceCases {
    let e = Pace.estimate(c.runs, mark: c.mark, inMark: c.inMark, elapsed: c.elapsed, shown: c.shown ?? 0)
    precondition(e?.left == c.left && e?.percent == c.percent && e?.late == c.late && e.map(Pace.words) == c.words, "\(c.name): \(String(describing: e))")
}
// A whole scan: quick sources, then one that takes nine of the ten minutes. The second time round the bar follows the clock.
let paceFile = NSTemporaryDirectory() + UUID().uuidString, paceStart = Date(timeIntervalSince1970: 0)
func paceScan(_ w: PaceWatch, id: String, from: Int = 0, pausedAt: Int = -1) -> [Int: PaceEstimate?] {
    var seen = [Int: PaceEstimate?](), clock = from
    for t in stride(from: from, through: 600, by: 2) {
        if t == pausedAt { for _ in 0..<50 { clock += 2; _ = w.observe(id: id, key: "k", mark: 90, paused: true, stopping: false, now: paceStart + Double(clock)) } }
        seen[t] = w.observe(id: id, key: "k", mark: t < 60 ? Double(t * 3 / 2) : 90, paused: false, stopping: false, now: paceStart + Double(clock)); clock += 2
    }
    return seen
}
let watch1 = PaceWatch(file: paceFile)
precondition(paceScan(watch1, id: "a")[300]! == nil); watch1.finish(ok: true)
let watch2 = PaceWatch(file: paceFile), second = paceScan(watch2, id: "b", pausedAt: 200)
for t in [100, 200, 300, 400, 500] { precondition(abs(second[t]!!.percent - t / 6) <= 2 && abs(second[t]!!.left - Double(600 - t)) <= 5, "\(t): \(second[t]!!)") }
watch2.finish(ok: false); precondition(watch2.saved["k"]!.count == 1)
let joined = paceScan(PaceWatch(file: paceFile), id: "c", from: 300)
precondition(abs(joined[300]!!.left - 540) < 5, "opened halfway: \(joined[300]!!)")
print("Time left follows the clock")

// The daily scan starts at the chosen minute, and settings saved before minutes existed keep their hour.
func clock(_ h: Int, _ m: Int) -> Date { Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: h, minute: m))! }
func schedule(_ json: String) -> Config.Schedule { try! JSONDecoder().decode(Config.Schedule.self, from: Data(json.utf8)) }
var daily = schedule(#"{"enabled":true,"earliest_hour":6}"#)
precondition(daily.minutes == 360 && !daily.due(clock(5, 59)) && daily.due(clock(6, 0)))
daily.time = clock(18, 25)
precondition(daily.earliest_hour == 18 && daily.earliest_minute == 25 && !daily.due(clock(18, 24)) && daily.due(clock(18, 25)))
precondition(Config.Schedule.minutes(daily.time) == 1105)
daily = try! JSONDecoder().decode(Config.Schedule.self, from: JSONEncoder().encode(daily)); precondition(daily.minutes == 1105)
daily.enabled = false; precondition(!daily.due(clock(23, 0)))
precondition(schedule(#"{"earliest_hour":99,"earliest_minute":-5}"#).minutes == 1380)
print("Daily scan time")

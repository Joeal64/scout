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

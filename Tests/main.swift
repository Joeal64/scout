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

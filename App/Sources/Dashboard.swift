// Main window: Today (live run), History (past runs), Settings and About.
import SwiftUI
import ServiceManagement

final class AppModel: ObservableObject {
    let store = ConfigStore()
    lazy var settingsDraft = SettingsModel(store:store)
    let todayFilter = ResultFilter()
    let kit = KitModel()
    let console = AgentConsole()
    let feedback = FeedbackModel()
    @Published var live = LiveState()
    @Published var history: [RunInfo] = []
    @Published var page = "today"
    @Published var selectedRun: String? = nil
    @Published var errors: [String] = []
    @Published var update: String? = nil   // newer version tag, if any
    var config: Config { store.config }
    @Published private(set) var activeScanDay: String?
    var scanDay: String { activeScanDay ?? today() }

    func refresh() {
        let c = config, day = scanDay
        DispatchQueue.global().async {
            let l = RunStore.live(c, day:day), h = RunStore.history(c), e = RunStore.errors(c)
            DispatchQueue.main.async { guard !self.launching, day == self.scanDay else { return }; let l = l.timed(self.pace, c, day: day, failed: !self.launchError.isEmpty); self.live = l; self.history = h; self.errors = e; self.console.configure(self.config); self.console.observe(l) }
        }
    }

    let pace = PaceWatch(file: Paths.support + "/timings.json")
    @Published var launching = false
    @Published var launchError = ""
    var busy: Bool { launching || (!live.isDone && live.phase != "idle") }
    func manualScan() {
        let c = config, day = today()
        guard !busy && !ManualScan.running(day,c) else {
            launchError = "A scan is already running. Follow its progress here."
            refresh(); return
        }
        let repeatRun = RunStore.alreadyRan(day,c) || live.isDone
        if repeatRun {
            let alert = NSAlert()
            alert.messageText = "Run another scan today?"
            alert.informativeText = (c.usesWorkspace
                ? "Scout will move today’s earlier workspace results to runs/archive and start a fresh scan."
                : "Scout will check your sources again and keep today’s earlier matches.") + " Optional AI reviews can use additional account quota."
            alert.addButton(withTitle:"Run Again")
            alert.addButton(withTitle:"Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        startRun(repeatRun:repeatRun)
    }

    func startRun(repeatRun: Bool = false, retryAgent: String? = nil) {
        let c = config, day = today()
        guard retryAgent == nil || !c.usesWorkspace else { return }
        guard !launching, activeScanDay == nil, !ManualScan.running(day,c), repeatRun || !RunStore.alreadyRan(day,c) else { return }
        launching = true; launchError = ""
        var moved:[(URL,URL)] = []
        let p = Process()
        do {
            if c.usesWorkspace {
                p.currentDirectoryURL = URL(fileURLWithPath:c.workspace)
                p.executableURL = URL(fileURLWithPath:"/bin/bash")
                p.arguments = ["./morning.sh",day]
                guard FileManager.default.isReadableFile(atPath:c.workspace + "/morning.sh") else { throw CocoaError(.fileReadNoPermission) }
                if repeatRun { moved = try ManualScan.archive(day,c) }
            } else {
                p.executableURL = Bundle.main.resourceURL!.appendingPathComponent("Engine/run.sh")
                p.arguments = [Bundle.main.executablePath!,Paths.support,day,repeatRun ? "manual" : "daily"]
            }
            if let retryAgent { var env = ProcessInfo.processInfo.environment; env["SCOUT_REVIEW_ONLY"] = retryAgent; p.environment = env }
            p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
            p.terminationHandler = { process in
                DispatchQueue.main.async {
                    if process.terminationStatus == 0, retryAgent == nil,
                       let data = try? Data(contentsOf:URL(fileURLWithPath:RunStore.folder(for:day,c)+"/SUMMARY.json")),
                       let summary = try? JSONSerialization.jsonObject(with:data) as? [String:Any],
                       ["success","partial"].contains(summary["state"] as? String ?? "") {
                        UsageTotals.record(scan:true)
                    }
                    if process.terminationStatus != 0 { self.launchError = "The scanner stopped. Check the report and your source settings." }
                    self.activeScanDay = nil
                    self.refresh()
                }
            }
            try p.run()
            activeScanDay = day; pace.reset()
            live = LiveState(percent:0,phase:"scanning",detail:"Starting scan…")
            errors = []
            if repeatRun {
                UserDefaults.standard.removeObject(forKey:"summaryShown")
                UserDefaults.standard.removeObject(forKey:"errShown-" + day)
            }
        } catch {
            ManualScan.restore(moved)
            launchError = "Couldn’t start a scan. Check the scanner folder and available disk space."
            launching = false
            return
        }
        DispatchQueue.main.asyncAfter(deadline:.now()+1) { self.launching = false; self.refresh() }
    }

    @Published var reportDay = today()
    func showReport(_ day: String) {
        reportDay = day
        page = "report"
    }
    func reportPath(_ day: String) -> String { RunStore.folder(for: day, config) + "/REPORT.md" }
}

struct SidebarButton: View {
    let id: String; let title: String; let icon: String; @ObservedObject var m: AppModel
    @StateObject private var hover = HoverBox()
    var body: some View {
        let on = m.page == id
        Button { m.page = id } label: {
            HStack(spacing: 8) { Image(systemName: icon).foregroundStyle(on ? ink : ink).frame(width: 19); Text(title).fontWeight(on ? .semibold : .regular); Spacer() }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(on ? ink.opacity(0.13) : hover.on ? Color.primary.opacity(0.06) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .contentShape(RoundedRectangle(cornerRadius: 6))   // the whole row is clickable, not only the text
        }.buttonStyle(.plain).onHover { hover.on = $0 }
    }
}
final class HoverBox: ObservableObject { @Published var on = false }

struct DashboardView: View {
    @ObservedObject var tracker = Tracker.shared
    @ObservedObject var m: AppModel
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                SidebarButton(id: "today", title: "Today", icon: "sunrise", m: m)
                SidebarButton(id: "applications", title: "Applications", icon: "briefcase", m: m)
                SidebarButton(id: "kit", title: "Application Kit", icon: "person.text.rectangle", m: m)
                Text("Scans").font(.caption.bold()).foregroundStyle(.secondary).padding(.leading,10).padding(.top,14)
                SidebarButton(id: "report", title: "Report", icon: "doc.text", m: m)
                Button { m.console.open(m) } label: {
                    HStack(spacing:9) {
                        Image(systemName:"terminal").frame(width:18)
                        Text("Ask agent")
                        Spacer()
                        Image(systemName:"arrow.up.right.square").foregroundStyle(.secondary)
                    }.padding(.horizontal,10).padding(.vertical,7).contentShape(Rectangle())
                }.buttonStyle(.plain).keyboardShortcut("j",modifiers:.command).help("Ask a question or see the scan log")
                SidebarButton(id: "history", title: "History", icon: "clock.arrow.circlepath", m: m)
                Spacer()
                SidebarButton(id: "setup", title: "Setup", icon: "checklist", m: m)
                SidebarButton(id: "ai", title: "AI", icon: "sparkles", m: m)
                SidebarButton(id: "settings", title: "Settings", icon: "slider.horizontal.3", m: m)
                SidebarButton(id: "feedback", title: "Feedback", icon: "bubble.left", m: m)
                SidebarButton(id: "about", title: "About", icon: "info.circle", m: m)
                if let u = m.update {
                    Button { Updater.shared.present?() } label: {
                        Label("Update to \(u)", systemImage: "arrow.down.circle.fill").font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }.buttonStyle(InkButton()).controlSize(.large)
                    .help("A new version of Scout is ready. Click to see what's new and install it.")
                }
            }
            .padding(14).frame(width: 196)
            .background(Color(nsColor:.windowBackgroundColor))
            Divider()
            VStack(spacing:0) {
                if tracker.stageUndo != nil && (m.page == "today" || m.page == "applications") {
                    HStack { Text("Role stage changed"); Button("Undo stage change") { tracker.undoStage() }; Spacer() }
                        .font(.callout).padding(.horizontal,24).padding(.vertical,6)
                }
                if !tracker.warning.isEmpty { Text(tracker.warning).foregroundStyle(.red).padding(8) }
                switch m.page {
                case "applications": ApplicationsPage(config:m.config)
                case "report": ReportPage(m: m)
                case "history": HistoryPage(m: m)
                case "kit": ApplicationKit(kit:m.kit,roles:RunStore.summary(for:today(),m.config)?.roles ?? [])
                case "settings": SettingsPage(model: m.settingsDraft, onSaved: { m.refresh() })
                case "feedback": FeedbackPage(draft:m.feedback)
                case "about": AboutPage(m: m)
                case "ai": AIPage(m: m)
                case "setup": SetupPage(m: m)
                default: TodayPage(m: m)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            // Run Scan sits in the same top-right spot on every page. Today draws its own, next to View report.
            .overlay(alignment: .topTrailing) {
                if m.page != "today" { ScanControl(model: m).padding(.top, 29).padding(.trailing, 18) }
            }
        }
        .frame(minWidth: 820, minHeight: 590)
    }
}

private struct TodayScrollOffset: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct TodayPage: View {
    @ObservedObject var m: AppModel
    @ObservedObject var tracker = Tracker.shared
    @ModelState private var displayedRoles: [Role]? = nil
    @ModelState private var hasNewResults = false
    @ModelState private var readingBelowHeader = false
    var body: some View {
        let s = RunStore.summary(for:m.scanDay,m.config) ?? m.history.first.flatMap { RunStore.summary(for:$0.date,m.config) }
        let warnings = Array(Set(m.errors + (s?.errors ?? []))).sorted()
        let latestRoles = s?.roles ?? []
        let matches = displayedRoles ?? latestRoles
        let partial = !warnings.isEmpty || s?.agentProblem != nil || s?.headline?.hasPrefix("Stopped early") == true
        // A failed AI check isn't a missing job board.
        let onlyReview = !warnings.isEmpty && warnings.allSatisfy { $0.hasPrefix("Codex ") || $0.hasPrefix("Claude Code ") }
        let closing = tracker.tasks(m.config).filter { !tracker.isDone($0) }.sorted { (daysUntil($0.due) ?? 999) < (daysUntil($1.due) ?? 999) }
        VStack(spacing:0) {
            HStack(spacing:14) {
                VStack(alignment:.leading,spacing:4) {
                    Text("Today").font(.system(size:26,weight:.bold))
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).foregroundStyle(.secondary)
                }
                Spacer()
                if s != nil { Button("View report") { m.showReport(s?.date ?? m.scanDay) }.controlSize(.large) }
                ScanControl(model:m)
            }.padding(.leading,24).padding(.vertical,18)
            Divider()
            ScrollViewReader { reader in
            ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    Color.clear.frame(height:0).background(GeometryReader { proxy in
                        Color.clear.preference(key:TodayScrollOffset.self,value:proxy.frame(in:.named("scoutToday")).minY)
                    }).accessibilityHidden(true)
                    if !m.launchError.isEmpty { Label(m.launchError,systemImage:"exclamationmark.triangle") }
                    if m.busy {
                        LiveScan(model:m)
                    } else if let s {
                        if let problem = s.agentProblem, let key = s.failedAgent, !m.config.usesWorkspace {
                            ReviewRecovery(message:problem,key:key) { m.startRun(repeatRun:true,retryAgent:$0) }
                        }
                        HStack(alignment:.top,spacing:12) {
                            Image(systemName:partial ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .font(.title2).foregroundStyle(partial ? Color.orange : Color.green)
                            VStack(alignment:.leading,spacing:6) {
                                Text(s.headline?.hasPrefix("Stopped early") == true ? "Partial results" : warnings.isEmpty ? (s.agentProblem == nil ? "Scan complete" : s.agentProblem?.hasPrefix("You skipped") == true ? "Matches saved" : "Matches saved without a full review") : (onlyReview ? "Scan complete. The AI check didn’t finish" : "Some sources were unavailable")).font(.headline)
                                Text(s.headline ?? "Review the results below.").foregroundStyle(.secondary).textSelection(.enabled)
                                if !warnings.isEmpty {
                                    WideDisclosure("What happened?") { ProblemList(lines:warnings).padding(.top,6) }
                                }
                            }
                            Spacer()
                        }.padding(16).background(Color.primary.opacity(0.04),in:RoundedRectangle(cornerRadius:9))
                    } else if !warnings.isEmpty { ProblemList(lines:warnings) }
                    else if m.live.isDone { Text("Summary unavailable. Check History for the latest saved run.") }
                    else {
                        Label("Run a scan to check your selected job boards.",systemImage:"magnifyingglass").font(.headline)
                        Button("Review search preferences") { m.page = "settings" }.buttonStyle(InkLink())
                    }
                    if hasNewResults {
                        HStack {
                            Text("New scan matches available")
                            Button("Show new matches") { displayedRoles = latestRoles; hasNewResults = false }
                        }
                    }
                    if !matches.isEmpty {
                        if m.busy { Text("Saved results · " + (s?.date ?? today())).font(.caption).foregroundStyle(.secondary) }
                        CVLaunch(studio:m.kit.studio,kit:m.kit,roles:matches)
                        RoleResults(roles:matches,incomplete:partial,filter:m.todayFilter)
                    }
                    if let s, let ex = s.excluded, !ex.isEmpty { RuledOutSection(items: ex) }
                    if !closing.isEmpty || tracker.lastTask != nil { DueSoon(tasks:closing) { m.page = "applications" } }
                    if matches.isEmpty && s != nil && !m.busy {
                        HStack {
                            Button("Adjust search filters") { m.page = "settings" }
                            Button("Browse past scans") { m.page = "history" }
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(24)
            }.coordinateSpace(name:"scoutToday")
                .onPreferenceChange(TodayScrollOffset.self) { readingBelowHeader = $0 < -24 }
                .onAppear {
                    displayedRoles = latestRoles
                    if let anchor = m.todayFilter.anchor {
                        DispatchQueue.main.async { reader.scrollTo(anchor,anchor:.top) }
                    }
                }
                .onPreferenceChange(ScoutVisibleRoleRows.self) { rows in
                    if let first = rows.min(by:{$0.value < $1.value}) { m.todayFilter.anchor = first.key }
                }
                .onChange(of:latestRoles) { old, new in
                    let visible = Set((displayedRoles ?? old).map(\.key))
                    if !visible.isEmpty && new.contains(where:{!visible.contains($0.key)}) &&
                        (readingBelowHeader || !m.todayFilter.query.isEmpty) {
                        hasNewResults = true
                    } else {
                        displayedRoles = new
                        hasNewResults = false
                    }
                }
                .background(Color(nsColor:.textBackgroundColor))
            }
        }
    }
}

/// Today only shows the three things due soonest. Everything else, overdue included, is on the Applications page.
struct DueSoon: View {
    let tasks: [Deadline]
    var day = today()
    let showAll: () -> Void
    static func top(_ tasks: [Deadline], from day: String) -> [Deadline] {
        Array(tasks.filter { (daysUntil($0.due, from: day) ?? -1) >= 0 }.sorted { daysUntil($0.due, from: day)! < daysUntil($1.due, from: day)! }.prefix(3))
    }
    var body: some View {
        let next = Self.top(tasks, from: day), late = tasks.filter { (daysUntil($0.due, from: day) ?? 0) < 0 }
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Due soon").font(.title3.bold())
                Spacer()
                if tasks.count > next.count {
                    Button("See all \(tasks.count)" + (late.isEmpty ? "" : ", \(late.count) overdue")) {
                        TrackTab.shared.tab = (next.first ?? late.first)?.category ?? .application
                        showAll()
                    }.buttonStyle(InkLink())
                }
            }
            TaskUndo()
            if next.isEmpty && !late.isEmpty { Text("Nothing coming up.").foregroundStyle(.secondary) }
            ForEach(next) { task in
                Divider()
                DeadlineRow(d:task,day:day)
            }
        }
    }
}

struct HistoryPage: View {
    @ObservedObject var m: AppModel
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "History", subtitle: "\(m.history.count) saved runs", icon: "clock.arrow.circlepath")
            HStack(spacing: 0) {
                List(m.history) { r in
                    Button { m.selectedRun = r.date } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack { Text(r.date).font(.system(size: 12, weight: .semibold)); Spacer()
                                if r.errors > 0 { Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange) } }
                            HStack(spacing: 6) { Pill(text: "\(r.roles) roles", color: ink); Pill(text: "\(r.deadlines) deadlines", color: violet) }
                        }.padding(.vertical, 3).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .listRowBackground(m.selectedRun == r.date ? ink.opacity(0.13) : Color.clear)
                }.frame(width: 220)
                Divider()
                if let d = m.selectedRun, let s = RunStore.summary(for: d, m.config) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(s.headline ?? d).font(.system(size: 14, weight: .bold))
                            HStack {
                                Button("Open report") { m.showReport(d) }
                                Button("Show folder") { NSWorkspace.shared.open(URL(fileURLWithPath: RunStore.folder(for: d, m.config))) }
                            }
                            SummaryBody(s: s, errs: s.errors ?? []); RuledOutSection(items: s.excluded ?? [])
                        }.padding(16)
                    }
                } else {
                    Text(m.selectedRun == nil ? "Pick a run on the left." : "This run has no saved summary.")
                        .foregroundColor(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

struct AboutPage: View {
    @ObservedObject var m: AppModel
    var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev" }
    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            Text("Scout").font(.system(size: 24, weight: .bold))
            Text("Fresh job openings every morning, right in your menu bar.").foregroundColor(.secondary)
            Text("Version \(version)").font(.system(size: 11, design: .monospaced)).foregroundColor(.secondary)
            HStack {
                Button("Check for updates") { Updates.check(m: m, manual: true) }
                Button("Website") { openURL("https://usescout.pages.dev/") }
                Button("GitHub") { openURL("https://github.com/Joeal64/scout") }
                Button("Report a problem") { openURL("https://github.com/Joeal64/scout/issues/new/choose") }
            }
            Text("No account needed.\nFree and open source.")
                .font(.system(size: 11)).foregroundColor(.secondary).multilineTextAlignment(.center)
            Spacer()
        }.frame(maxWidth: .infinity)
    }
}

enum LoginItem {
    static var enabled: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) { try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
}

enum Updates {
    /// Checks GitHub for a newer release; a manual check opens the update window.
    static func check(m: AppModel, manual: Bool = false) {
        Updater.shared.check(manual: manual) { info in m.update = info.map { "v" + $0.version } }
    }
}

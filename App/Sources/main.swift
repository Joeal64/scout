// Scout: menu-bar app entry point. Owns the status item, windows, the daily
// schedule (first login / wake / unlock each day) and the summary / error popups.
import AppKit
import SwiftUI

final class Windows {
    var main: NSWindow?; var popup: NSWindow?
    func show<V: View>(_ view: V, title: String, keepMain: Bool = false, size: NSSize? = nil) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size ?? .zero),
                         styleMask: keepMain ? [.titled, .closable, .miniaturizable, .resizable] : [.titled, .closable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = !keepMain; w.titleVisibility = keepMain ? .visible : .hidden; w.title = title
        w.contentView = NSHostingView(rootView: view)
        if size == nil { w.setContentSize(w.contentView!.fittingSize) }
        w.isReleasedWhenClosed = false; w.center()
        NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil)
        return w
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let windows = Windows()
    let defaults = UserDefaults.standard
    var popupWasOpen = false

    func applicationDidFinishLaunching(_ n: Notification) {
        let bar = NSMenu()
        let application = NSMenu()
        let root = bar.addItem(withTitle:"Scout",action:nil,keyEquivalent:"")
        root.submenu = application
        application.addItem(withTitle:"Settings…",action:#selector(openSettings),keyEquivalent:",").target = self
        application.addItem(.separator())
        application.addItem(withTitle:"Hide Scout",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        application.addItem(withTitle:"Close Scout",action:#selector(hideToMenuBar),keyEquivalent:"q").target = self
        let edit = NSMenu(title:"Edit")
        bar.addItem(withTitle:"Edit",action:nil,keyEquivalent:"").submenu = edit
        for (title,action,key) in [("Undo","undo:","z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:title,action:Selector(action),keyEquivalent:key)
        }
        let window = NSMenu(title:"Window")
        bar.addItem(withTitle:"Window",action:nil,keyEquivalent:"").submenu = window
        window.addItem(withTitle:"Show Scout",action:#selector(openMain),keyEquivalent:"1").target = self
        window.addItem(withTitle:"Minimize",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        window.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        NSApp.mainMenu = bar
        NSApp.windowsMenu = window
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Scout", action: #selector(openMain), keyEquivalent: "o").target = self
        menu.addItem(withTitle: "Show today's summary", action: #selector(showSummary), keyEquivalent: "p").target = self
        menu.addItem(withTitle:"Pause scan",action:#selector(pauseScan),keyEquivalent:"").target = self
        menu.addItem(withTitle:"Stop scan",action:#selector(stopScan),keyEquivalent:"").target = self
        menu.addItem(withTitle: "Run today's scan", action: #selector(runNow), keyEquivalent: "r").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        updateItem = menu.addItem(withTitle: "Check for updates…", action: #selector(checkUpdates), keyEquivalent: "")
        updateItem?.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Scout", action: #selector(quitForReal), keyEquivalent: "")
        item.menu = menu

        // Scout lives in the menu bar. The Dock icon only shows while one of its windows is open.
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { n in
            if (n.object as? NSWindow)?.styleMask.contains(.titled) == true, NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        }
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { n in
            let closing = n.object as? NSWindow
            DispatchQueue.main.async {
                if !NSApp.windows.contains(where: { $0 !== closing && $0.isVisible && $0.styleMask.contains(.titled) }) { NSApp.setActivationPolicy(.accessory) }
            }
        }
        model.refresh(); render()
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            self.model.refresh(); self.render()
            self.updateItem?.title = self.model.update.map { "Install update \($0)…" } ?? "Check for updates…"
        }
        Updater.shared.present = { [weak self] in self?.showUpdate() }
        RoleDetailWindow.config = { [weak self] in self?.model.config ?? Config() }
        RoleDetailWindow.cv = { [weak self] in self?.model.kit.studio.text ?? "" }
        if ProcessInfo.processInfo.environment["SCOUT_UPDATE_API"] != nil && CommandLine.arguments.contains("--test-update-install") {
            Updater.shared.check(manual: false) { info in if info != nil { Updater.shared.install() } }
        }
        // Look for updates at launch, then once a day (also caught on wake or when you come back to Scout).
        autoCheckUpdates(force: true); Guides.refresh()
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in self.autoCheckUpdates(); Guides.refresh() }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in self.autoCheckUpdates() }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in self.autoCheckUpdates() }

        if model.store.isFirstRun && !CommandLine.arguments.contains("--no-onboarding") { showOnboarding() }
        let login = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if LaunchPolicy.showDashboard(firstRun:model.store.isFirstRun,login:login,arguments:CommandLine.arguments) {
            openMain()
        }
        if CommandLine.arguments.contains("--settings") { openSettings() }
        if CommandLine.arguments.contains("--main") { openMain() }
        if let i = CommandLine.arguments.firstIndex(of: "--page"), i + 1 < CommandLine.arguments.count {
            model.page = CommandLine.arguments[i + 1]; model.selectedRun = model.page == "history" ? today() : nil; openMain()
        }
        if CommandLine.arguments.contains("--summary") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.showSummary() } }
        if CommandLine.arguments.contains("--onboarding") { showOnboarding() }
        NotificationCenter.default.addObserver(forName: .scoutRunSetup, object: nil, queue: .main) { [weak self] _ in self?.showOnboarding() }
        if CommandLine.arguments.contains("--enable-login-item") { LoginItem.set(true) }

        // Daily run: at the chosen time, or if that has passed, shortly after launch, every 5 minutes, and on the first wake or unlock.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { self.autoStart() }
        Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in self.autoStart() }
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            if Config.Schedule.minutes(Date()) == self.model.config.schedule.minutes { self.autoStart() }
        }
        let later = { DispatchQueue.main.asyncAfter(deadline: .now() + 45) { self.autoStart() } }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in later() }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in later() }
    }

    func autoStart() {
        let c = model.config
        guard c.schedule.due(), !model.store.isFirstRun else { return }   // paused until setup is finished
        guard !RunStore.alreadyRan(today(), c) else { return }
        DispatchQueue.global().async {   // network check off the main thread
            let online = shell("/usr/bin/curl -s -o /dev/null -m 10 -w '%{http_code}' https://api.github.com") != "000"
            DispatchQueue.main.async { if online && !RunStore.alreadyRan(today(), c) { self.model.startRun() } }
        }
    }

    var paused: Bool { ["paused","pausing"].contains(model.live.stats.state) }
    @objc func pauseScan() { model.control(paused ? "resume" : "pause") }
    @objc func stopScan() { model.control("stop") }
    func render() {
        for entry in item.menu?.items ?? [] where entry.action == #selector(pauseScan) || entry.action == #selector(stopScan) {
            entry.isHidden = !model.busy || !model.canControl || model.live.stats.state == "stopping"
            if entry.action == #selector(pauseScan) { entry.title = paused ? "Resume scan" : "Pause scan" }
        }
        // A red "!" only when the scan itself failed. Some boards not loading is normal and shows on Today.
        let summary = RunStore.summary(for: today(), model.config)
        let failed = !model.errors.isEmpty && summary?.roles == nil
        if let action = item.menu?.items.first(where: { $0.action == #selector(runNow) }) {
            action.title = model.busy ? "View scan progress" : model.live.isDone ? "Run Again…" : "Run Scan"
        }
        // Once you've seen today's result (closed the summary or opened Scout), go back to the plain icon.
        let day = today()
        let popupOpen = windows.popup?.isVisible == true
        if model.busy { defaults.removeObject(forKey: "iconSeen") }
        else if model.live.isDone && ((popupWasOpen && !popupOpen) || (NSApp.isActive && windows.main?.isKeyWindow == true)) {
            defaults.set(day, forKey: "iconSeen")
        }
        popupWasOpen = popupOpen
        let seen = defaults.string(forKey: "iconSeen") == day
        item.button?.image = scoutMenuBarImage(model.live, failed: failed, seen: model.live.isDone && seen)
        item.button?.toolTip = failed ? "Scout: today's scan didn't finish. Open Scout to see what went wrong."
            : model.live.isDone && !model.errors.isEmpty ? "Scout: done. Some job boards couldn't be read today."
            : "Scout: " + (model.live.detail.isEmpty ? model.live.phase : model.live.detail) + (model.live.pace.map { ". " + Pace.words($0) } ?? "")
        popupsIfNeeded()
    }

    func popupsIfNeeded() {
        let c = model.config, day = today()
        guard !model.store.isFirstRun else { return }
        let tracker = Tracker.shared
        if model.live.isDone { tracker.collect(c) }
        if tracker.data.reminders && windows.popup?.isVisible != true && windows.main?.attachedSheet == nil {
            let due = tracker.tasks(c).filter { task in
                guard let days = daysUntil(task.due), (0...1).contains(days) else { return false }
                return !tracker.isDone(task) && !tracker.data.reminded.contains(day + task.id)
            }
            if !due.isEmpty && tracker.edit({ records in
                records.reminded = records.reminded.filter { $0.hasPrefix(day) }
                for d in due { records.reminded.insert(day + d.id) }
            }) {
                if c.notify.sound { NSSound(named:"Glass")?.play() }
                windows.popup = windows.show(VStack(alignment:.leading) {
                    Text("Due today or tomorrow").font(.headline)
                    ScrollView { ForEach(due) { DeadlineRow(d:$0) } }.frame(height:150)
                    Button("See all") { self.windows.popup?.close(); TrackTab.shared.tab = due.first?.category ?? .assessment; self.model.page = "applications"; self.openMain() }
                }.padding().frame(width:480),title:"Scout reminders")
                return
            }
        }
        guard windows.popup?.isVisible != true else { return }
        if c.sources.linkedin && c.sources.linkedin_counts && c.sources.linkedin_alert && model.live.isDone,
           let roles = RunStore.summary(for:day,c)?.roles {
            let notices = roles.filter { role in
                guard let link = role.linkedinUrl, let n = LinkedInInterest.current(role,tracker.data)?.exact else {return false}
                return n < 25 && !tracker.data.hidden.contains(role.key) && !tracker.data.reminded.contains(day+"-li-"+link)
            }
            if !notices.isEmpty && tracker.edit({ data in
                data.reminded = data.reminded.filter{$0.hasPrefix(day)}
                for r in notices {data.reminded.insert(day+"-li-"+(r.linkedinUrl ?? ""))}
            }) {
                windows.popup = windows.show(VStack(alignment:.leading) {
                    Text("Fewer than 25 applicants on LinkedIn").font(.headline)
                    ForEach(notices.prefix(4)) { role in Text((role.title ?? "")+" · "+(role.company ?? "")) }
                    Button("View matches"){self.windows.popup?.close();self.model.page = "today";self.openMain()}
                }.padding().frame(width:480),title:"Scout matches")
                return
            }
        }
        let key = model.errors.joined(separator: "|")
        // Error popup once per new set of problems, whether or not the run has finished.
        if c.notify.error_popup && !model.errors.isEmpty && defaults.string(forKey: "errShown-\(day)") != key && defaults.string(forKey: "summaryShown") != day {
            defaults.set(key, forKey: "errShown-\(day)")
            if c.notify.sound { NSSound(named: "Basso")?.play() }
            windows.popup?.close()
            windows.popup = windows.show(ErrorPopup(lines: model.errors, close: { self.windows.popup?.close() }), title: "Scout problem")
        }
        // Summary popup once the run is over, also when it failed without a summary.
        if c.notify.summary_popup && model.live.isDone && defaults.string(forKey: "summaryShown") != day
            && (RunStore.summary(for: day, c) != nil || !model.errors.isEmpty) {
            defaults.set(day, forKey: "summaryShown")
            if tracker.data.muteEmpty, let summary = RunStore.summary(for:day,c),
               (summary.roles ?? []).isEmpty, (summary.deadlines ?? []).isEmpty,
               (summary.errors ?? []).isEmpty, model.errors.isEmpty { return }
            if c.notify.sound { NSSound(named: "Glass")?.play() }
            showSummary()
        }
    }

    func showOnboarding() {
        let om = OnboardingModel(store: model.store)
        windows.popup = windows.show(OnboardingView(m: om, s: om.settings, finish: { run in
            self.windows.popup?.close()
            if run { self.model.startRun(); self.openMain() }
        }), title: "Welcome to Scout")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let popup = windows.popup, popup.isVisible, model.store.isFirstRun {
            popup.makeKeyAndOrderFront(nil)
        } else { openMain() }
        return false
    }
    @objc func openMain() {
        if !model.busy { defaults.set(today(), forKey: "iconSeen") }
        if let w = windows.main {
            NSApp.unhide(nil)
            if w.isMiniaturized { w.deminiaturize(nil) }
            NSApp.activate(ignoringOtherApps: true)
            w.makeKeyAndOrderFront(nil)
            return
        }
        windows.main = windows.show(DashboardView(m: model), title: "Scout", keepMain: true, size: NSSize(width: 980, height: 680))
    }
    @objc func openSettings() { model.page = "settings"; openMain() }
    /// Closes every Scout window and keeps it running in the menu bar, so the morning scan still happens.
    @objc func hideToMenuBar() {
        for w in NSApp.windows where w.isVisible && w.styleMask.contains(.titled) { w.close() }
        NSApp.setActivationPolicy(.accessory)
    }
    @objc func quitForReal() { Quit.allowed = true; NSApp.terminate(nil) }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if Quit.allowed { return .terminateNow }
        // Logging out, restarting and shutting down still quit Scout.
        if NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: kAEQuitReason) != nil { return .terminateNow }
        // ⌘Q or Quit in the Dock: keep running in the menu bar.
        hideToMenuBar()
        return .terminateCancel
    }
    @objc func runNow() {
        if model.store.isFirstRun { windows.popup?.makeKeyAndOrderFront(nil); return }
        model.page = "today"
        openMain()
        if !model.busy { model.manualScan() }
    }
    var updateItem: NSMenuItem?
    var lastUpdateCheck = Date.distantPast
    func autoCheckUpdates(force: Bool = false) {
        guard force || Date().timeIntervalSince(lastUpdateCheck) > 86400 else { return }
        lastUpdateCheck = Date()
        Updates.check(m: model)
    }
    @objc func checkUpdates() {
        if model.update != nil { Updater.shared.present?() } else { Updates.check(m: model, manual: true) }
    }
    var updateWindow: NSWindow?
    func showUpdate() {
        if let w = updateWindow, w.isVisible { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil); return }
        updateWindow = windows.show(UpdateView(close: { self.updateWindow?.close() }), title: "Software Update")
    }
    @objc func showSummary() {
        let c = model.config
        let reportDay = today()
        let s = RunStore.summary(for: reportDay, c) ?? Summary(date: reportDay, headline: model.errors.isEmpty ? "No summary yet for today" : "Today's run did not finish properly")
        windows.popup?.close()
        windows.popup = windows.show(SummaryPopup(s: s, extraErrors: model.errors,
            openReport: { self.windows.popup?.close(); self.model.showReport(reportDay); self.openMain() },
            openApp: { self.windows.popup?.close(); self.model.page = "today"; self.openMain() },
            close: { self.windows.popup?.close() }), title: "Scout summary")
    }
}

if let i = CommandLine.arguments.firstIndex(of: "--scan") {
    let args = CommandLine.arguments
    func arg(_ k: String) -> String? { args.firstIndex(of: k).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
    _ = i
    exit(ScanEngine.run(data: arg("--data") ?? Paths.support, date: arg("--date") ?? today()))
}

useMonochromeControls()

// Only one Scout at a time: if another copy is already running, bring it forward and quit.
// Test runs that set SCOUT_DATA are allowed alongside the real app.
if ProcessInfo.processInfo.environment["SCOUT_DATA"] == nil, let id = Bundle.main.bundleIdentifier {
    let me = ProcessInfo.processInfo.processIdentifier
    if let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { $0.processIdentifier != me }) {
        other.activate()
        exit(0)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()

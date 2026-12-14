// Scout: menu-bar app entry point. Owns the status item, windows, the daily
// schedule (first login / wake / unlock each day) and the summary / error popups.
import AppKit
import SwiftUI

final class Windows {
    var main: NSWindow?; var popup: NSWindow?
    func show<V: View>(_ view: V, title: String, keepMain: Bool = false, size: NSSize? = nil) -> NSWindow {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size ?? .zero),
                         styleMask: keepMain ? [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView] : [.titled, .closable, .fullSizeContentView],
                         backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.title = title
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

    func applicationDidFinishLaunching(_ n: Notification) {
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Scout", action: #selector(openMain), keyEquivalent: "o").target = self
        menu.addItem(withTitle: "Show today's summary", action: #selector(showSummary), keyEquivalent: "p").target = self
        menu.addItem(withTitle: "Run today's scan", action: #selector(runNow), keyEquivalent: "r").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Check for updates…", action: #selector(checkUpdates), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Scout", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu

        model.refresh(); render()
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in self.model.refresh(); self.render() }
        Updates.check(m: model)

        if model.store.isFirstRun && !CommandLine.arguments.contains("--no-onboarding") { showOnboarding() }
        if !model.store.isFirstRun && CommandLine.arguments.count == 1 &&
            NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue != keyAELaunchedAsLogInItem {
            openMain()
        }
        if CommandLine.arguments.contains("--settings") { openSettings() }
        if CommandLine.arguments.contains("--main") { openMain() }
        if let i = CommandLine.arguments.firstIndex(of: "--page"), i + 1 < CommandLine.arguments.count {
            model.page = CommandLine.arguments[i + 1]; model.selectedRun = model.page == "history" ? today() : nil; openMain()
        }
        if CommandLine.arguments.contains("--summary") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.showSummary() } }
        if CommandLine.arguments.contains("--onboarding") { showOnboarding() }
        if CommandLine.arguments.contains("--enable-login-item") { LoginItem.set(true) }

        // Daily run: shortly after launch, every 5 minutes, and on the first wake or unlock.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { self.autoStart() }
        Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in self.autoStart() }
        let later = { DispatchQueue.main.asyncAfter(deadline: .now() + 45) { self.autoStart() } }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in later() }
        DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in later() }
    }

    func autoStart() {
        let c = model.config
        guard c.schedule.enabled, !model.store.isFirstRun else { return }   // paused until setup is finished
        guard !RunStore.alreadyRan(today(), c) else { return }
        guard Calendar.current.component(.hour, from: Date()) >= c.schedule.earliest_hour else { return }
        DispatchQueue.global().async {   // network check off the main thread
            let online = shell("/usr/bin/curl -s -o /dev/null -m 10 -w '%{http_code}' https://api.github.com") != "000"
            DispatchQueue.main.async { if online && !RunStore.alreadyRan(today(), c) { self.model.startRun() } }
        }
    }

    func render() {
        let failed = !model.errors.isEmpty
        if let action = item.menu?.items.first(where: { $0.action == #selector(runNow) }) {
            action.title = model.busy ? "View scan progress" : model.live.isDone ? "Run Again…" : "Run Scan"
        }
        item.button?.image = scoutMenuBarImage(model.live, failed: failed)
        item.button?.toolTip = "Scout: " + (model.live.detail.isEmpty ? model.live.phase : model.live.detail)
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
                return !tracker.data.completed.contains(task.id) && !tracker.data.reminded.contains(day + task.id)
            }
            if !due.isEmpty && tracker.edit({ records in
                records.reminded = records.reminded.filter { $0.hasPrefix(day) }
                for d in due { records.reminded.insert(day + d.id) }
            }) {
                if c.notify.sound { NSSound(named:"Glass")?.play() }
                windows.popup = windows.show(VStack(alignment:.leading) {
                    Text("Due today or tomorrow").font(.headline)
                    ScrollView { ForEach(due) { DeadlineRow(d:$0) } }.frame(height:150)
                    Button("View assessments") { self.windows.popup?.close(); self.model.page = "assessments"; self.openMain() }
                }.padding().frame(width:480),title:"Scout reminders")
                return
            }
        }
        guard windows.popup?.isVisible != true else { return }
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
        if let w = windows.main { NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil); return }
        windows.main = windows.show(DashboardView(m: model), title: "Scout", keepMain: true, size: NSSize(width: 860, height: 640))
    }
    @objc func openSettings() { model.page = "settings"; openMain() }
    @objc func runNow() {
        if model.store.isFirstRun { windows.popup?.makeKeyAndOrderFront(nil); return }
        model.page = "today"
        openMain()
        if !model.busy { model.manualScan() }
    }
    @objc func checkUpdates() { Updates.check(m: model, manual: true) }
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

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()

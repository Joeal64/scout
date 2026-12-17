import Foundation

// Kept outside scan preferences. A workspace or imported profile cannot opt in.
enum UsageTotals {
    static let key = "shareUsageTotals"
    static var enabled:Bool {
        get { UserDefaults.standard.bool(forKey:key) }
        set { UserDefaults.standard.set(newValue,forKey:key) }
    }
    static func events(scan:Bool,day:String,defaults:UserDefaults) -> [String] {
        guard defaults.bool(forKey:key) else {return []}
        var names = [String]()
        let first = scan ? "first_scan" : "first_save"
        if !defaults.bool(forKey:"usage-"+first) {
            defaults.set(true,forKey:"usage-"+first)
            names.append(first)
        }
        if scan && defaults.string(forKey:"usage-day") != day {
            defaults.set(day,forKey:"usage-day")
            names.append("scan_day")
        }
        return names
    }
    static func record(scan:Bool) {
        guard enabled, ProcessInfo.processInfo.environment["SCOUT_DATA"] == nil else { return }
        for name in events(scan:scan,day:today(),defaults:.standard) {
            var req = URLRequest(url:URL(string:"https://usescout.pages.dev/count")!,timeoutInterval:5)
            req.httpMethod = "POST"
            req.httpShouldHandleCookies = false
            req.setValue("mac-"+name,forHTTPHeaderField:"X-Scout-Event")
            req.setValue("Scout",forHTTPHeaderField:"User-Agent")
            let session = URLSession(configuration:.ephemeral)
            session.dataTask(with:req).resume()
            session.finishTasksAndInvalidate()
        }
    }
}

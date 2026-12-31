// Settings model, file locations and the two scan modes.
//
// Built-in mode: the bundled Swift engine scans public job APIs and stores runs in
// ~/Library/Application Support/Scout. Workspace mode: an existing scanner folder
// with morning.sh / scan_progress.sh (e.g. a Claude Code + Codex setup) does the work.
import Foundation

struct Company: Codable, Hashable, Identifiable {
    var id: String { ats + ":" + board }
    var name = ""; var ats = "greenhouse"; var board = ""
    enum CodingKeys: String, CodingKey { case name, ats, board = "id" }
}

struct Config: Codable {
    struct Profile: Codable {
        var looking_for = ""; var level = "graduate"; var graduation = ""; var available_from = ""
        init() {}
        init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); let z = Profile()
            looking_for = (try? c.decodeIfPresent(String.self, forKey: .looking_for)) ?? z.looking_for; level = (try? c.decodeIfPresent(String.self, forKey: .level)) ?? z.level
            graduation = (try? c.decodeIfPresent(String.self, forKey: .graduation)) ?? z.graduation; available_from = (try? c.decodeIfPresent(String.self, forKey: .available_from)) ?? z.available_from }
    }
    struct Sources: Codable {
        var arbeitnow = true; var remotive = false; var companies: [Company] = []
        var generic_platforms_only = true; var gradireland = true
        var linkedin_counts = true, linkedin_alert = false, linkedin_sort = false
        var linkedin = false; var linkedin_location = "", linkedin_days = 2   // no location = your first one
        var packs: [String] = ["big-tech", "ai-companies", "fintech-banking"]   // ready-made company lists
        var simplify = false; var remoteok = false; var himalayas = false; var jobicy = false; var workingnomads = false
        var agent_sites: [String] = []          // sites the AI agent searches when it runs the scan
        init() {}
        // Missing keys fall back one by one, so a partial file never resets the whole section.
        init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); let z = Sources()
            func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
            arbeitnow = v(.arbeitnow, z.arbeitnow); remotive = v(.remotive, z.remotive); companies = v(.companies, z.companies)
            generic_platforms_only = v(.generic_platforms_only, z.generic_platforms_only); gradireland = v(.gradireland, z.gradireland)
            packs = v(.packs, z.packs); simplify = v(.simplify, false); remoteok = v(.remoteok, false); himalayas = v(.himalayas, false); jobicy = v(.jobicy, false); workingnomads = v(.workingnomads, false); agent_sites = v(.agent_sites, z.agent_sites); linkedin_counts = v(.linkedin_counts,true); linkedin_alert = v(.linkedin_alert,false); linkedin_sort = v(.linkedin_sort,false); linkedin = v(.linkedin, z.linkedin); linkedin_location = v(.linkedin_location, z.linkedin_location); linkedin_days = v(.linkedin_days, z.linkedin_days) }
    }
    struct Local: Codable { var enabled = false; var areas = ""; var radius_km = 20
        init() {}
        init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); let z = Local()
            enabled = (try? c.decodeIfPresent(Bool.self, forKey: .enabled)) ?? z.enabled; areas = (try? c.decodeIfPresent(String.self, forKey: .areas)) ?? z.areas
            radius_km = (try? c.decodeIfPresent(Int.self, forKey: .radius_km)) ?? z.radius_km } }
    struct Schedule: Codable { var enabled = true; var earliest_hour = 7; var earliest_minute = 0
        init() {}
        init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self)
            enabled = (try? c.decodeIfPresent(Bool.self, forKey: .enabled)) ?? true; earliest_hour = (try? c.decodeIfPresent(Int.self, forKey: .earliest_hour)) ?? 7
            earliest_minute = (try? c.decodeIfPresent(Int.self, forKey: .earliest_minute)) ?? 0 }
        /// Minutes after midnight when the daily scan starts.
        var minutes: Int { min(max(earliest_hour, 0), 23) * 60 + min(max(earliest_minute, 0), 59) }
        static func minutes(_ d: Date) -> Int { let t = Calendar.current.dateComponents([.hour, .minute], from: d); return t.hour! * 60 + t.minute! }
        /// The same time as a date, for the time picker.
        var time: Date {
            get { Calendar.current.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: minutes / 60, minute: minutes % 60))! }
            set { earliest_hour = Self.minutes(newValue) / 60; earliest_minute = Self.minutes(newValue) % 60 }
        }
        func due(_ now: Date = Date()) -> Bool { enabled && Self.minutes(now) >= minutes } }
    struct AI: Codable { var model = ""; var endpoint = ""
         var mode = "none"; var second_check = false; var quick_review = true   // who runs the scan: none (rules only), claude, codex; alternate is workspace-only
        init() {}
        init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self)
            model = (try? c.decodeIfPresent(String.self, forKey:.model)) ?? ""
            endpoint = (try? c.decodeIfPresent(String.self, forKey:.endpoint)) ?? ""
            mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? "none"; second_check = (try? c.decodeIfPresent(Bool.self, forKey: .second_check)) ?? false; quick_review = (try? c.decodeIfPresent(Bool.self, forKey: .quick_review)) ?? true } }
    struct Notify: Codable { var summary_popup = true; var error_popup = true; var sound = true
        init() {}
        init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self)
            summary_popup = (try? c.decodeIfPresent(Bool.self, forKey: .summary_popup)) ?? true; error_popup = (try? c.decodeIfPresent(Bool.self, forKey: .error_popup)) ?? true
            sound = (try? c.decodeIfPresent(Bool.self, forKey: .sound)) ?? true } }

    var version = 1
    var profile = Profile()
    var locations: [String] = []
    var exclude_locations: [String] = []
    var remote_ok = true
    var title_include = ["graduate", "junior", "entry", "new grad", "associate", "trainee", "early career"]
    var field_keywords: [String] = []
    var title_exclude = ["senior", "staff", "principal", "lead", "manager", "director", "head of"]
    var exclude_rules: [String] = ["roles that need 2+ years experience"]
    var max_years_experience = 2
    var posted_within_days = 0          // 0 = any time; otherwise 1, 7 or 30
    var big_firm_internships = false
    var sources = Sources()
    var hasScanSources: Bool {
        let s = sources
        return usesWorkspace || !s.packs.isEmpty || !s.companies.isEmpty ||
            [s.arbeitnow,s.remotive,s.gradireland,s.linkedin,s.simplify,s.remoteok,s.himalayas,s.jobicy,s.workingnomads].contains(true) ||
            (!s.agent_sites.isEmpty && ["claude","codex","alternate"].contains(ai.mode))
    }
    var local_part_time = Local()
    var schedule = Schedule()
    var ai = AI()
    var notify = Notify()
    var extra_instructions = ""
    var gmail_account = ""              // the Google account your job emails go to, so links open the right inbox
    var portfolio = ""                  // your own projects with links, used before suggesting new ones
    var role_types: [String] = []        // free-text role list for the AI review prompt
    var deadlines: [Deadline] = []       // your own assessments and closing dates, shown in the summary
    var workspace = ""   // empty = built-in engine

    // Tolerate older or partial files: every key falls back to its default.
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); let z = Config()
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        version = v(.version, z.version); profile = v(.profile, z.profile); locations = v(.locations, z.locations)
        exclude_locations = v(.exclude_locations, z.exclude_locations); remote_ok = v(.remote_ok, z.remote_ok)
        title_include = v(.title_include, z.title_include); field_keywords = v(.field_keywords, z.field_keywords)
        title_exclude = v(.title_exclude, z.title_exclude); exclude_rules = v(.exclude_rules, z.exclude_rules)
        max_years_experience = v(.max_years_experience, z.max_years_experience); posted_within_days = v(.posted_within_days, z.posted_within_days); big_firm_internships = v(.big_firm_internships, z.big_firm_internships)
        sources = v(.sources, z.sources); local_part_time = v(.local_part_time, z.local_part_time); schedule = v(.schedule, z.schedule)
        ai = v(.ai, z.ai); notify = v(.notify, z.notify); extra_instructions = v(.extra_instructions, z.extra_instructions); portfolio = v(.portfolio, z.portfolio); gmail_account = v(.gmail_account, z.gmail_account); workspace = v(.workspace, z.workspace)
        role_types = v(.role_types, z.role_types); deadlines = v(.deadlines, z.deadlines)
    }

    var usesWorkspace: Bool { !workspace.isEmpty && FileManager.default.fileExists(atPath: workspace + "/morning.sh") }
}

enum Paths {
    /// Data folder. SCOUT_DATA overrides it (used for tests and demo screenshots).
    /// Settings and history from the pre-release name ("Dawnroles") are moved across once.
    static let support: String = {
        if let env = ProcessInfo.processInfo.environment["SCOUT_DATA"] { return env }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let new = base.appendingPathComponent("Scout").path, old = base.appendingPathComponent("Dawnroles").path
        let fm = FileManager.default
        if !fm.fileExists(atPath: new) && fm.fileExists(atPath: old) { try? fm.moveItem(atPath: old, toPath: new) }
        return new
    }()
    static var config: String { support + "/config.json" }
    static var runs: String { support + "/runs" }
    static var engine: String { Bundle.main.resourcePath! + "/Engine/scout.py" }
    static var review: String { Bundle.main.resourcePath! + "/Engine/review.sh" }
}

final class ConfigStore: ObservableObject {
    @Published var config: Config
    var isFirstRun: Bool

    init() {
        try? FileManager.default.createDirectory(atPath: Paths.support, withIntermediateDirectories: true)
        if let d = FileManager.default.contents(atPath: Paths.config), var c = try? JSONDecoder().decode(Config.self, from: d) {
            // In workspace mode the workspace's scan_prefs.json is the source of truth (agents may edit it too).
            if c.usesWorkspace, let w = FileManager.default.contents(atPath: c.workspace + "/scan_prefs.json"),
               var wc = try? JSONDecoder().decode(Config.self, from: w), wc.version == 1 {
                wc.workspace = c.workspace; c = wc
            }
            config = c; isFirstRun = false
        } else { config = Config(); isFirstRun = true }
    }

    /// Saves the settings. In workspace mode it also writes them to the workspace's
    /// scan_prefs.json and runs its apply_prefs.py, which updates the agents' scan prompt.
    @discardableResult
    func save() -> String {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? e.encode(config) else { return "Could not encode settings" }
        do { try data.write(to: URL(fileURLWithPath: Paths.config), options: .atomic) } catch { return "Could not save: \(error.localizedDescription)" }
        isFirstRun = false
        if config.usesWorkspace {
            do { try data.write(to: URL(fileURLWithPath: config.workspace + "/scan_prefs.json"), options: .atomic) }
            catch { return "Saved here, but could not write to the workspace: \(error.localizedDescription)" }
            if FileManager.default.fileExists(atPath: config.workspace + "/apply_prefs.py") {
                let out = shell("/usr/bin/python3 apply_prefs.py", in: config.workspace)
                return out.contains("applied") ? "Saved ✓ scan prompt updated for your agents" : "Saved, but the workspace did not accept it: \(out)"
            }
        }
        return "Saved ✓"
    }
}

@discardableResult
func shell(_ cmd: String, in dir: String? = nil, wait: Bool = true) -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/bash")
    p.arguments = ["-lc", cmd]
    if let dir { p.currentDirectoryURL = URL(fileURLWithPath: dir) }
    let out = Pipe(); p.standardOutput = out; p.standardError = out
    do { try p.run() } catch { return "error: \(error)" }
    guard wait else { return "" }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
}

func today() -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date())
}


/// Ready-made company lists bundled with Scout (Engine/packs.json), each board checked live when the list was built.
struct CompanyPack: Codable, Identifiable { var id: String; var title: String; var companies: [Company] }
enum Packs {
    static let all: [CompanyPack] = {
        let path = (Bundle.main.resourcePath ?? "") + "/Engine/packs.json"
        struct File: Codable { var packs: [CompanyPack] }
        return FileManager.default.contents(atPath: path).flatMap { try? JSONDecoder().decode(File.self, from: $0).packs } ?? []
    }()
    /// Your own companies plus every company in the packs you ticked, without duplicates.
    static func companies(_ c: Config) -> [Company] {
        var seen = Set<String>(), out: [Company] = []
        for co in c.sources.companies + all.filter({ c.sources.packs.contains($0.id) }).flatMap(\.companies) where !co.board.isEmpty {
            if seen.insert(co.ats + ":" + co.board.lowercased()).inserted { out.append(co) }
        }
        return out
    }
}

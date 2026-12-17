// In-app updates: checks the latest release, shows what's new, and installs it in place.
//
// Install: download the release zip, check it against the published SHA-256, unzip it,
// confirm it is Scout with the expected version, then a small helper script swaps the app
// once Scout has quit and opens the new copy. Settings and history live in Application
// Support, so they are untouched. If the app folder can't be written, Scout opens the
// download page instead.
import SwiftUI
import CryptoKit

/// Set before a real quit (menu bar Quit, updates). Anything else just closes Scout to the menu bar.
enum Quit { static var allowed = false }

struct UpdateInfo {
    var version: String; var notes: String; var published: String
    var zipURL: URL?; var sumsURL: URL?; var pageURL: URL
}

final class Updater: ObservableObject {
    static let shared = Updater()
    enum State: Equatable { case idle, checking, upToDate, available, downloading, installing, failed(String) }
    @Published var state: State = .idle
    @Published var info: UpdateInfo?
    @Published var progress = 0.0
    var present: (() -> Void)?
    private var observation: NSKeyValueObservation?

    static var current: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }
    /// SCOUT_UPDATE_API lets tests point at a local release description (file:// URL).
    static let api = ProcessInfo.processInfo.environment["SCOUT_UPDATE_API"].flatMap(URL.init(string:))
        ?? URL(string: "https://api.github.com/repos/Joeal64/scout/releases/latest")!
    static let site = URL(string: "https://usescout.pages.dev/updates.html")!

    func check(manual: Bool, done: ((UpdateInfo?) -> Void)? = nil) {
        if manual { state = .checking }
        var req = URLRequest(url: Self.api, timeoutInterval: 20); req.setValue("Scout/\(Self.current)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { d, _, _ in
            let j = d.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            DispatchQueue.main.async {
                guard let j, let tag = j["tag_name"] as? String else {
                    if manual { self.state = .failed("Couldn't reach the update server. Check your connection and try again.") }
                    done?(nil); return
                }
                let version = tag.trimmingCharacters(in: CharacterSet(charactersIn: "v"))
                let assets = j["assets"] as? [[String: Any]] ?? []
                func asset(_ match: (String) -> Bool) -> URL? {
                    assets.first { match($0["name"] as? String ?? "") }.flatMap { URL(string: $0["browser_download_url"] as? String ?? "") }
                }
                let info = UpdateInfo(version: version, notes: j["body"] as? String ?? "", published: String((j["published_at"] as? String ?? "").prefix(10)),
                                      zipURL: asset { $0.hasPrefix("Scout-") && $0.hasSuffix(".zip") && !$0.contains("windows") },
                                      sumsURL: asset { $0.hasPrefix("SHA256SUMS") },
                                      pageURL: URL(string: j["html_url"] as? String ?? "") ?? Self.site)
                if version.compare(Self.current, options: .numeric) == .orderedDescending {
                    self.info = info; self.state = .available
                    if manual { self.present?() }
                    done?(info)
                } else {
                    self.info = nil
                    if manual { self.state = .upToDate; self.present?() } else { self.state = .idle }
                    done?(nil)
                }
            }
        }.resume()
    }

    func install() {
        guard let info, let zip = info.zipURL else { NSWorkspace.shared.open(info?.pageURL ?? Self.site); return }
        let appPath = Bundle.main.bundlePath
        guard FileManager.default.isWritableFile(atPath: (appPath as NSString).deletingLastPathComponent) else {
            state = .failed("Scout can't replace itself in this folder. Opening the download page instead.")
            NSWorkspace.shared.open(info.pageURL); return
        }
        state = .downloading; progress = 0
        let task = URLSession.shared.downloadTask(with: zip) { file, _, err in
            guard let file, err == nil else { return self.fail("Download failed: \(err?.localizedDescription ?? "no file").") }
            do {
                let work = FileManager.default.temporaryDirectory.appendingPathComponent("scout-update-\(UUID().uuidString)")
                try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
                let zipFile = work.appendingPathComponent("Scout.zip")
                try FileManager.default.moveItem(at: file, to: zipFile)
                try self.verify(zipFile, name: zip.lastPathComponent, sums: info.sumsURL)
                DispatchQueue.main.async { self.state = .installing }
                guard shell("/usr/bin/ditto -x -k '\(zipFile.path)' '\(work.path)/new'").isEmpty || FileManager.default.fileExists(atPath: work.path + "/new/Scout.app") else {
                    return self.fail("Couldn't unpack the update.")
                }
                let newApp = work.appendingPathComponent("new/Scout.app")
                let plist = NSDictionary(contentsOf: newApp.appendingPathComponent("Contents/Info.plist"))
                guard plist?["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
                      plist?["CFBundleShortVersionString"] as? String == info.version else {
                    return self.fail("The downloaded file isn't the expected Scout \(info.version), so it wasn't installed.")
                }
                try self.swapAndRelaunch(newApp: newApp.path, target: appPath, work: work.path)
            } catch { self.fail(error.localizedDescription) }
        }
        observation = task.progress.observe(\.fractionCompleted) { p, _ in DispatchQueue.main.async { self.progress = p.fractionCompleted } }
        task.resume()
    }

    /// Checks the download against the SHA-256 published with the release.
    private func verify(_ file: URL, name: String, sums: URL?) throws {
        guard let sums, let text = try? String(contentsOf: sums, encoding: .utf8) else {
            throw NSError(domain: "Scout", code: 1, userInfo: [NSLocalizedDescriptionKey: "The release has no checksum file, so the update wasn't installed."])
        }
        let expected = text.split(separator: "\n").first { $0.hasSuffix(name) }.map { String($0.split(separator: " ")[0]).lowercased() }
        let actual = SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
        guard let expected, expected == actual else {
            throw NSError(domain: "Scout", code: 2, userInfo: [NSLocalizedDescriptionKey: "The download didn't match its published checksum, so it wasn't installed."])
        }
    }

    /// Hands over to a helper that waits for Scout to quit, swaps the app and reopens it.
    private func swapAndRelaunch(newApp: String, target: String, work: String) throws {
        let script = """
        #!/bin/bash
        while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.3; done
        old="\(target).previous"
        rm -rf "$old"
        if mv "\(target)" "$old" && mv "\(newApp)" "\(target)"; then rm -rf "$old"; else rm -rf "\(target)"; mv "$old" "\(target)"; fi
        xattr -dr com.apple.quarantine "\(target)" 2>/dev/null
        touch "\(target)"
        /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "\(target)" 2>/dev/null
        open "\(target)"
        rm -rf "\(work)"
        """
        let path = work + "/swap.sh"
        try script.write(toFile: path, atomically: true, encoding: .utf8)
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = [path]
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        try p.run()
        DispatchQueue.main.async { Quit.allowed = true; NSApp.terminate(nil) }
    }

    private func fail(_ message: String) { DispatchQueue.main.async { self.state = .failed(message) } }
}

/// The update window: version, release notes and an install button.
struct UpdateView: View {
    @ObservedObject var u = Updater.shared
    let close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.title2.bold())
                    Text(subtitle).foregroundStyle(.secondary)
                }
                Spacer()
            }.padding(20)
            Divider()
            if let info = u.info {
                ScrollView {
                    Text(notes(info.notes)).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled).padding(20)
                }.frame(minHeight: 220).background(Color(nsColor: .textBackgroundColor))
                Divider()
            }
            VStack(alignment: .leading, spacing: 10) {
                switch u.state {
                case .downloading: ProgressView(value: u.progress) { Text("Downloading… \(Int(u.progress * 100))%").font(.callout) }
                case .installing: ProgressView { Text("Installing. Scout will reopen in a moment.").font(.callout) }
                case .failed(let m): Label(m, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                default: EmptyView()
                }
                HStack {
                    Button("What's new on the website") { NSWorkspace.shared.open(Updater.site) }.buttonStyle(InkLink())
                    Spacer()
                    if u.info != nil {
                        Button("Later", action: close).keyboardShortcut(.cancelAction)
                        Button("Install and Relaunch") { u.install() }.keyboardShortcut(.defaultAction).buttonStyle(InkButton())
                            .disabled(u.state == .downloading || u.state == .installing)
                    } else {
                        Button("OK", action: close).keyboardShortcut(.defaultAction)
                    }
                }
                Text("Your settings and history are kept.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        }.frame(width: 520)
    }
    var title: String {
        if let i = u.info { return "Scout \(i.version) is available" }
        switch u.state { case .checking: return "Checking for updates…"; case .failed: return "Couldn't check for updates"; default: return "You're up to date" }
    }
    var subtitle: String {
        if let i = u.info { return "You have \(Updater.current)" + (i.published.isEmpty ? "" : " · released \(i.published)") }
        return "Scout \(Updater.current) is the latest version."
    }
    func notes(_ md: String) -> AttributedString {
        let cleaned = md.replacingOccurrences(of: "### ", with: "").replacingOccurrences(of: "## ", with: "")
        return (try? AttributedString(markdown: cleaned, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(cleaned)
    }
}

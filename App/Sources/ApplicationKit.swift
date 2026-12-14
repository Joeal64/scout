import SwiftUI
import UniformTypeIdentifiers

struct ExtensionSetup: View {
    @StateObject private var feedback = KitFeedback()
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Scout for Chrome and Edge", systemImage: "safari").font(.headline)
            Text("Preview and fill empty contact fields on supported Greenhouse, Lever and Ashby pages. You choose the fields and submit the application yourself.")
            Text("1. Move Scout to Applications first. Reveal the bundled extension and leave Finder open.")
            Button("Show extension folder") {
                guard let folder = Bundle.main.resourceURL?.appendingPathComponent("ScoutExtension"),
                      FileManager.default.fileExists(atPath: folder.appendingPathComponent("manifest.json").path) else {
                    feedback.message = "Extension missing. Install a Scout build that includes the extension."
                    return
                }
                do {
                    let copy = URL(fileURLWithPath: Paths.support).appendingPathComponent("ScoutExtension")
                    try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
                    for file in ["manifest.json", "fields.js", "popup.html", "popup.js"] {
                        try Data(contentsOf: folder.appendingPathComponent(file)).write(to: copy.appendingPathComponent(file), options: .atomic)
                    }
                    NSWorkspace.shared.activateFileViewerSelecting([copy])
                } catch { feedback.message = "Scout couldn’t prepare the extension folder. Check available disk space and try again." }
            }
            if !feedback.message.isEmpty { Text(feedback.message) }
            Text("2. Open chrome://extensions or edge://extensions in your browser. Turn on Developer mode and choose Load unpacked.").textSelection(.enabled)
            Text("3. Drag the ScoutExtension folder from Finder into the folder picker, select it and pin Scout from the Extensions menu.")
            Text("This optional preview uses developer mode. Skip it to copy individual details manually. You can return here from Application Kit.").foregroundStyle(.secondary)
        }.fixedSize(horizontal: false, vertical: true)
    }
}
final class KitFeedback: ObservableObject { @Published var message = "" }

enum KitProfile {
    static let fields = [("first","First name"),("last","Last name"),("name","Full name"),("email","Email"),("phone","Phone"),("linkedin","LinkedIn"),("github","GitHub"),("portfolio","Portfolio")]
    static func extract(_ text: String) -> [String:String] {
        let patterns = [
            "email": #"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}"#,
            "phone": #"(?<!\d)\+?\d[\d ()-]{7,20}\d(?!\d)"#,
            "linkedin": #"(?:https?://)?(?:www\.)?linkedin\.com/in/[a-z0-9_%-]+"#,
            "github": #"(?:https?://)?(?:www\.)?github\.com/[a-z0-9-]+"#
        ]
        var result = [String:String]()
        for (k,pattern) in patterns {
            if let range = text.range(of: pattern, options: [.regularExpression,.caseInsensitive]) {
                var value = String(text[range])
                if k == "phone" && !(9...15).contains(value.filter(\.isNumber).count) { continue }
                if ["linkedin","github"].contains(k) && !value.lowercased().hasPrefix("http") { value = "https://" + value }
                result[k] = value
            }
        }
        return result
    }
    static func payload(_ fields: [String:String]) throws -> String {
        var safe = [String:String]()
        for (key,_) in Self.fields {
            if let v = fields[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty { safe[key] = v }
        }
        if safe["name"] == nil, let first = safe["first"], let last = safe["last"] { safe["name"] = first + " " + last }
        let bytes = try JSONSerialization.data(withJSONObject: ["scout":1,"fields":safe])
        return String(decoding: bytes, as: UTF8.self)
    }
}
final class KitModel: ObservableObject {
    @Published var values = [String:String]()
    @Published var status = ""
    func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        guard board.setString(text, forType: .string) else { status = "Couldn’t copy. Try again."; return }
        let token = board.changeCount
        status = "Copied. Paste within two minutes."
        DispatchQueue.main.asyncAfter(deadline: .now()+120) {
            if board.changeCount == token { board.clearContents() }
        }
    }
    @MainActor func load() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf,.plainText,UTType(filenameExtension:"docx")!]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let found = KitProfile.extract(try CVImport.read(url))
            var count = 0
            for (key,value) in found where values[key,default:""].isEmpty { values[key] = value; count += 1 }
            status = count == 0 ? "No new details detected. Enter them below." : "Filled \(count) empty fields. Check each value before copying."
        } catch { status = "Couldn’t read this CV. Use a text-based PDF, DOCX or TXT under 10 MB." }
    }
}

struct ApplicationKit: View {
    @ObservedObject var kit: KitModel
    var body: some View {
        VStack(spacing: 0) {
            Header(title:"Application Kit", subtitle:"Review your contact details before filling a form", icon:"person.text.rectangle")
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    DisclosureGroup("Set up the browser extension") { ExtensionSetup().padding(.vertical,8) }
                    Text("Import email, phone and profile links locally or enter them below. Details stay in memory until you clear them or quit Scout.")
                    HStack {
                        Button("Import CV…") { kit.load() }
                        Button("Clear fields") { kit.values = [:]; kit.status = "" }
                    }
                    ForEach(KitProfile.fields.indices,id:\.self) { i in
                        let field = KitProfile.fields[i]
                        HStack {
                            Text(field.1).frame(width:95, alignment:.leading)
                            TextField(field.1,text:Binding(get:{kit.values[field.0] ?? ""},set:{ kit.values[field.0] = $0; kit.status = "" }))
                            Button("Copy") { kit.copy(kit.values[field.0] ?? "") }.disabled(kit.values[field.0,default:""].isEmpty)
                        }
                    }
                    Text("Copy the profile, open Scout in your browser and paste it to preview. Clipboard managers and synced devices may retain copies.").foregroundStyle(.secondary)
                    Button("Copy profile for extension") {
                        if let profile = try? KitProfile.payload(kit.values) { kit.copy(profile) }
                    }.disabled(!kit.values.values.contains { !$0.isEmpty }).buttonStyle(.borderedProminent)
                    Text(kit.status)
                }.padding(20)
            }
        }
    }
}

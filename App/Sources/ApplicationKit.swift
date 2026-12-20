import SwiftUI
import UniformTypeIdentifiers

struct ExtensionSetup: View {
    @StateObject private var feedback = KitFeedback()
    static var browsers: [(id: String, name: String, page: String)] {
        [("com.google.Chrome", "Chrome", "chrome://extensions"), ("com.microsoft.edgemac", "Edge", "edge://extensions")]
            .filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.0) != nil }
    }
    func open(_ b: (id: String, name: String, page: String)) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: b.id), let page = URL(string: b.page) else { return }
        NSWorkspace.shared.open([page], withApplicationAt: app, configuration: .init()) { _, error in
            if error != nil { DispatchQueue.main.async { feedback.message = "Couldn’t open it. Type \(b.page) in \(b.name)’s address bar." } }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Scout for Chrome and Edge", systemImage: "safari").font(.headline)
            Text("Fills empty contact fields on Greenhouse, Lever and Ashby forms. You check them and submit it yourself.")
            Text("1. Show the extension folder and leave Finder open.")
            Button("Show extension folder") {
                guard let folder = Bundle.main.resourceURL?.appendingPathComponent("ScoutExtension"),
                      FileManager.default.fileExists(atPath: folder.appendingPathComponent("manifest.json").path) else {
                    feedback.message = "Extension missing. Install a Scout build that includes the extension."
                    return
                }
                do {
                    let copy = URL(fileURLWithPath: Paths.support).appendingPathComponent("ScoutExtension")
                    try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
                    for file in ["manifest.json", "fields.js", "popup.html", "popup.js", "icon128.png"] {
                        try Data(contentsOf: folder.appendingPathComponent(file)).write(to: copy.appendingPathComponent(file), options: .atomic)
                    }
                    NSWorkspace.shared.activateFileViewerSelecting([copy])
                } catch { feedback.message = "Scout couldn’t prepare the extension folder. Check available disk space and try again." }
            }
            if !feedback.message.isEmpty { Text(feedback.message) }
            Text("2. Open your browser's extensions page, turn on Developer mode and choose Load unpacked.")
            HStack {
                ForEach(Self.browsers, id: \.id) { b in
                    Button("Open \(b.name) extensions") { open(b) }
                }
            }
            Text("3. Drag the ScoutExtension folder from Finder into the window that opens, choose it, then pin Scout from the Extensions menu.")
        }.fixedSize(horizontal: false, vertical: true)
    }
}
final class KitFeedback: ObservableObject { @Published var message = "" }

enum KitProfile {
    static let fields = [("first","First name"),("last","Last name"),("name","Full name"),("email","Email"),("phone","Phone"),
                         ("address","Address"),("city","City / town"),("postcode","Postcode"),("country","Country"),
                         ("linkedin","LinkedIn"),("github","GitHub"),("portfolio","Portfolio"),("website","Website"),
                         ("university","University"),("degree","Degree"),("graduation","Graduation date"),
                         ("right_to_work","Right to work"),("notice","Notice period / start date")]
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
        // Address: the location part of the contact line near the top, e.g. "Leeds, United Kingdom | +44 …".
        let top = text.components(separatedBy: .newlines).prefix(8).map { $0.trimmingCharacters(in: .whitespaces) }
        let countries = ["Ireland","United Kingdom","UK","Northern Ireland","Germany","France","Netherlands","Spain","Italy","Poland","Portugal","Belgium","Sweden","Denmark","Norway","Finland","Switzerland","Austria","United States","USA","Canada","India"]
        if let line = top.first(where: { l in countries.contains { l.contains($0) } }) {
            let place = line.components(separatedBy: CharacterSet(charactersIn: "|•·")).map { $0.trimmingCharacters(in: .whitespaces) }
                .first { p in countries.contains { p.contains($0) } && !p.contains("@") } ?? ""
            let parts = place.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count >= 2 {
                result["address"] = place
                result["country"] = parts.last
                result["city"] = parts[parts.count - 2]
            }
        }
        // Postcodes: UK, Canada, Ireland, then US ("Austin, TX 78701").
        for (pattern, group) in [(#"\b[A-Z]{1,2}\d[A-Z\d]? ?\d[A-Z]{2}\b"#, 0), (#"\b[A-Z]\d[A-Z] \d[A-Z]\d\b"#, 0), (#"\b[A-Z]\d{2} ?[A-Z0-9]{4}\b"#, 0), (#"\b[A-Z]{2} (\d{5})\b"#, 1)] {
            if let re = try? NSRegularExpression(pattern: pattern), let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let r = Range(m.range(at: group), in: text) { result["postcode"] = String(text[r]); break }
        }
        let lines = text.components(separatedBy: .newlines)
        if let uni = lines.first(where: { $0.range(of: #"(University|College|Institute of Technology|Technological University|School of)"#, options: .regularExpression) != nil }) {
            let u = uni.components(separatedBy: CharacterSet(charactersIn: "|–—")).map { $0.trimmingCharacters(in: .whitespaces) }
                .first { $0.range(of: #"(University|College|Institute|School of)"#, options: .regularExpression) != nil } ?? uni
            result["university"] = String(u.prefix(80)).trimmingCharacters(in: .whitespaces)
        }
        if let r = text.range(of: #"\b(BSc|BA|BEng|BE|MEng|MSc|MA|BBS|Bachelor|Master)[^\n|,]{0,60}"#, options: .regularExpression) {
            result["degree"] = String(text[r]).trimmingCharacters(in: .whitespaces)
        }
        if let r = text.range(of: #"(?:Expected\s+)?graduat\w*\s*(?:date)?:?\s*((?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\.?\s+20\d\d|20\d\d)"#, options: [.regularExpression, .caseInsensitive]) {
            let m = String(text[r]); if let y = m.range(of: #"((?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\.?\s+)?20\d\d"#, options: [.regularExpression, .caseInsensitive]) { result["graduation"] = String(m[y]) }
        }
        if let name = name(in: text) {
            result["name"] = name
            let parts = name.split(separator: " ").map(String.init)
            result["first"] = parts.first
            if parts.count > 1 { result["last"] = parts.dropFirst().joined(separator: " ") }
        }
        return result
    }
    /// The candidate's name is almost always the first short line of a CV: 2 to 4 words of letters.
    /// Headings are skipped, and ALL-CAPS names are turned into normal capitals.
    static func name(in text: String) -> String? {
        let skip: Set<String> = ["curriculum vitae", "resume", "résumé", "cv", "profile", "summary", "contact", "personal details", "about me"]
        for raw in text.components(separatedBy: .newlines).prefix(12) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "|•·-–—"))
                .trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !skip.contains(line.lowercased()) else { continue }
            let words = line.split(separator: " ")
            guard (2...4).contains(words.count), line.count <= 40,
                  line.range(of: #"^[\p{L}][\p{L}'’.-]*(?: [\p{L}][\p{L}'’.-]*){1,3}$"#, options: .regularExpression) != nil else { break }
            let isCaps = line == line.uppercased()
            return words.map { w -> String in
                let s = String(w)
                return isCaps || s == s.lowercased() ? s.lowercased().capitalized : s
            }.joined(separator: " ")
        }
        return nil
    }
    static func payload(_ fields: [String:String]) throws -> String {
        var safe = [String:String]()
        for (key,_) in Self.fields {
            if let v = fields[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty { safe[key] = v }
        }
        if safe["name"] == nil, let first = safe["first"], let last = safe["last"] { safe["name"] = first + " " + last }
        for (key, v) in fields where key.hasPrefix("custom:") {
            let value = v.trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty && key.count > 7 && key.count <= 70 { safe[key] = value }
        }
        let bytes = try JSONSerialization.data(withJSONObject: ["scout":1,"fields":safe])
        return String(decoding: bytes, as: UTF8.self)
    }
}
final class KitModel: ObservableObject {
    let studio = CVStudioModel()
    @Published var values = [String:String]()
    @Published var customLabels: [String] = []     // your own fields, e.g. "Student number"
    @Published var newLabel = ""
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
    @discardableResult @MainActor func load() -> Bool {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf,.plainText,UTType(filenameExtension:"docx")!]
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        do {
            let cv = try CVImport.read(url)
            studio.replace(cv,source:url)
            let found = KitProfile.extract(cv)
            var count = 0
            for (key,value) in found where values[key,default:""].isEmpty { values[key] = value; count += 1 }
            let read = CVDigest.of(cv).found
            status = [read.isEmpty ? "" : "Read \(read).", count == 0 ? "No new contact details found." : "Filled \(count) empty fields. Check each value before copying."].filter { !$0.isEmpty }.joined(separator: " ")
            return true
        } catch { status = "Couldn’t read this CV. Use a text-based PDF, DOCX or TXT under 10 MB."; return false }
    }
}

/// What Scout took from the CV, so anything it missed can be put right.
struct CVReadView: View {
    @ObservedObject var studio: CVStudioModel
    var body: some View {
        let d = CVDigest.of(studio.text)
        VStack(alignment: .leading, spacing: 10) {
            if !studio.text.isEmpty { Text("What Scout read from your CV").font(.headline) }
            if d.isEmpty, !studio.text.isEmpty { Text("Scout couldn't find your experience. Put a heading like Experience or Projects above each part in the text below.").foregroundStyle(.secondary) }
            ForEach(Array(zip(["experience", "projects", "education"], ["Experience", "Projects", "Education"])), id: \.0) { kind, label in
                let list = d.entries.filter { $0.kind == kind }
                if !list.isEmpty {
                    WideDisclosure("\(label) · \(list.count)") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(list.indices, id: \.self) { i in
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(alignment: .firstTextBaseline) {
                                        Text(list[i].title.isEmpty ? "Untitled" : list[i].title).fontWeight(.semibold)
                                        Spacer()
                                        Text(list[i].dates).font(.caption).foregroundStyle(.secondary)
                                    }
                                    if !list[i].detail.isEmpty { Text(list[i].detail).font(.callout).foregroundStyle(.secondary) }
                                    ForEach(list[i].points.indices, id: \.self) { n in Text("• " + list[i].points[n]).font(.callout) }
                                }.fixedSize(horizontal: false, vertical: true)
                            }
                        }.textSelection(.enabled).padding(.vertical, 6)
                    }
                }
            }
            if !d.skills.isEmpty { WideDisclosure("Skills · \(d.skills.count)") { Text(d.skills.joined(separator: ", ")).font(.callout).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.vertical, 6) } }
            WideDisclosure(studio.text.isEmpty ? "Paste your CV instead" : "Edit the text") {
                TextEditor(text: Binding(get: { studio.text }, set: { studio.replace($0, source: studio.source) })).font(.callout).frame(height: 220).border(Color.secondary.opacity(0.3)).accessibilityLabel("CV text")
            }
        }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
    }
}

struct ApplicationKit: View {
    @ObservedObject var kit: KitModel
    var roles:[Role] = []
    func addField() {
        let label = kit.newLabel.trimmingCharacters(in: .whitespaces)
        guard !label.isEmpty, label.count <= 60, !kit.customLabels.contains(label) else { return }
        kit.customLabels.append(label); kit.newLabel = ""
    }
    var body: some View {
        VStack(spacing: 0) {
            Header(title:"Application Kit", subtitle:"Review your contact details before filling a form", icon:"person.text.rectangle")
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    WideDisclosure("Install the browser extension") { ExtensionSetup().padding(.vertical,8) }
                    Text("Import your details from your CV or type them in. They're cleared when you quit Scout.")
                    HStack {
                        Button("Import CV…") { kit.load() }
                        CVLaunch(studio:kit.studio,kit:kit,roles:roles)
                        Button("Clear CV and fields") { kit.values = [:]; kit.status = ""; kit.studio.replace("",source:nil) }
                    }
                    CVReadView(studio:kit.studio)
                    ForEach(KitProfile.fields.indices,id:\.self) { i in
                        let field = KitProfile.fields[i]
                        HStack {
                            Text(field.1).frame(width:95, alignment:.leading)
                            TextField(field.1,text:Binding(get:{kit.values[field.0] ?? ""},set:{ kit.values[field.0] = $0; kit.status = "" }))
                            Button("Copy") { kit.copy(kit.values[field.0] ?? "") }.disabled(kit.values[field.0,default:""].isEmpty)
                        }
                    }
                    Divider()
                    Text("Your own fields").font(.headline)
                    ForEach(kit.customLabels, id: \.self) { label in
                        HStack {
                            Text(label).frame(width:95, alignment:.leading).lineLimit(2)
                            TextField(label, text: Binding(get: { kit.values["custom:" + label] ?? "" }, set: { kit.values["custom:" + label] = $0; kit.status = "" }))
                            Button("Copy") { kit.copy(kit.values["custom:" + label] ?? "") }.disabled(kit.values["custom:" + label, default: ""].isEmpty)
                            Button { kit.customLabels.removeAll { $0 == label }; kit.values["custom:" + label] = nil } label: { Image(systemName: "minus.circle") }.buttonStyle(.borderless)
                        }
                    }
                    HStack {
                        TextField("Add a field, e.g. Student number or Date of birth", text: $kit.newLabel).onSubmit(addField)
                        Button("Add field", action: addField).disabled(kit.newLabel.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    Text("Filled in when a form has a field with the same name.").font(.caption).foregroundStyle(.secondary)
                    Text("Copy your details, open the Scout extension in your browser and paste them in.").foregroundStyle(.secondary)
                    Button("Copy profile for extension") {
                        if let profile = try? KitProfile.payload(kit.values) { kit.copy(profile) }
                    }.disabled(!kit.values.values.contains { !$0.isEmpty }).buttonStyle(InkButton())
                    Text(kit.status)
                }.padding(.horizontal,24).padding(.vertical,20)
            }
        }
    }
}

import SwiftUI
import UniformTypeIdentifiers

final class CVStudioModel:ObservableObject {
    @Published var text = ""
    @Published var results = [CVFit]()
    @Published var drafts = [String:String]()
    @Published var selected = ""
    @Published var school = "TU Dublin"
    @Published var message = ""
    @Published var presented = false
    @Published var ranking = false
    @Published var count = 0
    var source:URL?
    private var revision = UUID()
    func replace(_ cv:String,source:URL?) {
        revision = UUID()
        text = cv; self.source = source
        drafts = [:]; results = []; selected = ""; message = ""; count = 0; ranking = false
    }
    func shortlist(_ roles:[Role]) {
        guard !text.isEmpty else { return }
        let id = UUID(), cv = text
        revision = id; ranking = true; count = roles.count; message = ""
        DispatchQueue.global(qos:.userInitiated).async {
            let ranked = Array(CVTailor.rank(roles,cv:cv).prefix(10))
            let generated = Dictionary(uniqueKeysWithValues:ranked.map { ($0.id,CVTailor.draft(cv,for:$0)) })
            DispatchQueue.main.async {
                guard self.revision == id else { return }
                self.results = ranked
                self.drafts.merge(generated) { existing,_ in existing }
                self.selected = ranked.first?.id ?? ""
                self.ranking = false
            }
        }
    }
    @MainActor func export(_ fit:CVFit,tex:Bool) {
        guard let draft = drafts[fit.id], !draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [tex ? (UTType(filenameExtension:"tex") ?? .plainText) : .pdf]
        let label = [fit.role.company,fit.role.title].compactMap{$0}.joined(separator:" - ").components(separatedBy:CharacterSet(charactersIn:"/:")).joined(separator:"-")
        panel.nameFieldStringValue = "CV - " + String(label.prefix(100)) + (tex ? ".tex" : ".pdf")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let source, source.resolvingSymlinksInPath().path.lowercased() == url.resolvingSymlinksInPath().path.lowercased() {
            message = "Choose a new file to keep your original CV."; return
        }
        do {
            let data = tex ? Data(CVExport.latex(draft).utf8) : try CVExport.pdf(draft)
            try data.write(to:url,options:.atomic)
            message = "Saved " + url.lastPathComponent
        } catch { message = "Couldn’t save this file. Try another folder." }
    }
}

struct CVLaunch:View {
    @ObservedObject var studio:CVStudioModel
    @ObservedObject var kit:KitModel
    let roles:[Role]
    @ObservedObject var tracker = Tracker.shared
    var eligible:[Role] {
        roles.filter { r in
            !tracker.data.hidden.contains(r.key) && (tracker.data.entries[r.key].map { $0.stage == .saved } ?? true)
        }
    }
    var body:some View {
        Button {
            studio.presented = true
            studio.shortlist(eligible)
        } label: { Label("Tailor CV",systemImage:"doc.text.magnifyingglass") }
        .sheet(isPresented:$studio.presented) { CVStudio(studio:studio,kit:kit,roles:eligible) }
    }
}

struct CVStudio:View {
    @ObservedObject var studio:CVStudioModel
    @ObservedObject var kit:KitModel
    let roles:[Role]
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Tailor your CV").font(.title2.bold())
                Spacer()
                Button(studio.text.isEmpty ? "Import CV…" : "Replace CV…") {
                    if kit.load() { studio.shortlist(roles) }
                }
                Button("Done") { studio.presented = false }.keyboardShortcut(.cancelAction)
            }
            Text("Ranked on this Mac. Drafts stay in memory until you clear or replace your CV, or quit Scout.").font(.callout).foregroundStyle(.secondary)
            Divider()
            if studio.ranking {
                Spacer()
                ProgressView("Comparing \(studio.count) roles…").frame(maxWidth:.infinity)
                Spacer()
            } else if studio.results.isEmpty {
                Spacer()
                VStack(spacing:10) {
                    Image(systemName:"doc.text.magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                    Text(studio.text.isEmpty ? "Choose a PDF, DOCX or text CV" : roles.isEmpty ? "No open roles to compare" : "No shared terms found").font(.headline)
                    Text(studio.text.isEmpty ? "Scout will compare your CV with \(roles.count) roles and prepare up to ten drafts." : "Try another scan or check the text in your CV. Hidden and already applied roles are skipped.")
                    if !kit.status.isEmpty { Text(kit.status).foregroundStyle(.secondary) }
                }.frame(maxWidth:.infinity).multilineTextAlignment(.center)
                Spacer()
            } else {
                HStack(alignment:.top,spacing:14) {
                    VStack(alignment:.leading,spacing:8) {
                        Text("Top \(studio.results.count) of \(studio.count)").font(.headline)
                        Text("Term overlap, not hiring odds. Title terms count triple.").font(.caption).foregroundStyle(.secondary)
                        ScrollView {
                            VStack(spacing:4) {
                                ForEach(studio.results) { fit in
                                    Button { studio.selected = fit.id; studio.message = "" } label: {
                                        VStack(alignment:.leading,spacing:3) {
                                            HStack { Text(fit.role.company ?? "Company").lineLimit(1); Spacer(); Text("\(fit.score)/100").monospacedDigit().bold() }
                                            Text(fit.role.title ?? "Role").font(.caption).lineLimit(2)
                                        }.padding(9).frame(maxWidth:.infinity,alignment:.leading)
                                        .background(fit.id == studio.selected ? Color.accentColor.opacity(0.16) : .clear,in:RoundedRectangle(cornerRadius:6)).contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }.frame(width:194)
                    Divider()
                    if let fit = studio.results.first(where: { $0.id == studio.selected }) {
                        editor(fit)
                    }
                }
            }
        }.padding(20).frame(minWidth:740,idealWidth:820,maxWidth:1000,minHeight:470,idealHeight:560,maxHeight:750)
    }
    func editor(_ fit:CVFit) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text(fit.role.title ?? "Role").font(.headline).lineLimit(2)
            Text("Shared · " + fit.shared.joined(separator:", ")).lineLimit(2).foregroundStyle(.secondary)
            if !fit.missing.isEmpty {
                Text("Not found in CV · " + fit.missing.joined(separator:", ")).font(.caption).lineLimit(2).help(fit.missing.joined(separator:", "))
            }
            if fit.role.jobTerms == nil { Text("Scored from the title and any match notes available.").font(.caption).foregroundStyle(.orange) }
            Text("Review the target line, bullet order and imported formatting before export.").font(.caption)
            TextEditor(text:Binding(get:{ studio.drafts[fit.id] ?? "" },set:{studio.drafts[fit.id] = $0; studio.message = ""}))
                .font(.body).padding(5).background(Color(nsColor:.textBackgroundColor)).border(Color.secondary.opacity(0.3)).accessibilityLabel("Editable CV draft")
            HStack {
                Button("Job posting ↗") { openURL(fit.role.url) }
                Spacer()
                Button("LaTeX…") { studio.export(fit,tex:true) }
                Button("Export PDF…") { studio.export(fit,tex:false) }.buttonStyle(.borderedProminent)
            }
            if !studio.message.isEmpty { Text(studio.message).font(.caption) }
            Divider()
            Text("Find a contact at " + (fit.role.company ?? "this company")).bold()
            HStack {
                TextField("University",text:$studio.school)
                Button("Alumni ↗") { openURL(CVTailor.people(fit.role.company ?? "",school:studio.school)) }.disabled(studio.school.isEmpty)
                Button("Hiring team ↗") { openURL(CVTailor.people(fit.role.company ?? "",school:nil)) }
            }.disabled((fit.role.company ?? "").isEmpty)
            Text("Opens a public Google search. Verify the profile before contacting anyone.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

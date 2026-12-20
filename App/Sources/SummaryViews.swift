// Roles, deadlines and the summary / error popups.
import SwiftUI

/// Opens the role window when you click the text, with a pointing hand so it reads as clickable.
struct OpensRole: ViewModifier {
    let role: Role; var tab = "company"
    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .onTapGesture { RoleDetailWindow.open(role, tab: tab) }
            .onHover { $0 ? NSCursor.pointingHand.push() : NSCursor.pop() }
            .accessibilityAddTraits(.isButton).accessibilityAction { RoleDetailWindow.open(role, tab: tab) }
    }
}

struct RoleCard: View {
    let r: Role
    @ObservedObject var tracker = Tracker.shared
    /// Applied, interviewing, offered or rejected: there's nothing left to apply for.
    var stage: Stage? { tracker.data.entries[r.key]?.stage }
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(r.title ?? "Untitled role").font(.system(size:15,weight:.semibold))
                        if let s = r.source, s == "reviewer" { Pill(text: "added by reviewer", color: violet) }
                    }
                    Text(r.company ?? "Unknown company").font(.body)
                    if let loc = r.location, !loc.isEmpty { Label(loc, systemImage: "mappin").font(.callout).foregroundColor(.secondary) }
                    if let f = r.facts, !f.isEmpty { Label(f.all.prefix(2).joined(separator: " · "), systemImage: f.pay != nil ? "banknote" : "building.2").font(.callout).foregroundColor(.secondary) }
                }.modifier(OpensRole(role: r))
                InterestRow(r:r)
                if r.unchecked == true { Label("Not checked by AI",systemImage:"exclamationmark.circle").font(.caption).foregroundStyle(.orange) }
                if let n = r.note, !n.isEmpty { Text(n).font(.system(size: 11)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true) }
                if let why = r.why, !why.isEmpty {
                    Label(why.joined(separator: " · "), systemImage: "checkmark.seal").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(r.flags ?? [], id: \.self) { f in
                    Label(f, systemImage: "exclamationmark.triangle").font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
                if r.checked != nil || !(r.also ?? []).isEmpty {
                    Text([r.checked.flatMap(checkedText), (r.also ?? []).isEmpty ? nil : "Also listed on " + (r.also ?? []).joined(separator: ", ")]
                        .compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                }
                ViewThatFits(in:.horizontal) {
                    HStack { RoleActions(r:r); Spacer(); posting }
                    VStack(alignment:.leading) { RoleActions(r:r); posting }
                }
            }
        }
        .padding(.vertical, 12).overlay(alignment: .bottom) { Divider() }
    }
    @ViewBuilder var posting: some View {
        HStack {
            Button(stage == .interview ? "Prepare for interview" : "Company & interview") { RoleDetailWindow.open(r, tab: stage == .interview ? "interview" : "company") }.help("About the company, how it interviews and who to contact")
            if let link = r.url, !link.isEmpty {
                if stage == nil || stage == .saved { Button("Apply ↗") { openURL(link) }.buttonStyle(InkButton()).help("Open the job posting to apply") }
                else { Button("Open posting ↗") { openURL(link) } }
            }
        }
    }
}

struct DeadlineRow: View {
    let d: Deadline
    var day = today()   // passed in so the row redraws when the date changes
    var labelled = true // off where the whole list is one kind
    /// The application this belongs to, when there's exactly one for that company.
    var role: Role {
        let mine = Tracker.shared.data.entries.values.filter { ($0.role.company ?? "").lowercased() == (d.company ?? "").lowercased() }
        return mine.count == 1 ? mine.first!.role : Role(company: d.company, title: d.what, url: d.url)
    }
    var body: some View {
        let n = daysUntil(d.due, from: day)
        let color: Color = n.map { $0 <= 2 ? .red : ($0 <= 7 ? .orange : .secondary) } ?? .secondary
        HStack(spacing: 10) {
            Text(n.map { $0 < 0 ? "overdue" : $0 == 0 ? "TODAY" : $0 == 1 ? "1 day" : "\($0)d" } ?? "date?").font(.system(size: 12, weight: .heavy)).foregroundColor(color)
                .frame(minWidth: 62, minHeight: 28).background(color.opacity(0.14)).clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(d.company ?? "").font(.headline)
                    if labelled {
                        Text(d.category.rawValue).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            .padding(.horizontal, 6).padding(.vertical, 1).background(Color.primary.opacity(0.07), in: Capsule())
                    }
                }
                Text(d.what ?? "").font(.callout).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }.modifier(OpensRole(role: role, tab: d.category == .interview ? "interview" : "company"))
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(d.due ?? "").font(.system(size: 11, weight: .medium))
                HStack {
                    AssessmentActions(task:d)
                    Menu("Actions") {
                        if Tracker.shared.isDone(d) { Button("Reopen") { Tracker.shared.reopen(d) } }
                        else {
                            Button("Mark complete") { Tracker.shared.finish(d) }
                            Button("Dismiss") { Tracker.shared.dismiss(d) }
                        }
                    }.controlSize(.small)
                }
            }
        }
        .contentShape(Rectangle())
        .contextMenu {
            if Tracker.shared.isDone(d) { Button("Reopen") { Tracker.shared.reopen(d) } }
            else {
                Button("Mark complete") { Tracker.shared.finish(d) }
                Button("Dismiss") { Tracker.shared.dismiss(d) }
            }
        }
        .accessibilityAction(named: "Mark complete") { Tracker.shared.finish(d) }
        .accessibilityAction(named: "Dismiss") { Tracker.shared.dismiss(d) }
        .help("Right-click to mark complete or dismiss")
    }
}

struct SectionBlock<Content: View>: View {
    let title: String; let icon: String; @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon).font(.system(size: 12, weight: .bold)).foregroundColor(.secondary).textCase(.uppercase)
            content
        }
    }
}

/// Body shared by the popup and the Today / History pages.
struct SummaryBody: View {
    @ObservedObject var tracker = Tracker.shared
    let s: Summary; let errs: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !errs.isEmpty {
                SectionBlock(title: "Problems", icon: "exclamationmark.triangle.fill") {
                    ProblemList(lines: errs)
                }
            }
            RoleResults(roles: s.roles ?? [], incomplete: !errs.isEmpty || s.roles == nil)
                .id(s.date)
        }
    }
}

struct SummaryHeader: View {
    let s: Summary; let ok: Bool
    var body: some View {
        ZStack(alignment: .leading) {
            Color(nsColor: .windowBackgroundColor)
            HStack(spacing: 12) {
                Image(systemName: ok ? "checkmark.circle" : "exclamationmark.triangle")
                    .font(.title2).foregroundColor(ok ? ink : .orange)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Scout · \(s.date ?? today())").font(.system(size: 16, weight: .bold)).foregroundColor(.primary)
                    Text(s.headline ?? "Scan finished").font(.system(size: 12)).foregroundColor(.secondary)
                    HStack(spacing: 6) {
                        if let l = s.lead, !l.isEmpty { Pill(text: "lead: \(l)", color: ink) }
                        if let r = s.reviewer, !r.isEmpty { Pill(text: "review: \(r)", color: violet) }
                    }
                }
            }.padding(16)
        }.frame(height: 104)
    }
}

struct SummaryPopup: View {
    let s: Summary; let extraErrors: [String]; let openReport: () -> Void; let openApp: () -> Void; let close: () -> Void
    var body: some View {
        let errs = (s.errors ?? []) + extraErrors.filter { !(s.errors ?? []).contains($0) }
        VStack(spacing: 0) {
            SummaryHeader(s: s, ok: errs.isEmpty)
            ScrollView { SummaryBody(s: s, errs: errs).padding(16) }
            Divider()
            HStack {
                Button("Open report", action: openReport)
                Button("Open Scout", action: openApp)
                Spacer()
                Button("Close", action: close).keyboardShortcut(.defaultAction)
            }.padding(12)
        }.frame(width: 470, height: 620)
    }
}

struct ErrorPopup: View {
    let lines: [String]; let close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.octagon.fill").font(.system(size: 26)).foregroundColor(.red)
                VStack(alignment: .leading) {
                    Text("Today's scan hit a problem").font(.system(size: 15, weight: .bold))
                    Text("Scout").font(.system(size: 11)).foregroundColor(.secondary)
                }
            }
            ScrollView { ProblemList(lines: lines) }.frame(height: 180)
            HStack { Spacer(); Button("OK", action: close).keyboardShortcut(.defaultAction) }
        }
        .padding(18).frame(width: 380)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}


/// Roles that were checked and ruled out today, each with the reason and a link to double-check.
/// A collapsible section whose whole header row is clickable, not just the small arrow.
struct WideDisclosure<Label: View, Content: View>: View {
    @StateObject private var box = OpenBox()
    let label: Label; let content: Content
    init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) { self.content = content(); self.label = label() }
    final class OpenBox: ObservableObject { @Published var open = false }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.easeOut(duration: 0.15)) { box.open.toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(box.open ? 90 : 0))
                    label
                    Spacer(minLength: 0)
                }.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if box.open { content }
        }
    }
}
extension WideDisclosure where Label == Text {
    init(_ title: String, @ViewBuilder content: () -> Content) { self.init(content: content) { Text(title) } }
}

struct RuledOutSection: View {
    let items: [Excluded]
    var body: some View {
        if !items.isEmpty {
            WideDisclosure {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(items) { e in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "xmark.circle").foregroundStyle(.secondary).padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(e.title ?? "Untitled role").font(.callout.weight(.semibold))
                                Text([e.company, e.location].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                                if let r = e.reason, !r.isEmpty { Text(r).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
                            }
                            Spacer()
                            if let u = e.url, !u.isEmpty { Button("View ↗") { openURL(u) }.buttonStyle(InkLink()) }
                        }
                        .padding(.vertical, 8).overlay(alignment: .bottom) { Divider() }
                    }
                }.padding(.top, 6)
            } label: {
                Label("Ruled out (\(items.count))", systemImage: "line.3.horizontal.decrease.circle").font(.title3.bold())
            }
        }
    }
}


/// "Open when checked today at 08:02" from an ISO time.
func checkedText(_ iso: String) -> String? {
    guard let d = ISO8601DateFormatter().date(from: iso) else { return nil }
    let f = DateFormatter(); f.dateFormat = Calendar.current.isDateInToday(d) ? "'today at' HH:mm" : "d MMM 'at' HH:mm"
    return "Open when checked " + f.string(from: d)
}

/// Shown after marking a deadline complete or dismissing it.
struct TaskUndo: View {
    @ObservedObject var tracker = Tracker.shared
    var body: some View {
        if let last = tracker.lastTask {
            HStack {
                Text("\(last.task.company ?? "Deadline") \(last.done ? "marked complete" : "dismissed")").foregroundStyle(.secondary)
                Button("Undo") { tracker.reopen(last.task) }.buttonStyle(InkLink())
            }.font(.callout)
        }
    }
}

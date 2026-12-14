// Roles, deadlines and the summary / error popups.
import SwiftUI

struct RoleCard: View {
    let r: Role
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(r.title ?? "Untitled role").font(.system(size:15,weight:.semibold))
                    if let s = r.source, s == "reviewer" { Pill(text: "added by reviewer", color: violet) }
                    Spacer()
                }
                Text(r.company ?? "Unknown company").font(.body)
                if let loc = r.location, !loc.isEmpty { Label(loc, systemImage: "mappin").font(.callout).foregroundColor(.secondary) }
                if let n = r.note, !n.isEmpty { Text(n).font(.system(size: 11)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true) }
                ViewThatFits(in:.horizontal) {
                    HStack { RoleActions(r:r); Spacer(); posting }
                    VStack(alignment:.leading) { RoleActions(r:r); posting }
                }
            }
        }
        .padding(.vertical, 12).overlay(alignment: .bottom) { Divider() }
    }
    @ViewBuilder var posting: some View {
        if let link = r.url, !link.isEmpty {
            Button("Open posting ↗") { openURL(link) }.buttonStyle(.link).font(.body)
        }
    }
}

struct DeadlineRow: View {
    let d: Deadline
    var body: some View {
        let n = daysUntil(d.due)
        let color: Color = n.map { $0 <= 2 ? .red : ($0 <= 7 ? .orange : .secondary) } ?? .secondary
        HStack(spacing: 10) {
            Text(n.map { $0 < 0 ? "overdue" : $0 == 0 ? "TODAY" : $0 == 1 ? "1 day" : "\($0)d" } ?? "date?").font(.system(size: 12, weight: .heavy)).foregroundColor(color)
                .frame(minWidth: 62, minHeight: 28).background(color.opacity(0.14)).clipShape(RoundedRectangle(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 2) {
                Text(d.company ?? "").font(.headline)
                Text(d.what ?? "").font(.callout).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(d.due ?? "").font(.system(size: 11, weight: .medium))
                AssessmentActions(task:d)
            }
        }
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
            let urgent = (s.deadlines ?? []).filter { !tracker.data.completed.contains($0.id) }.filter { (daysUntil($0.due) ?? 99) <= 2 }
            if !urgent.isEmpty {
                SectionBlock(title: "Due now", icon: "alarm.fill") { ForEach(urgent.sorted { (daysUntil($0.due) ?? 0) < (daysUntil($1.due) ?? 0) }) { DeadlineRow(d: $0) } }
            }
            RoleResults(roles: s.roles ?? [], incomplete: !errs.isEmpty || s.roles == nil)
                .id(s.date)
            SectionBlock(title: "Assessments & deadlines", icon: "calendar.badge.clock") {
                let ds = (s.deadlines ?? []).filter { !tracker.data.completed.contains($0.id) }.filter { (daysUntil($0.due) ?? 99) > 2 }.sorted { (daysUntil($0.due) ?? 999) < (daysUntil($1.due) ?? 999) }
                if ds.isEmpty { Text("Nothing upcoming.").font(.system(size: 12)).foregroundColor(.secondary) }
                else { ForEach(ds) { DeadlineRow(d: $0) } }
            }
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
                    .font(.title2).foregroundColor(ok ? teal : .orange)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Scout · \(s.date ?? today())").font(.system(size: 16, weight: .bold)).foregroundColor(.primary)
                    Text(s.headline ?? "Scan finished").font(.system(size: 12)).foregroundColor(.secondary)
                    HStack(spacing: 6) {
                        if let l = s.lead, !l.isEmpty { Pill(text: "lead: \(l)", color: teal) }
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

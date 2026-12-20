import SwiftUI

final class ResultFilter: ObservableObject {
    @Published var query = ""
    var anchor: String?
}

struct ScoutVisibleRoleRows: PreferenceKey {
    static let defaultValue: [String:CGFloat] = [:]
    static func reduce(value: inout [String:CGFloat], nextValue: () -> [String:CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

struct RoleResults: View {
    @ObservedObject var tracker = Tracker.shared
    let roles: [Role]
    let incomplete: Bool
    @ObservedObject var filter = ResultFilter()

    var body: some View {
        let terms = filter.query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let matches = roles.filter { role in
            guard !tracker.data.hidden.contains(role.key) else { return false }
            let fields = [role.title, role.company, role.location].compactMap { $0 }
            return terms.allSatisfy { term in fields.contains { $0.localizedStandardContains(term) } }
        }
        let s = RoleDetailWindow.config().sources
        let visible = s.linkedin && s.linkedin_counts && s.linkedin_sort ? matches.sorted {
            (LinkedInInterest.current($0,tracker.data)?.exact ?? Int.max) < (LinkedInInterest.current($1,tracker.data)?.exact ?? Int.max)
        } : matches
        let count = visible.count == roles.count ? String(roles.count) : "\(visible.count) of \(roles.count)"
        SectionBlock(title: "New roles (\(count))", icon: "briefcase.fill") {
            if let hidden = tracker.lastHidden {
                HStack { Text("Hidden: " + (hidden.title ?? "role")).lineLimit(1); Button("Undo") { tracker.undo() } }
            }
            if roles.isEmpty {
                Text(incomplete ? "Results incomplete. Check the scan details before ruling out matches." : "No new matching roles.")
                    .foregroundColor(.secondary)
            } else {
                HStack {
                    TextField("Filter by title, company or location", text: $filter.query)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Filter roles by title, company or location")
                    if !filter.query.isEmpty {
                        Button("Clear") { filter.query = "" }
                    }
                }
                if visible.isEmpty {
                    Text(terms.isEmpty ? "All roles are hidden. Restore them in Applications." : "No roles match this filter. Clear it to see all results.").foregroundColor(.secondary)
                }
                ForEach(visible) { role in
                    RoleCard(r:role).id(role.key)
                        .background(GeometryReader { proxy in
                            let rect = proxy.frame(in:.scrollView)
                            let height = proxy.bounds(of:.scrollView)?.height ?? 0
                            Color.clear.preference(key:ScoutVisibleRoleRows.self,value:
                                rect.maxY > 0 && rect.minY < height ? [role.key:rect.minY] : [:])
                        })
                }
            }
        }
    }
}

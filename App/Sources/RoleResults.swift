import SwiftUI

private final class ResultFilter: ObservableObject {
    @Published var query = ""
}

struct RoleResults: View {
    let roles: [Role]
    let incomplete: Bool
    @StateObject private var filter = ResultFilter()

    var body: some View {
        let terms = filter.query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let visible = roles.filter { role in
            let fields = [role.title, role.company, role.location].compactMap { $0 }
            return terms.allSatisfy { term in fields.contains { $0.localizedStandardContains(term) } }
        }
        let count = terms.isEmpty ? String(roles.count) : "\(visible.count) of \(roles.count)"
        SectionBlock(title: "New roles (\(count))", icon: "briefcase.fill") {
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
                    Text("No roles match this filter. Clear it to see all results.").foregroundColor(.secondary)
                }
                ForEach(visible) { RoleCard(r: $0) }
            }
        }
    }
}

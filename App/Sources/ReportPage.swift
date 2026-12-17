import SwiftUI

struct ReportPage: View {
    @ObservedObject var m: AppModel
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "Scan report", subtitle: m.reportDay, icon: "doc.text")
            HStack {
                Button("Today") { m.showReport(today()) }.disabled(m.reportDay == today())
                Button("Browse past scans") { m.page = "history" }
                Spacer()
            }.padding(.horizontal,24)
            ScrollView {
                if let raw = try? String(contentsOfFile: m.reportPath(m.reportDay), encoding: .utf8),
                   !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let rows = raw.components(separatedBy: .newlines)
                    LazyVStack(alignment: .leading, spacing: 9) {
                        ForEach(rows.indices, id: \.self) { i in
                            let line = rows[i]
                            if !line.isEmpty {
                                let heading = line.hasPrefix("#")
                                let body = heading ? String(line.drop(while: { $0 == "#" || $0 == " " })) :
                                    (line.hasPrefix("- ") ? "• " + line.dropFirst(2) : line)
                                Text((try? AttributedString(markdown: body, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(body))
                                    .font(heading ? .headline : .body).padding(.top, heading ? 8 : 0)
                            }
                        }
                    }.textSelection(.enabled).padding(.horizontal,24).padding(.vertical,20)
                    .environment(\.openURL, OpenURLAction { url in
                        ["https","http"].contains(url.scheme?.lowercased() ?? "") ? .systemAction : .discarded
                    })
                } else {
                    ContentUnavailableView("Report unavailable", systemImage: "doc.text",
                        description: Text(m.reportDay == today() ? "Check Today for scan progress or any problems. The report will appear here when available." : "Scout couldn’t read this report. You can still check History for a saved summary."))
                }
            }.id(m.reportDay)
        }
    }
}

func problemMessage(_ detail: String) -> String {
    let d = detail.lowercased()
    if d.contains("cli not found") || d.contains("review failed") {
        let agent = d.contains("claude") ? "Claude Code" : (d.contains("codex") ? "Codex" : "The reviewer")
        return "\(agent) couldn’t review the results. Check installation and sign-in, or turn off optional review in Settings."
    }
    if d.contains("workday") && d.contains("rate") { return "Workday limited access to some job descriptions. Scout may have missed matches." }
    if d.contains("429") || d.contains("rate limit") {
        return "A job site limited requests. Some listings may be missing. Check the site directly or wait for the next scan."
    }
    if d.contains("403") || d.contains("forbidden") {
        return "A job site blocked Scout’s request. Check that site directly for openings."
    }
    if d.contains("timeout") || d.contains("timed out") || d.contains("offline") || d.contains("network") {
        return "Scout couldn’t reach a job site. Check your internet connection. Some listings may be missing."
    }
    if d.contains("summary.json") {
        return "Scout couldn’t read the results. Check the Report page for a saved copy."
    }
    return "Scout couldn’t finish part of the scan. Check Today for available results and expand the details below to see what went wrong."
}

struct ProblemList: View {
    let lines: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Set(lines.map(problemMessage))).sorted(), id: \.self) { message in
                Label(message, systemImage: "exclamationmark.triangle").fixedSize(horizontal: false, vertical: true)
            }
            WideDisclosure("Technical details") {
                Text(verbatim: lines.joined(separator: "\n")).font(.callout).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

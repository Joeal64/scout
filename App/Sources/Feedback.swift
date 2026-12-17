import SwiftUI

final class FeedbackModel: ObservableObject {
    @Published private(set) var address = ""
    @Published private(set) var checking = false
    func refresh() {
        guard !checking, let endpoint = URL(string:"https://usescout.pages.dev/feedback.json") else { return }
        checking = true
        URLSession.shared.dataTask(with:URLRequest(url:endpoint,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:8)) { data,response,_ in
            var recipient = ""
            if response?.url == endpoint, (response as? HTTPURLResponse)?.statusCode == 200,
               let data, data.count < 512, let info = try? JSONDecoder().decode([String:String].self,from:data),
               let email = info["address"], email.range(of:#"^[a-zA-Z0-9._+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$"#, options:.regularExpression) != nil {
                recipient = email
            }
            let result = recipient
            DispatchQueue.main.async { self.checking = false; self.address = result }
        }.resume()
    }
    static let topics = ["Suggestion", "Problem", "Job source request", "Other"]
    @Published var topic = "Suggestion"
    @Published var text = ""
    @Published var status = ""
    var draftURL: URL? {
        guard !address.isEmpty, !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
        var link = URLComponents()
        link.scheme = "mailto"
        link.path = address
        link.queryItems = [URLQueryItem(name:"subject",value:"Scout feedback · " + topic),URLQueryItem(name:"body",value:text)]
        link.percentEncodedQuery = link.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        return link.url
    }
    func compose() {
        guard let url = draftURL else { return }
        status = NSWorkspace.shared.open(url) ? "Review the draft and send it in your email app." : "No email app opened. Copy the message and address to your preferred email service."
    }
}

struct FeedbackPage: View {
    @ObservedObject var draft: FeedbackModel
    var body: some View {
        VStack(spacing:0) {
            Header(title:"Feedback",subtitle:"Share an idea or report a problem",icon:"bubble.left")
            VStack(alignment:.leading,spacing:14) {
                HStack(spacing:10) {
                    Text("Topic").font(.headline)
                    Picker("Topic",selection:$draft.topic) {
                        ForEach(FeedbackModel.topics,id:\.self) { Text($0) }
                    }.labelsHidden().fixedSize()
                    Spacer()
                }
                Text("What would you like to tell us?").font(.headline)
                TextEditor(text:$draft.text).font(.body).padding(6)
                    .overlay(RoundedRectangle(cornerRadius:5).stroke(Color.secondary.opacity(0.35)))
                    .accessibilityLabel("Your feedback")
                Text("Don't include private details or assessment links.").foregroundStyle(.secondary)
                if draft.address.isEmpty {
                    Text(draft.checking ? "Checking Scout’s contact address…" : "Email is unavailable. Copy your message or report a non-sensitive issue publicly on GitHub.")
                        .font(.callout)
                } else { Text("To: " + draft.address).textSelection(.enabled) }
                HStack {
                    Button("Copy message") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(draft.text,forType:.string)
                        draft.status = "Message copied."
                    }.disabled(draft.text.isEmpty)
                    Spacer()
                    if draft.address.isEmpty {
                        Button("Check again") { draft.refresh() }.disabled(draft.checking)
                        Button("Public issues ↗") { openURL("https://github.com/Joeal64/scout/issues/new/choose") }
                    } else {
                        Button("Open email draft") { draft.compose() }.buttonStyle(InkButton()).disabled(draft.draftURL == nil)
                    }
                }
                Text(draft.status).font(.callout).foregroundStyle(.secondary)
            }.padding(.horizontal,24).padding(.vertical,20).onAppear { draft.refresh() }
        }
    }
}

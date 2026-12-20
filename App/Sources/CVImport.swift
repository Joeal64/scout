import AppKit
import PDFKit
import UniformTypeIdentifiers

enum CVImport {
    static func read(_ url: URL) throws -> String {
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 10_000_000 else {
            throw ImportError.tooLarge
        }
        let source: String
        switch url.pathExtension.lowercased() {
        case "pdf": source = PDFDocument(url: url)?.string ?? ""
        case "docx":
            source = try NSAttributedString(url: url, options: [.documentType: NSAttributedString.DocumentType.officeOpenXML], documentAttributes: nil).string
        case "txt": source = try String(contentsOf: url, encoding: .utf8)
        default: throw ImportError.unreadable
        }
        let text = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw ImportError.unreadable }
        return CVDigest.clean(text)
    }
    enum ImportError: Error { case tooLarge, unreadable }

    @MainActor static func select(for draft: BriefDraft) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf, .plainText, UTType(filenameExtension: "docx")!]
        panel.allowsMultipleSelection = false
        panel.prompt = "Preview CV"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            draft.cv = try read(url)
            draft.error = ""
        } catch ImportError.tooLarge {
            draft.error = "Choose a CV under 10 MB or paste the relevant sections."
        } catch {
            draft.error = "Scout couldn’t extract text. Try a text-based PDF, DOCX or TXT file, or paste your skills and experience."
        }
    }
}

import AppKit
import CoreText

struct CVFit: Identifiable {
    let role:Role
    let score:Int
    let shared:[String]
    let missing:[String]
    var id:String { role.key }
}

enum CVTailor {
    // Match whole terms. Do not rank by names, addresses, schools or employers.
    static let skills = Set("""
    python java javascript typescript kotlin swift rust golang ruby scala php c++ c# .net sql r matlab html css react angular vue node.js next.js express django flask spring graphql rest api microservices docker kubernetes git github terraform ansible linux unix azure aws gcp cloud devops networking security cybersecurity frontend backend fullstack android ios postgres postgresql mysql mongodb redis kafka spark hadoop tableau excel powerbi pandas numpy tensorflow pytorch machine learning analysis analytics data software engineering programming testing automation qa finance accounting sales marketing operations audit design figma ux ui communication leadership research agile scrum product project management customer support logistics recruitment legal compliance healthcare retail nursing patient clinical safeguarding caregiving teaching curriculum classroom payroll bookkeeping tax xero sage quickbooks invoicing budgeting forecasting reconciliation catering cooking kitchen hygiene haccp autocad solidworks cad manufacturing maintenance welding forklift warehouse inventory merchandising hospitality barista seo copywriting advertising crm salesforce hubspot photoshop illustrator indesign negotiation procurement scheduling administration reception litigation contracts
    """.split(separator:" ").map(String.init))
    static func tokens(_ text:String) -> Set<String> {
        let cleaned = text.lowercased()
            .replacingOccurrences(of:"power bi",with:"powerbi")
            .replacingOccurrences(of:"node.js",with:"nodejs")
            .replacingOccurrences(of:"next.js",with:"nextjs")
            .replacingOccurrences(of:".net",with:"dotnet")
        let aliases = ["nodejs":"node.js","nextjs":"next.js","dotnet":".net","engineer":"engineering","developer":"programming","analyst":"analysis","apis":"api"]
        return Set(cleaned.split { !$0.isLetter && !$0.isNumber && $0 != "+" && $0 != "#" }
            .compactMap { part in
                let token = aliases[String(part)] ?? String(part)
                return skills.contains(token) ? token : nil
            })
    }
    static func rank(_ roles:[Role],cv:String) -> [CVFit] {
        let profile = tokens(cv)
        var seen = Set<String>()
        return roles.compactMap { role -> CVFit? in
            guard seen.insert(role.key).inserted else { return nil }
            let title = tokens(role.title ?? "")
            let context = role.jobTerms.map { Set($0) } ?? tokens((role.why ?? []).joined(separator:" "))
            let terms = title.union(context)
            let matched = terms.intersection(profile)
            guard !matched.isEmpty else { return nil }
            let weight = terms.count + 2 * title.count
            let count = matched.count + 2 * matched.intersection(title).count
            // A lone title word should not outweigh several documented skills.
            let score = (70 * count / weight) + min(30,matched.count * 6)
            return CVFit(role:role,score:score,shared:matched.sorted(),missing:terms.subtracting(profile).sorted())
        }.sorted { a,b in
            if a.score != b.score { return a.score > b.score }
            if a.shared.count != b.shared.count { return a.shared.count > b.shared.count }
            return a.id < b.id
        }
    }

    // Only reorder complete, adjacent bullets in the same section. Leave dates,
    // employer headings, prose and wrapped bullets in their original context.
    static func draft(_ text:String,for fit:CVFit) -> String {
        let lines = text.components(separatedBy:.newlines)
        var output = [String](), group = [String]()
        let terms = Set(fit.shared)
        func flush(sort:Bool) {
            let scored = group.enumerated().map { ($0.offset,$0.element,tokens($0.element).intersection(terms).count) }
            if sort {
                output += scored.sorted { $0.2 == $1.2 ? $0.0 < $1.0 : $0.2 > $1.2 }.map { $0.1 }
            } else { output += group }
            group.removeAll()
        }
        for line in lines {
            let l = line.trimmingCharacters(in:.whitespaces)
            if let colon = line.firstIndex(of:":"), ["skills","technical skills","technologies","tools","languages","frameworks"].contains(line[..<colon].lowercased().trimmingCharacters(in:.whitespaces)) {
                let items = line[line.index(after:colon)...].split(separator:",").map { $0.trimmingCharacters(in:.whitespaces) }
                if items.count > 1 {
                    flush(sort:true)
                    let priority = items.filter { !tokens($0).isDisjoint(with:terms) }
                    let remaining = items.filter { tokens($0).isDisjoint(with:terms) }
                    output.append(String(line[...colon]) + " " + (priority + remaining).joined(separator:", "))
                    continue
                }
            }
            if ["- ","• ","* ","– "].contains(where:l.hasPrefix) { group.append(line) }
            else {
                flush(sort:l.isEmpty || heading(l))
                output.append(line)
            }
        }
        flush(sort:true)
        let company = fit.role.company ?? ""
        let target = [fit.role.title ?? "",company].filter { !$0.isEmpty }.joined(separator:" · ")
            .components(separatedBy:.newlines).joined(separator:" ")
        // A target line describes the application, never a position already held.
        output.insert("Application for " + target,at:min(1,output.count))
        return output.joined(separator:"\n")
    }

    static func heading(_ line:String) -> Bool {
        ["experience","work experience","professional experience","employment","projects","selected projects","technical skills","skills","education","certifications","awards","profile","summary","languages","interests","volunteering","publications"].contains(line.lowercased().trimmingCharacters(in:CharacterSet(charactersIn:" :")))
    }

    static func people(_ company:String,school:String?) -> String? {
        guard !company.isEmpty else { return nil }
        var url = URLComponents(string:"https://www.google.com/search")
        let focus = school.map { "\"\($0)\"" } ?? "(\"hiring manager\" OR recruiter OR \"talent acquisition\")"
        url?.queryItems = [URLQueryItem(name:"q",value:"site:linkedin.com/in/ \"\(company)\" \(focus)")]
        return url?.url?.absoluteString
    }
}

enum CVExport {
    static func latex(_ text:String) -> String {
        let replacements:[Character:String] = ["\\":"\\textbackslash{}","{":"\\{","}":"\\}","%":"\\%","&":"\\&","#":"\\#","_":"\\_","$":"\\$","~":"\\textasciitilde{}","^":"\\textasciicircum{}","•":"\\textbullet{} "]
        let rows = text.components(separatedBy:.newlines).enumerated().map { index,line -> String in
            let escaped = line.map { replacements[$0] ?? String($0) }.joined()
            if index == 0 { return "{\\LARGE\\bfseries " + escaped + "\\par}" }
            if CVTailor.heading(line) { return "\\medskip\\textbf{" + escaped + "}\\par\\nopagebreak" }
            return escaped + "\\par"
        }
        return """
        % Compile with XeLaTeX or LuaLaTeX
        \\documentclass[a4paper,11pt]{article}
        \\usepackage[margin=18mm]{geometry}
        \\usepackage{fontspec}
        \\setsansfont{Latin Modern Sans}
        \\renewcommand{\\familydefault}{\\sfdefault}
        \\setlength{\\parindent}{0pt}
        \\setlength{\\parskip}{4pt}
        \\pagestyle{empty}
        \\begin{document}
        \\raggedright
        \(rows.joined(separator:"\n"))
        \\end{document}
        """
    }
    static func pdf(_ text:String) throws -> Data {
        let output = NSMutableData()
        var page = CGRect(x:0,y:0,width:595,height:842)
        guard let consumer = CGDataConsumer(data:output), let context = CGContext(consumer:consumer,mediaBox:&page,nil) else { throw CocoaError(.fileWriteUnknown) }
        let doc = NSMutableAttributedString()
        for (index,line) in text.components(separatedBy:.newlines).enumerated() {
            let section = CVTailor.heading(line)
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = section ? 5 : 3
            style.paragraphSpacingBefore = section ? 6 : 0
            style.lineSpacing = 1.5
            let font = index == 0 ? NSFont.boldSystemFont(ofSize:19) : section ? NSFont.boldSystemFont(ofSize:12) : NSFont.systemFont(ofSize:10.8)
            doc.append(NSAttributedString(string:line+"\n",attributes:[.font:font,.paragraphStyle:style,.foregroundColor:NSColor.black]))
        }
        let frames = CTFramesetterCreateWithAttributedString(doc)
        let rect = CGPath(rect:page.insetBy(dx:48,dy:46),transform:nil)
        var start = 0
        while start < doc.length {
            let frame = CTFramesetterCreateFrame(frames,CFRange(location:start,length:0),rect,nil)
            let advance = CTFrameGetVisibleStringRange(frame).length
            guard advance > 0 else { throw CocoaError(.fileWriteUnknown) }
            context.beginPDFPage(nil)
            context.textMatrix = .identity
            CTFrameDraw(frame,context)
            context.endPDFPage()
            start += advance
        }
        context.closePDF()
        return output as Data
    }
}

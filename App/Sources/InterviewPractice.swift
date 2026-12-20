import Foundation

enum InterviewPractice {
    struct Question: Decodable {
        let terms:[String]
        let prompt:String
        let hint:String
        init(from decoder:Decoder) throws {
            var row = try decoder.unkeyedContainer()
            terms = try row.decode([String].self)
            prompt = try row.decode(String.self)
            hint = try row.decode(String.self)
        }
    }
    static let questions:[Question] = {
        let file = URL(fileURLWithPath:Guides.bundled).deletingLastPathComponent().appendingPathComponent("practice.json")
        guard let data = try? Data(contentsOf:file) else {return []}
        return (try? JSONDecoder().decode([Question].self,from:data)) ?? []
    }()
    static func select(_ role:Role) -> [Question] {
        let text = ([role.title ?? ""] + (role.jobTerms ?? [])).joined(separator:" ")
        return Array(questions.filter{$0.terms.isEmpty || ScanEngine.hasWord(text,$0.terms)}.prefix(5))
    }
    static func ireland(_ location:String) -> Bool {
        ScanEngine.hasWord(location,["Ireland","Dublin","Galway","Cork","Limerick","Waterford","Kilkenny","Belfast","IRL"]) &&
        !ScanEngine.hasWord(location,["Ohio","California","USA","United States","OH","CA"])
    }
    static func slot(_ r:Role) -> String {
        let values = [r.company,r.title,r.location,r.url].map { ($0 ?? "").lowercased().trimmingCharacters(in:.whitespacesAndNewlines) }
        return Insights.key(values.map{"\($0.utf8.count):\($0)"}.joined())
    }
    static func searches(_ r:Role) -> [(name:String,query:String)] {
        func clean(_ v:String?) -> String {
            (v ?? "").replacingOccurrences(of:"\"",with:" ").split(whereSeparator:\.isWhitespace).joined(separator:" ")
        }
        let company = clean(r.company), title = clean(r.title), place = clean(r.location)
        guard !company.isEmpty else {return []}
        let local = ireland(place)
        let base = ["\"\(company)\"",title,place].filter{!$0.isEmpty}.joined(separator:" ")
        var links = [("Glassdoor","site:glassdoor.\(local ? "ie" : "com")/Interview \(base) interview"),
                     ("Reddit","site:reddit.com \(base) interview"),
                     ("Assessments","site:reddit.com \(base) \"online assessment\"")]
        if local {
            let sub = ScanEngine.hasWord(title,["software","developer","devops","data","programmer"]) ? "DevelEire" : "AskIreland"
            links.append(("Ireland","site:reddit.com/r/\(sub) \"\(company)\" \(title) interview"))
        }
        links.append(("All locations","site:reddit.com \"\(company)\" interview process"))
        return links
    }
}

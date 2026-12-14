import Foundation

struct SearchProposal: Decodable {
    struct Suggestion: Decodable {
        let title: String
        let reason: String
    }
    var suggestions: [Suggestion]?
    var summary: String?
    var keywords, locations, excludedLocations, excludedTitles: [String]?
    var level, graduation, availableFrom: String?
    var remote: Bool?
    var maxYears: Int?

    static let levels = [
        "graduate": ["graduate","new grad","entry level","entry-level","early career"],
        "junior": ["junior","associate","entry level","entry-level"],
        "student": ["intern","internship","placement","student"],
        "mid": ["mid","mid-level","intermediate"],
        "senior": ["senior","lead","staff","principal"]
    ]
    static func parse(_ raw: String) -> Self? {
        let json = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .newlines).filter { !$0.hasPrefix("```") }.joined(separator: "\n")
        guard let x = try? JSONDecoder().decode(Self.self, from: Data(json.utf8)),
              let summary = x.summary, !summary.isEmpty, summary.count <= 600,
              x.level.map({ levels[$0] != nil }) ?? true,
              x.maxYears.map({ (0...15).contains($0) }) ?? true else { return nil }
        for list in [x.keywords,x.locations,x.excludedLocations,x.excludedTitles].compactMap({$0}) {
            guard (1...20).contains(list.count), list.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 100 }) else { return nil }
        }
        if let suggestions = x.suggestions {
            guard suggestions.count <= 5, suggestions.allSatisfy({
                !$0.title.isEmpty && $0.title.count <= 80 && !$0.reason.isEmpty && $0.reason.count <= 320
            }) else { return nil }
        }
        return x
    }

    func apply(to c: inout Config) {
        if let summary { c.profile.looking_for = summary }
        if let keywords { c.field_keywords = keywords }
        if let locations { c.locations = locations }
        if let excludedLocations { c.exclude_locations = excludedLocations }
        if let excludedTitles { c.title_exclude = excludedTitles }
        if let level, let terms = Self.levels[level] {
            c.profile.level = level
            c.title_include = terms
            c.title_exclude.removeAll { terms.contains($0.lowercased()) }
        }
        if let graduation { c.profile.graduation = graduation }
        if let availableFrom { c.profile.available_from = availableFrom }
        if let remote { c.remote_ok = remote }
        if let maxYears { c.max_years_experience = maxYears }
    }

    static func fields(_ c: Config) -> [(String,String)] {
        [("Description",c.profile.looking_for),("Job title keywords",c.field_keywords.joined(separator: ", ")),
         ("Level",c.profile.level),("Level keywords",c.title_include.joined(separator: ", ")),
         ("Locations",c.locations.joined(separator: ", ")),("Excluded locations",c.exclude_locations.joined(separator: ", ")),
         ("Excluded titles",c.title_exclude.joined(separator: ", ")),("Include remote",c.remote_ok ? "Yes" : "No"),
         ("Maximum experience","\(c.max_years_experience) years"),("Graduation",c.profile.graduation),("Available from",c.profile.available_from)]
    }
}

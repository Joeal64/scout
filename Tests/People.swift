// Runs the made-up job seekers in people.json through the Mac scanner's rules.
import Foundation

enum People {
    struct Job: Decodable { var title: String; var location: String; var description: String?; var remote: Bool? }
    struct CV: Decodable { var skills: String; var job: Job }
    struct Person: Decodable { var name, level: String; var titles, locations: [String]; var remote_ok: Bool; var show, hide: [Job]; var cv: CV? }
    struct File: Decodable { var people: [Person] }
    /// Every mismatch, as a sentence. Empty means all of them passed.
    static func failures(_ path: String) throws -> (count: Int, wrong: [String]) {
        let people = try JSONDecoder().decode(File.self, from: Data(contentsOf: URL(fileURLWithPath: path))).people
        var wrong = [String]()
        for p in people {
            var c = Config()
            SearchProposal(keywords: p.titles, level: p.level, remote: p.remote_ok).apply(to: &c)
            c.locations = p.locations
            func keeps(_ j: Job) -> Bool {
                ScanEngine.check(Posting(provider: "Example", provider_url: "", company: "Example", title: j.title, location: j.location, url: "https://example.org", posted: nil, remote: j.remote ?? false, description: j.description ?? ""), c).0
            }
            for j in p.show where !keeps(j) { wrong.append("\(p.name): should show \(j.title) · \(j.location)") }
            for j in p.hide where keeps(j) { wrong.append("\(p.name): should hide \(j.title) · \(j.location)") }
            if let cv = p.cv, let d = cv.job.description, CVTailor.tokens(cv.skills).intersection(CVTailor.tokens(d)).count < 2 { wrong.append("\(p.name): CV skills weren't recognised") }
        }
        return (people.count, wrong)
    }
}

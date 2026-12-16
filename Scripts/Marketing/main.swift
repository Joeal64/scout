// Renders crisp marketing images and the promo-video frames from Scout's real look.
// Built together with App/Sources (minus main.swift) by Scripts/make_marketing.sh.
// Usage: marketing shots <outdir>   |   marketing video <framesdir>
import SwiftUI
import AppKit

// ---------- sample data (public roles; example deadlines) ----------
let sampleRoles: [Role] = [
    Role(company: "Stripe", title: "Software Engineer, New Grad", location: "Dublin", url: "", note: "via Greenhouse · starts 2027", source: nil, why: ["Title mentions \"new grad\" and \"software\"", "In Dublin"]),
    Role(company: "Palantir", title: "Software Engineer, New Grad – Infrastructure", location: "London", url: "", note: "via Lever", source: nil, why: ["Title mentions \"new grad\" and \"software\"", "In London"]),
    Role(company: "Databricks", title: "Software Engineer – New Grad (2027 Start)", location: "London", url: "", note: "via Greenhouse", source: nil, why: ["Title mentions \"new grad\" and \"software\"", "In London"], flags: ["Graduation window: \"graduate between autumn 2026\""]),
]
let sampleDeadlines: [(String, String, Int)] = [("Example Co", "Online coding assessment", 2), ("Example Bank", "Graduate programme application", 8)]
let sampleRuled: [(String, String, String)] = [("Senior Platform Engineer", "Example Ltd · Dublin", "Asks for 5+ years of experience"),
                                               ("Graduate Developer", "Example GmbH · Munich", "Not in your locations")]

let navy = Color(white: 0.04), navy2 = Color(white: 0.13)
let orange = Color(white: 0.72), ivory = Color(white: 0.96)      // "orange" is the soft highlight, now grey to match the icon
let winBG = Color(red: 0.12, green: 0.12, blue: 0.13), sideBG = Color(red: 0.15, green: 0.15, blue: 0.16)
let line = Color.white.opacity(0.08), sub = Color.white.opacity(0.55)

func ease(_ t: Double) -> Double { let x = max(0, min(1, t)); return x < 0.5 ? 4*x*x*x : 1 - pow(-2*x + 2, 3) / 2 }
func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a) / (b - a)) }

// ---------- building blocks ----------
struct TrailGlyph: View {
    var size: CGFloat = 16; var color: Color = .white
    var body: some View {
        Path { p in
            let k = size / 16
            func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: (16 - y) * k) }
            p.move(to: q(2.6, 2.4)); p.addLine(to: q(8.3, 2.4))
            p.addArc(center: q(8.3, 5.1), radius: 2.7 * k, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
            p.addLine(to: q(5.6, 7.8))
            p.addArc(center: q(5.6, 10.5), radius: 2.7 * k, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: q(8.6, 13.2))
        }.stroke(color, style: StrokeStyle(lineWidth: size * 0.13, lineCap: .round))
            .overlay(alignment: .topLeading) { Circle().fill(color).frame(width: size * 0.3, height: size * 0.3).offset(x: size * 0.645, y: size * 0.025) }
            .frame(width: size, height: size)
    }
}
struct AppIcon: View {
    var size: CGFloat
    var body: some View { Image(nsImage: NSImage(contentsOfFile: CommandLine.arguments[3]) ?? NSImage()).resizable().interpolation(.high).frame(width: size, height: size) }
}
struct TrafficLights: View {
    var body: some View { HStack(spacing: 8) { ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 12, height: 12) } } }
}
struct SidebarMock: View {
    var selected: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TrafficLights().padding(.bottom, 18)
            ForEach([("Today", "sunrise"), ("Applications", "briefcase"), ("Assessments", "calendar"), ("Application Kit", "person.text.rectangle"), ("Ask agent", "terminal"), ("History", "clock.arrow.circlepath"), ("Setup", "checklist"), ("AI", "sparkles")], id: \.0) { n, i in
                HStack(spacing: 9) { Image(systemName: i).frame(width: 18); Text(n).font(.system(size: 13.5)) ; Spacer() }
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(n == selected ? Color.white.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 7))
            }
            Spacer()
            HStack(spacing: 9) { Image(systemName: "gearshape").frame(width: 18); Text("Settings").font(.system(size: 13.5)) }.padding(.horizontal, 10)
        }.padding(16).frame(width: 210).frame(maxHeight: .infinity).background(sideBG)
    }
}
struct Bar: View {
    var fraction: Double; var label: String; var done = false
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.10))
                Capsule().fill(done ? AnyShapeStyle(Color.green.opacity(0.85)) : AnyShapeStyle(LinearGradient(colors: [Color(white: 0.55), Color(white: 0.9)], startPoint: .leading, endPoint: .trailing)))
                    .frame(width: max(g.size.height, g.size.width * fraction))
                Text(label).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundColor(.white).frame(maxWidth: .infinity)
            }
        }.frame(height: 22)
    }
}
struct RoleRow: View {
    var r: Role
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(r.title ?? "").font(.system(size: 15, weight: .semibold))
                Text(r.company ?? "").font(.system(size: 13.5))
                HStack(spacing: 6) { Image(systemName: "mappin"); Text(r.location ?? "") }.font(.system(size: 12.5)).foregroundColor(sub)
                Text(r.note ?? "").font(.system(size: 11.5)).foregroundColor(sub)
                if let w = r.why { Label(w.joined(separator: " · "), systemImage: "checkmark.seal").font(.system(size: 12.5)).foregroundColor(ivory.opacity(0.8)) }
                if let f = r.flags?.first { Label(f, systemImage: "exclamationmark.triangle").font(.system(size: 12.5)).foregroundColor(.orange) }
            }
            Spacer()
            HStack(spacing: 8) {
                Text("Company & recruiter").font(.system(size: 12.5)).padding(.horizontal, 10).padding(.vertical, 5).background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                Text("Apply ↗").font(.system(size: 12.5, weight: .semibold)).foregroundColor(navy).padding(.horizontal, 12).padding(.vertical, 5).background(ivory, in: RoundedRectangle(cornerRadius: 6))
            }
        }.padding(.vertical, 12).overlay(alignment: .bottom) { Rectangle().fill(line).frame(height: 1) }
    }
}
struct DeadlineMock: View {
    var company: String; var what: String; var days: Int
    var body: some View {
        let c: Color = days <= 2 ? .red : days <= 7 ? .orange : .gray
        HStack(spacing: 12) {
            Text("\(days)d").font(.system(size: 12, weight: .heavy)).foregroundColor(c).frame(width: 58, height: 28).background(c.opacity(0.16), in: RoundedRectangle(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 2) { Text(company).font(.system(size: 14, weight: .semibold)); Text(what).font(.system(size: 12.5)).foregroundColor(sub) }
            Spacer()
            Text("Open link ↗   View invitation ↗").font(.system(size: 12)).foregroundColor(ivory)
        }.padding(.vertical, 9).overlay(alignment: .bottom) { Rectangle().fill(line).frame(height: 1) }
    }
}

// ---------- the Today page (animated by t in 0...1 for each part) ----------
struct TodayMock: View {
    var idle = false              // before a scan
    var scan: Double = 1          // progress 0…1
    var reveal: Double = 1        // results appearing 0…1
    var ruled: Double = 1         // ruled-out section 0…1
    var body: some View {
        HStack(spacing: 0) {
            SidebarMock(selected: "Today")
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) { Text("Today").font(.system(size: 28, weight: .bold)); Text("Monday, 14 December").foregroundColor(sub) }
                    Spacer()
                    Label(idle ? "Run Scan" : scan < 1 ? "Scanning…" : "Run Scan Again", systemImage: idle ? "play.fill" : scan < 1 ? "clock" : "arrow.clockwise").font(.system(size: 14, weight: .semibold))
                        .foregroundColor(navy).padding(.horizontal, 14).padding(.vertical, 8).background(ivory.opacity(scan < 1 && !idle ? 0.5 : 1), in: RoundedRectangle(cornerRadius: 8))
                }.padding(.horizontal, 28).padding(.vertical, 20)
                Rectangle().fill(line).frame(height: 1)
                VStack(alignment: .leading, spacing: 18) {
                    if idle { Text("Run a scan to check your job boards.").foregroundColor(sub) } else if scan < 1 {
                        VStack(alignment: .leading, spacing: 10) { HStack { Text("Reading Stripe listings").bold(); Spacer(); Text("Pause"); Text("Stop").foregroundColor(.red) }
                            Text("Postings and matches update as each board finishes").foregroundColor(sub)
                             Bar(fraction: scan, label: "\(Int(scan * 100))%") }
                    } else {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(.green).font(.system(size: 20))
                            Text("Finished · 3 new roles").font(.system(size: 15, weight: .semibold))
                            Spacer()
                            Text("View report").font(.system(size: 12.5)).padding(.horizontal, 10).padding(.vertical, 5).background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                        }.padding(12).background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Apply (3 new)").font(.system(size: 17, weight: .bold))
                            ForEach(Array(sampleRoles.enumerated()), id: \.offset) { i, r in
                                let a = 0.3 + Double(i) * 0.15
                                RoleRow(r: r).opacity(seg(reveal, a, a + 0.3)).offset(y: 16 * (1 - seg(reveal, a, a + 0.3)))
                            }
                        }
                        if ruled > 0 {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("Ruled out (2)", systemImage: "line.3.horizontal.decrease.circle").font(.system(size: 17, weight: .bold))
                                ForEach(Array(sampleRuled.enumerated()), id: \.offset) { i, x in
                                    HStack(alignment: .top, spacing: 10) {
                                        Image(systemName: "xmark.circle").foregroundColor(sub)
                                        VStack(alignment: .leading, spacing: 2) { Text(x.0).font(.system(size: 13.5, weight: .semibold)); Text(x.1).font(.system(size: 12)).foregroundColor(sub); Text(x.2).font(.system(size: 12)).foregroundColor(.orange) }
                                        Spacer(); Text("View ↗").font(.system(size: 12)).foregroundColor(ivory)
                                    }.opacity(seg(ruled, Double(i) * 0.3, Double(i) * 0.3 + 0.5))
                                }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }.padding(.horizontal, 28).padding(.top, 20)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(winBG)
        }
        .frame(width: 1060, height: 900).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12)))
        .shadow(color: .black.opacity(0.45), radius: 40, y: 20)
        .foregroundColor(ivory).environment(\.colorScheme, .dark)
    }
}

struct DetailMock: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                TrafficLights().padding(.bottom, 8)
                Text("Software Engineer, New Grad").font(.system(size: 22, weight: .bold))
                Text("Stripe · Dublin").foregroundColor(sub)
                HStack(spacing: 0) {
                    ForEach(["Apply", "About Company", "Contact Recruiter"], id: \.self) { t in
                        Text(t).font(.system(size: 12.5, weight: t == "Contact Recruiter" ? .semibold : .regular)).frame(maxWidth: .infinity).padding(.vertical, 5)
                            .background(t == "Contact Recruiter" ? Color.white.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                }.padding(3).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8)).padding(.top, 8)
            }.padding(22)
            Rectangle().fill(line).frame(height: 1)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack { Text("Recruiter name").font(.system(size: 15, weight: .semibold)); Text("unconfirmed").font(.system(size: 10.5, weight: .semibold)).foregroundColor(.orange).padding(.horizontal, 7).padding(.vertical, 2).background(Color.orange.opacity(0.18), in: Capsule()) }
                        Text("Early Careers Recruiter").foregroundColor(sub).font(.system(size: 13))
                    }
                    Spacer(); Text("Open profile ↗").font(.system(size: 12.5)).padding(.horizontal, 10).padding(.vertical, 5).background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                }.padding(12).background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
                Text("Project ideas to show you're a fit").font(.system(size: 15, weight: .semibold))
                ForEach([("Payments webhook tester", "A small tool that replays test webhooks and shows retries.", "3–4 hours"),
                         ("Fraud-flag dashboard", "Flags odd test transactions with a simple rule set.", "4–5 hours")], id: \.0) { p in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack { Text(p.0).font(.system(size: 13.5, weight: .semibold)); Spacer(); Text(p.2).font(.system(size: 11.5)).foregroundColor(sub) }
                        Text(p.1).font(.system(size: 12.5)).foregroundColor(sub)
                    }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                }
                Text("Message draft (you send it yourself)").font(.system(size: 13, weight: .semibold))
                Text("Hi, I've applied for the New Grad role in Dublin and built a small webhook tester to learn your API: [your project link]. Would love to hear what the team works on.")
                    .font(.system(size: 12.5)).padding(10).background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
            }.padding(22)
            Spacer(minLength: 0)
        }
        .frame(width: 560, height: 640).background(winBG).clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.12)))
        .shadow(color: .black.opacity(0.45), radius: 40, y: 20)
        .foregroundColor(ivory).environment(\.colorScheme, .dark)
    }
}

struct MenuBarMock: View {
    var percent: Int?; var done = false
    var body: some View {
        HStack(spacing: 18) {
            Spacer()
            HStack(spacing: 6) {
                TrailGlyph(size: 16)
                Text(done ? "✓" : percent.map { "\($0)%" } ?? "").font(.system(size: 14, weight: .medium).monospacedDigit())
            }.padding(.horizontal, 8).padding(.vertical, 3).background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
            Image(systemName: "wifi"); Image(systemName: "battery.100"); Text("Mon 14 Dec  08:01").font(.system(size: 14, weight: .medium))
        }.foregroundColor(.white).padding(.horizontal, 22).frame(height: 34).background(Color.black.opacity(0.35))
    }
}

struct Backdrop<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            LinearGradient(colors: [navy2, navy], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [orange.opacity(0.16), .clear], center: .init(x: 0.75, y: 0.05), startRadius: 10, endRadius: 900)
            content
        }
    }
}

struct Caption: View {
    var title: String; var subtitle: String = ""; var opacity: Double = 1
    var body: some View {
        VStack(spacing: 8) {
            Text(title).font(.system(size: 46, weight: .bold)).foregroundColor(ivory)
            if !subtitle.isEmpty { Text(subtitle).font(.system(size: 24)).foregroundColor(orange) }
        }.opacity(opacity).offset(y: 10 * (1 - opacity))
    }
}

struct FeatureMock: View {
    let index:Int
    let titles = ["Company lists", "Who runs the scan?", "AI"]
    let rows = [
        [("Ireland", "11 boards"), ("Big tech", "38 boards"), ("AI companies", "24 boards"), ("Simplify new-grad list", "Optional")],
        [("No AI", "Use my filters"), ("Claude Code", "Use my plan"), ("Codex", "Use my plan")],
        [("Claude Code", "Signed in"), ("Codex", "Signed in"), ("Recent requests", "Example scan"), ("Run the scan", "1.2k tokens · 18 s")]
    ]
    var body: some View {
        HStack(spacing:0) {
            SidebarMock(selected:index == 2 ? "AI" : "Settings")
            VStack(alignment:.leading,spacing:22) {
                Text(titles[index]).font(.system(size:30,weight:.bold))
                ForEach(rows[index],id:\.0) { row in
                    HStack {
                        Text(row.0).bold()
                        Spacer()
                        Text(row.1).foregroundColor(sub)
                    }.padding(16).background(Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:9))
                }
                Text(["Choose the lists you want Scout to check.", "You can change this in Settings.", "Example activity. Your plan limits still apply."][index]).foregroundColor(sub)
                Spacer()
            }.padding(36).font(.system(size:19))
        }.frame(width:920,height:510).background(winBG).foregroundColor(ivory).clipShape(RoundedRectangle(cornerRadius:16))
    }
}

// ---------- video timeline (seconds) ----------
func videoFrame(_ s: Double) -> some View {
    Backdrop {
        ZStack {
            // 0–3.2: logo intro
            if s < 3.4 {
                let a = seg(s, 0.2, 1.2), out = 1 - seg(s, 2.7, 3.3)
                VStack(spacing: 22) {
                    AppIcon(size: 220).scaleEffect(0.85 + 0.15 * a)
                    Caption(title: "Scout", subtitle: "Fresh job openings every morning", opacity: seg(s, 0.8, 1.8))
                }.opacity(a * out)
            }
            // 3–8.5: menu bar counting up
            if s >= 3 && s < 8.8 {
                let inA = seg(s, 3.0, 3.6), out = 1 - seg(s, 8.2, 8.8)
                let pct = Int(100 * seg(s, 4.0, 7.2))
                VStack(spacing: 0) {
                    MenuBarMock(percent: pct, done: s > 7.4).offset(y: -40 * (1 - inA))
                    Spacer()
                    Caption(title: "It checks the job boards for you", subtitle: "once a day, as soon as you open your Mac", opacity: seg(s, 3.5, 4.3))
                    Spacer()
                }.opacity(out)
            }
            // 8.5–17: Today window, scan finishing, results arriving, ruled out
            if s >= 8.5 && s < 17.4 {
                let inA = seg(s, 8.5, 9.3), out = 1 - seg(s, 16.8, 17.4)
                let scan = seg(s, 9.3, 11.0), reveal = seg(s, 11.2, 13.4), ruled = seg(s, 13.8, 15.2)
                VStack(spacing: -40) {
                    Caption(title: s < 13.6 ? "Only what's new, with links" : "And what it ruled out, and why", opacity: 1)
                        .scaleEffect(0.8)
                    TodayMock(scan: scan < 1 ? scan : 1, reveal: reveal, ruled: ruled).scaleEffect(0.78)
                }.opacity(inA * out).offset(y: 40 * (1 - inA))
            }
            if s >= 17.4 && s < 26.4 {
                let t = s - 17.4, index = min(2,Int(t/3)), time = t.truncatingRemainder(dividingBy:3)
                VStack(spacing:50) {
                    Caption(title:["Pick the companies you care about", "Choose how to review matches", "See what each request used"][index])
                    FeatureMock(index:index)
                }.opacity(seg(time,0,0.25)*(1-seg(time,2.7,3)))
            }
            if s >= 26.4 {
                let a = seg(s, 26.4, 27.1)
                VStack(spacing: 20) {
                    AppIcon(size: 160)
                    Caption(title: "Download Scout. It's free.", subtitle: "Open source · no account · made for Mac", opacity: a)
                }.opacity(a)
            }
        }
    }.frame(width: 1920, height: 1080)
}

// ---------- rendering ----------
@MainActor func png<V: View>(_ v: V, _ path: String, scale: CGFloat) {
    let r = ImageRenderer(content: v); r.scale = scale
    guard let img = r.nsImage, let t = img.tiffRepresentation, let rep = NSBitmapImageRep(data: t),
          let data = rep.representation(using: .png, properties: [:]) else { print("render failed", path); return }
    try? data.write(to: URL(fileURLWithPath: path))
}

MainActor.assumeIsolated {
    let mode = CommandLine.arguments[1], out = CommandLine.arguments[2]
    try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
    if mode == "shots" {
        for (i,key) in ["companies","review","ai"].enumerated() {
            png(Backdrop { FeatureMock(index:i) }.frame(width:1080,height:680),out + "/" + key + ".png",scale:2)
        }
        png(Backdrop { TodayMock().padding(60) }.frame(width: 1180, height: 1020), out + "/today.png", scale: 2)
        png(Backdrop { DetailMock().padding(50) }.frame(width: 660, height: 740), out + "/detail.png", scale: 2)
        png(Backdrop { VStack { MenuBarMock(percent: 64); Spacer() } }.frame(width: 900, height: 120), out + "/menubar.png", scale: 2)
        png(Backdrop { TodayMock(scan: 0.64, reveal: 0, ruled: 0).padding(60) }.frame(width: 1180, height: 1020), out + "/scanning.png", scale: 2)
    } else if mode == "setup" {
        // marketing setup <framesdir> <icon> : one folder of frames per clip
        for c in setupClips {
            let dir = out + "/" + c.name
            try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
            for i in 0..<Int(24 * c.seconds) { autoreleasepool { png(setupFrame(c.name, Double(i) / 24), String(format: "%@/f%04d.png", dir, i), scale: 1.5) } }
        }
    } else {
        let fps = 30.0, seconds = 30.0
        for i in 0..<Int(fps * seconds) {
            png(videoFrame(Double(i) / fps), String(format: "%@/f%04d.png", out, i), scale: 1)
        }
    }
}

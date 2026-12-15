// The four short setup clips: opening Scout, connecting an AI, adding the extension, running a scan.
// Drawn rather than recorded, so nobody's accounts or files appear. Shown in the app's Setup page and on the website.
import SwiftUI

let setupClips: [(name: String, seconds: Double)] = [("open", 13), ("agent", 16), ("extension", 17), ("scan", 13)]
private let cream = Color(white: 0.965), dark = Color(white: 0.12), faint = Color(white: 0.45)

private struct Pointer: View {
    var at: CGPoint; var click: Double      // click: 0…1 ring
    var body: some View {
        ZStack {
            Circle().stroke(Color.gray, lineWidth: 3).frame(width: 18 + 34 * click, height: 18 + 34 * click).opacity(click > 0 && click < 1 ? 1 - click : 0)
            Image(systemName: "cursorarrow").font(.system(size: 26, weight: .medium)).foregroundColor(.black)
                .shadow(color: .white, radius: 1).shadow(color: .black.opacity(0.3), radius: 2, y: 1).offset(x: 6, y: 9)
        }.position(at)
    }
}
/// Moves between points and clicks on arrival. Each stop is (arrive at, point).
private func pointer(_ t: Double, _ stops: [(Double, CGPoint)]) -> Pointer {
    var at = stops[0].1, click = 0.0
    for (i, s) in stops.enumerated() where i > 0 {
        let k = seg(t, s.0 - 0.9, s.0), from = stops[i - 1].1
        if t >= s.0 - 0.9 { at = CGPoint(x: from.x + (s.1.x - from.x) * k, y: from.y + (s.1.y - from.y) * k) }
        if t >= s.0 && t < s.0 + 0.5 { click = (t - s.0) / 0.5 }
    }
    return Pointer(at: at, click: click)
}
private struct Win<C: View>: View {
    var title: String; var night = false; var w: CGFloat; var h: CGFloat
    @ViewBuilder var content: C
    var body: some View {
        VStack(spacing: 0) {
            ZStack { HStack { TrafficLights(); Spacer() }; Text(title).font(.system(size: 14, weight: .semibold)) }.padding(.horizontal, 14).frame(height: 38)
                .background(night ? Color(white: 0.2) : Color(white: 0.91))
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(night ? Color(white: 0.1) : cream)
        }.foregroundColor(night ? ivory : dark).frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.25))).shadow(color: .black.opacity(0.4), radius: 24, y: 12)
    }
}
private struct Btn: View {
    var t: String; var main = false
    var body: some View {
        Text(t).font(.system(size: 14, weight: .medium)).foregroundColor(main ? .white : dark).padding(.horizontal, 14).padding(.vertical, 6)
            .background(main ? Color(white: 0.1) : Color.white, in: RoundedRectangle(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.black.opacity(main ? 0 : 0.18)))
    }
}
private struct Frame<C: View>: View {
    var caption: String
    @ViewBuilder var content: C
    var body: some View {
        Backdrop {
            ZStack(alignment: .topLeading) {
                content
                Text(caption).font(.system(size: 25, weight: .semibold)).foregroundColor(ivory)
                    .frame(width: 960, height: 60).position(x: 480, y: 560)
            }.frame(width: 960, height: 600)
        }.frame(width: 960, height: 600).clipped()
    }
}
private func show(_ on: Bool) -> Double { on ? 1 : 0 }
private func typed(_ s: String, _ p: Double) -> String { String(s.prefix(Int(Double(s.count) * max(0, min(1, p))))) }

private func openClip(_ t: Double) -> some View {
    Frame(caption: t < 2.6 ? "1. Open Scout from Applications" : t < 5 ? "2. Click Done on the warning" : t < 9.4 ? "3. System Settings → Privacy & Security" : "4. That's it. You only do this once") {
        ZStack(alignment: .topLeading) {
            Win(title: "Applications", w: 560, h: 330) {
                HStack(spacing: 60) {
                    VStack { RoundedRectangle(cornerRadius: 16).fill(Color.gray.opacity(0.25)).frame(width: 84, height: 84); Text("Notes") }
                    VStack { AppIcon(size: 84); Text("Scout") }
                    VStack { RoundedRectangle(cornerRadius: 16).fill(Color.gray.opacity(0.25)).frame(width: 84, height: 84); Text("Photos") }
                }.font(.system(size: 14)).frame(maxWidth: .infinity, maxHeight: .infinity)
            }.position(x: 480, y: 270).opacity(show(t < 5))
            VStack(spacing: 12) {
                AppIcon(size: 56); Text("“Scout” Not Opened").font(.system(size: 17, weight: .bold))
                Text("Apple could not verify “Scout”.").font(.system(size: 14)).foregroundColor(faint)
                HStack { Btn(t: "Move to Bin"); Btn(t: "Done", main: true) }
            }.foregroundColor(dark).padding(24).frame(width: 320).background(cream, in: RoundedRectangle(cornerRadius: 16)).shadow(radius: 24)
                .position(x: 480, y: 270).opacity(show(t >= 2.7 && t < 5))
            Win(title: "Privacy & Security", w: 640, h: 360) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Security").font(.system(size: 20, weight: .bold))
                    Text("Allow applications from: App Store & Known Developers").font(.system(size: 15)).foregroundColor(faint)
                    Divider()
                    HStack {
                        Text("“Scout” was blocked to protect your Mac.").font(.system(size: 15)); Spacer(); Btn(t: "Open Anyway")
                    }.padding(12).background(orange.opacity(0.10 + 0.12 * seg(t, 6, 6.6)), in: RoundedRectangle(cornerRadius: 8))
                }.padding(26)
            }.position(x: 480, y: 270).opacity(show(t >= 5 && t < 9.4))
            TodayMock(scan: 1, reveal: 1, ruled: 1).scaleEffect(0.54).frame(width: 960, height: 520).opacity(seg(t, 9.4, 10)).position(x: 480, y: 268)
            pointer(t, [(0, CGPoint(x: 760, y: 470)), (2.0, CGPoint(x: 480, y: 260)), (4.4, CGPoint(x: 548, y: 358)), (8.4, CGPoint(x: 728, y: 283)), (13, CGPoint(x: 800, y: 480))]).opacity(show(t < 9.6))
        }
    }
}

private func agentClip(_ t: Double) -> some View {
    let command = "curl -fsSL https://claude.ai/install.sh | bash"
    return Frame(caption: t < 3 ? "1. In Scout, open Setup and copy the command" : t < 8 ? "2. Paste it into Terminal and press Return" : t < 11 ? "3. Back in Scout, click Sign in" : t < 13.6 ? "4. Sign in in your browser" : "5. Scout shows Ready") {
        ZStack(alignment: .topLeading) {
            Win(title: "Scout", night: true, w: 660, h: 330) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Connect an AI").font(.system(size: 22, weight: .bold))
                    if t < 8 {
                        Text("Open Terminal, paste this and press Return.").foregroundColor(sub)
                        HStack { Text(command).font(.system(size: 15, design: .monospaced)); Spacer(); Btn(t: t > 2.1 ? "Copied" : "Copy") }
                            .padding(12).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
                    } else {
                        HStack {
                            VStack(alignment: .leading, spacing: 6) { Text("Claude Code").font(.system(size: 18, weight: .semibold)); Text("Installed").foregroundColor(sub) }
                            Spacer()
                            if t > 13.6 { Label("Ready", systemImage: "checkmark.circle.fill").foregroundColor(.green).font(.system(size: 18, weight: .semibold)) }
                            else { Label("Signed out", systemImage: "exclamationmark.circle").foregroundColor(.orange) }
                        }.padding(16).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
                        if t <= 13.6 { Btn(t: "Sign in", main: true) }
                    }
                }.font(.system(size: 16)).padding(28)
            }.position(x: 480, y: 270).opacity(show(t < 3 || (t >= 8 && t < 11) || t >= 13.6))
            Win(title: "Terminal", night: true, w: 700, h: 330) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("% " + typed(command, (t - 3.5) / 0.6) + (t < 5 && Int(t * 2) % 2 == 0 ? "▌" : ""))
                    if t > 5.2 { Text("Installing…").foregroundColor(sub) }
                    if t > 6.6 { Text("Installed").foregroundColor(.green); Text("% ▌") }
                }.font(.system(size: 17, design: .monospaced)).padding(24)
            }.position(x: 480, y: 270).opacity(show(t >= 3 && t < 8))
            Win(title: "Sign in", w: 560, h: 330) {
                VStack(spacing: 20) {
                    Text("Sign in to Claude").font(.system(size: 22, weight: .bold))
                    Text("Scout never sees your password.").foregroundColor(faint)
                    Btn(t: "Allow", main: true)
                }.font(.system(size: 16)).frame(maxWidth: .infinity, maxHeight: .infinity)
            }.position(x: 480, y: 270).opacity(show(t >= 11 && t < 13.6))
            pointer(t, [(0, CGPoint(x: 560, y: 470)), (2.0, CGPoint(x: 742, y: 246)), (9.9, CGPoint(x: 220, y: 316)), (12.8, CGPoint(x: 480, y: 340)), (16, CGPoint(x: 700, y: 470))]).opacity(show(t < 3 || t >= 8))
        }
    }
}

private func extensionClip(_ t: Double) -> some View {
    Frame(caption: t < 3 ? "1. In Scout, click Show extension folder" : t < 5.4 ? "2. Click Open Chrome extensions" : t < 8 ? "3. Turn on Developer mode" : t < 10.2 ? "4. Click Load unpacked" : t < 13 ? "5. Choose the ScoutExtension folder" : "6. Pin Scout from the puzzle icon") {
        ZStack(alignment: .topLeading) {
            Win(title: "Scout", night: true, w: 600, h: 330) {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Add the browser extension").font(.system(size: 22, weight: .bold))
                    Text("1. Show the extension folder"); Btn(t: "Show extension folder")
                    Text("2. Open your browser's extensions page"); Btn(t: "Open Chrome extensions")
                }.font(.system(size: 16)).padding(26)
            }.position(x: 480, y: 270).opacity(show(t < 5.4))
            Win(title: "Extensions", w: 760, h: 400) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text("Extensions").font(.system(size: 22, weight: .bold)); Spacer()
                        Text("Developer mode").font(.system(size: 15))
                        Capsule().fill(t > 7.2 ? Color(white: 0.15) : Color.gray.opacity(0.4)).frame(width: 42, height: 24)
                            .overlay(Circle().fill(.white).frame(width: 18, height: 18).offset(x: t > 7.2 ? 9 : -9))
                    }
                    if t > 7.2 { HStack { Btn(t: "Load unpacked"); Btn(t: "Pack extension"); Btn(t: "Update") } }
                    if t > 13 {
                        HStack(spacing: 14) {
                            AppIcon(size: 48)
                            VStack(alignment: .leading, spacing: 4) { Text("Scout").font(.system(size: 17, weight: .semibold)); Text("Fills in your contact details").foregroundColor(faint) }
                            Spacer()
                            Capsule().fill(Color(white: 0.15)).frame(width: 36, height: 20).overlay(Circle().fill(.white).frame(width: 15, height: 15).offset(x: 8))
                        }.padding(16).frame(width: 440).background(Color.white, in: RoundedRectangle(cornerRadius: 10)).shadow(color: .black.opacity(0.12), radius: 6)
                    }
                }.font(.system(size: 15)).padding(26)
            }.position(x: 480, y: 270).opacity(show(t >= 5.4))
            HStack(spacing: 12) {
                if t > 15.6 { AppIcon(size: 22) }
                Image(systemName: "puzzlepiece.extension").font(.system(size: 18)).foregroundColor(t > 15.2 ? dark : faint)
            }.frame(width: 80, alignment: .trailing).position(x: 800, y: 89).opacity(show(t >= 5.4))
            Win(title: "Choose a folder", w: 440, h: 240) {
                VStack(alignment: .leading, spacing: 14) {
                    Label("ScoutExtension", systemImage: "folder.fill").font(.system(size: 17)).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.black.opacity(t > 11.4 ? 0.18 : 0), in: RoundedRectangle(cornerRadius: 6))
                    Spacer(); HStack { Spacer(); Btn(t: "Cancel"); Btn(t: "Select", main: true) }
                }.padding(18)
            }.position(x: 480, y: 290).opacity(show(t >= 10.2 && t < 13))
            pointer(t, [(0, CGPoint(x: 700, y: 470)), (2.2, CGPoint(x: 300, y: 250)), (4.7, CGPoint(x: 310, y: 350)), (7.1, CGPoint(x: 812, y: 148)), (9.5, CGPoint(x: 178, y: 200)), (11.3, CGPoint(x: 400, y: 248)), (12.4, CGPoint(x: 650, y: 378)), (15.1, CGPoint(x: 828, y: 92)), (17, CGPoint(x: 700, y: 470))])
        }
    }
}

private func scanClip(_ t: Double) -> some View {
    let scan = seg(t, 2.2, 6.4)
    return Frame(caption: t < 2.2 ? "1. Click Run Scan" : t < 6.6 ? "2. Scout reads each job board" : t < 10 ? "3. New roles show up with links" : "4. Check what it ruled out, and why") {
        ZStack(alignment: .topLeading) {
            TodayMock(idle: t < 1.8, scan: t < 2.2 ? 0 : min(scan, 0.999) + (t > 6.6 ? 1 : 0), reveal: seg(t, 6.6, 8.6), ruled: seg(t, 10, 11)).scaleEffect(0.56).frame(width: 960, height: 530).position(x: 480, y: 272)
            pointer(t, [(0, CGPoint(x: 560, y: 440)), (1.7, CGPoint(x: 705, y: 64)), (4, CGPoint(x: 800, y: 470)), (13, CGPoint(x: 800, y: 470))]).opacity(show(t < 6.6))
        }
    }
}

@ViewBuilder func setupFrame(_ name: String, _ t: Double) -> some View {
    switch name {
    case "open": openClip(t)
    case "agent": agentClip(t)
    case "extension": extensionClip(t)
    default: scanClip(t)
    }
}

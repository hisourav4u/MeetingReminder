import AppKit
import SwiftUI

class AirplaneOverlayWindow: NSPanel {

    private static let catchphrases = [
        "YOU BETTER WIND UP!",
        "ABANDON ALL TABS!",
        "STOP DOOMSCROLLING!",
        "CLOSE SLACK & LOOK BUSY!",
        "WRAP IT UP, LEGEND!",
        "YES, THIS MEANS YOU!",
        "PUT DOWN THAT COFFEE!",
        "LOOK ALIVE OUT THERE!",
        "MEETING OR BUST!",
        "NO MORE EXCUSES!",
    ]

    private static let alertSounds = ["Funk", "Submarine", "Hero", "Blow"]

    static func show(for event: CalendarEvent) {
        // Play a random funny sound
        if let sound = NSSound(named: NSSound.Name(alertSounds.randomElement()!)) {
            sound.volume = 0.7
            sound.play()
        }

        guard let screen = NSScreen.main else { return }

        let h: CGFloat = 140
        let frame = NSRect(
            x: screen.frame.minX,
            y: screen.frame.midY - h / 2,
            width: screen.frame.width,
            height: h
        )

        let panel = AirplaneOverlayWindow(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.level              = NSWindow.Level(rawValue: Int(NSWindow.Level.screenSaver.rawValue) + 1)
        panel.backgroundColor    = .clear
        panel.isOpaque           = false
        panel.hasShadow          = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isFloatingPanel    = true

        let catchphrase = catchphrases.randomElement()!
        let hostingView = NSHostingView(rootView: AirplaneAnimationView(event: event, catchphrase: catchphrase))
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = CGColor.clear
        panel.contentView = hostingView

        panel.orderFrontRegardless()

        DispatchQueue.main.asyncAfter(deadline: .now() + 18) {
            panel.close()
        }
    }

    override var canBecomeKey: Bool  { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Main animation view

struct AirplaneAnimationView: View {
    let event: CalendarEvent
    let catchphrase: String

    @State private var xPos: CGFloat        = -600
    @State private var wavePhase: Double    = 0
    @State private var verticalBob: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .center, spacing: 0) {
                // Banner trails behind — right edge attaches to rope
                wavingBanner

                // Tow rope — slight droop
                Canvas { ctx, size in
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: size.height / 2))
                    path.addQuadCurve(
                        to: CGPoint(x: size.width, y: size.height / 2),
                        control: CGPoint(x: size.width / 2, y: size.height / 2 + 8)
                    )
                    ctx.stroke(path, with: .color(.white.opacity(0.9)), lineWidth: 2)
                }
                .frame(width: 50, height: 22)

                // Realistic airplane at the front
                RealisticAirplaneView()
            }
            .fixedSize()
            .position(x: xPos, y: geo.size.height / 2 + verticalBob)
            .onAppear {
                xPos = -600
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    wavePhase = .pi * 2
                }
                withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) {
                    verticalBob = 6
                }
                DispatchQueue.main.async {
                    // ~11-12 s visible on a typical screen
                    withAnimation(.linear(duration: 17)) {
                        xPos = geo.size.width + 600
                    }
                }
            }
        }
        .background(Color.clear)
    }

    // MARK: - Banner

    private var wavingBanner: some View {
        ZStack {
            // Smoke residue drifting behind the banner's free trailing end
            SmokeTrailView()
                .offset(x: -260)
                .allowsHitTesting(false)

            WavingBannerShape(phase: wavePhase)
                .fill(Color.black.opacity(0.2))
                .offset(x: 3, y: 5)
                .blur(radius: 5)

            WavingBannerShape(phase: wavePhase)
                .fill(LinearGradient(
                    colors: [
                        Color(red: 1.0, green: 0.90, blue: 0.15),
                        Color(red: 0.97, green: 0.70, blue: 0.03)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ))

            WavingBannerShape(phase: wavePhase)
                .stroke(Color(red: 0.72, green: 0.45, blue: 0.0), lineWidth: 2)

            VStack(alignment: .center, spacing: 3) {
                Text(catchphrase)
                    .font(.system(size: 12, weight: .black))
                    .foregroundColor(Color(red: 0.48, green: 0.26, blue: 0.0).opacity(0.9))
                    .tracking(1.2)
                Text(event.summary)
                    .font(.system(size: 22, weight: .black))
                    .foregroundColor(.black)
                    .lineLimit(1)
                Text(event.formattedStartTime)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.black.opacity(0.65))
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 52)
            .offset(y: waveOffsetAt(xFrac: 0.5))
        }
        .frame(width: 430, height: 84)
    }

    private func waveOffsetAt(xFrac: Double) -> CGFloat {
        let amp = CGFloat(14.0 * pow(1.0 - xFrac, 1.8))
        return amp * CGFloat(sin(xFrac * 3.0 * .pi + wavePhase))
    }
}

// MARK: - Realistic airplane (Canvas drawing, faces right, side-profile)

struct RealisticAirplaneView: View {
    var body: some View {
        Canvas { ctx, size in
            // Reference grid: 130 × 55. Scaled uniformly to fit the canvas.
            let s  = min(size.width / 130, size.height / 55)
            let dx = (size.width  - 130 * s) / 2
            let dy = (size.height -  55 * s) / 2

            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: dx + x * s, y: dy + y * s)
            }
            func rc(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: dx + x * s, y: dy + y * s, width: w * s, height: h * s)
            }

            // ── 1. Main wing (drawn first — behind fuselage) ─────────────────
            var wing = Path()
            wing.move(to: pt(83, 24))       // leading root at upper fuselage
            wing.addLine(to: pt(24, 4))     // wing tip leading edge
            wing.addLine(to: pt(17, 8))     // wing tip trailing edge
            wing.addLine(to: pt(64, 31))    // trailing root at lower fuselage
            wing.closeSubpath()
            ctx.fill(wing, with: .linearGradient(
                Gradient(colors: [Color(white: 0.92), Color(white: 0.78)]),
                startPoint: pt(60, 4), endPoint: pt(60, 31)
            ))
            ctx.stroke(wing, with: .color(Color(white: 0.50)), lineWidth: s * 0.7)

            // ── 2. Engine pod (under wing) ───────────────────────────────────
            var eng = Path()
            eng.addEllipse(in: rc(60, 30, 23, 7))
            ctx.fill(eng, with: .linearGradient(
                Gradient(colors: [Color(white: 0.55), Color(white: 0.38)]),
                startPoint: pt(71, 30), endPoint: pt(71, 37)
            ))
            ctx.stroke(eng, with: .color(Color(white: 0.28)), lineWidth: s * 0.6)
            // Engine intake dark circle
            var intake = Path()
            intake.addEllipse(in: rc(80, 31.2, 3.8, 3.8))
            ctx.fill(intake, with: .color(Color(white: 0.12)))

            // ── 3. Horizontal tail stabilizer ────────────────────────────────
            var hstab = Path()
            hstab.move(to: pt(21, 27))
            hstab.addLine(to: pt(27, 25))
            hstab.addLine(to: pt(6, 19))
            hstab.addLine(to: pt(4, 21))
            hstab.addLine(to: pt(17, 28))
            hstab.closeSubpath()
            ctx.fill(hstab, with: .color(Color(white: 0.88)))
            ctx.stroke(hstab, with: .color(Color(white: 0.50)), lineWidth: s * 0.6)

            // ── 4. Vertical tail fin ─────────────────────────────────────────
            var vfin = Path()
            vfin.move(to: pt(22, 24))
            vfin.addLine(to: pt(14, 7))    // fin tip
            vfin.addCurve(
                to: pt(9, 25),
                control1: pt(8, 9), control2: pt(8, 19)
            )
            vfin.closeSubpath()
            ctx.fill(vfin, with: .color(Color(white: 0.90)))
            ctx.stroke(vfin, with: .color(Color(white: 0.50)), lineWidth: s * 0.7)

            // ── 5. Fuselage body ─────────────────────────────────────────────
            var fuse = Path()
            fuse.move(to: pt(126, 27))     // nose tip
            // top edge — sweeps back from pointed nose to uniform cabin, tapers to tail
            fuse.addCurve(to: pt(40, 21),
                           control1: pt(126, 20), control2: pt(88, 19))
            fuse.addCurve(to: pt(9, 26),
                           control1: pt(18, 21), control2: pt(9, 23))
            fuse.addLine(to: pt(9, 28.5))  // tiny flat tail end
            // bottom edge — mirrors top
            fuse.addCurve(to: pt(40, 33),
                           control1: pt(9, 32), control2: pt(20, 33))
            fuse.addCurve(to: pt(126, 27),
                           control1: pt(88, 35), control2: pt(126, 34))
            ctx.fill(fuse, with: .linearGradient(
                Gradient(colors: [Color(white: 0.97), Color(white: 0.83)]),
                startPoint: pt(70, 19), endPoint: pt(70, 35)
            ))
            ctx.stroke(fuse, with: .color(Color(white: 0.48)), lineWidth: s * 0.8)

            // ── 6. Livery accent stripe ───────────────────────────────────────
            var stripe = Path()
            stripe.move(to: pt(112, 23.8))
            stripe.addCurve(to: pt(20, 25.0),
                             control1: pt(72, 21.2), control2: pt(40, 23.8))
            stripe.addLine(to: pt(20, 27.2))
            stripe.addCurve(to: pt(112, 26.0),
                             control1: pt(40, 26.5), control2: pt(72, 23.5))
            stripe.closeSubpath()
            ctx.fill(stripe, with: .color(Color(red: 0.08, green: 0.32, blue: 0.82).opacity(0.88)))

            // ── 7. Cabin windows ─────────────────────────────────────────────
            for i in 0..<6 {
                let wx = CGFloat(98 - i * 11)
                var win = Path()
                win.addRoundedRect(in: rc(wx, 21.8, 5.5, 4.0), cornerRadii: RectangleCornerRadii(topLeading: s * 1.3, bottomLeading: s * 1.3, bottomTrailing: s * 1.3, topTrailing: s * 1.3))
                ctx.fill(win, with: .color(Color(red: 0.70, green: 0.90, blue: 1.0)))
                ctx.stroke(win, with: .color(Color(white: 0.42)), lineWidth: s * 0.4)
            }

            // ── 8. Nose / cockpit glass ───────────────────────────────────────
            var cockpit = Path()
            cockpit.move(to: pt(126, 27))
            cockpit.addCurve(to: pt(107, 22),
                              control1: pt(120, 22), control2: pt(113, 20))
            cockpit.addLine(to: pt(107, 25.5))
            cockpit.addCurve(to: pt(126, 27),
                              control1: pt(114, 26), control2: pt(122, 27))
            ctx.fill(cockpit, with: .color(Color(red: 0.60, green: 0.84, blue: 0.98).opacity(0.80)))

            // ── 9. Wing leading-edge highlight ────────────────────────────────
            var wingHL = Path()
            wingHL.move(to: pt(83, 24))
            wingHL.addLine(to: pt(24, 4))
            ctx.stroke(wingHL, with: .color(Color(white: 0.98).opacity(0.6)), lineWidth: s * 1.2)
        }
        .frame(width: 130, height: 55)
        .shadow(color: .black.opacity(0.45), radius: 7, x: 3, y: 5)
    }
}

// MARK: - Smoke trail

struct SmokeTrailView: View {
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                let nPuffs = 12
                let cycleLen = 2.8

                for i in 0..<nPuffs {
                    // Stagger each puff evenly across one cycle
                    let phase = fmod(t * 0.85 + Double(i) * cycleLen / Double(nPuffs), cycleLen)
                    let age   = phase / cycleLen          // 0 = fresh, 1 = gone

                    // x: born at right edge (near banner notch), drifts left
                    let x = size.width * CGFloat(1.0 - age * 0.9)
                    // y: gentle vertical scatter per puff, drifts slightly up as it ages
                    let scatter = CGFloat(sin(Double(i) * 1.73 + t * 0.15)) * size.height * 0.28
                    let y = size.height * 0.5 + scatter - CGFloat(age) * 8

                    let radius  = CGFloat(3.5 + age * 24)
                    let opacity = max(0.0, 0.42 * (1.0 - age * 1.35))

                    // Draw two overlapping circles per puff for a soft blurry look
                    for scale in [1.0, 0.55] as [CGFloat] {
                        let r = radius * scale
                        ctx.fill(
                            Path(ellipseIn: CGRect(x: x - r, y: y - r,
                                                   width: r * 2, height: r * 2)),
                            with: .color(Color.white.opacity(Double(opacity) * (scale < 1 ? 0.5 : 1)))
                        )
                    }
                }
            }
        }
        .frame(width: 300, height: 80)
        .blur(radius: 3.5)
    }
}

// MARK: - Waving swallowtail banner shape

struct WavingBannerShape: Shape {
    var phase: Double

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    private let notchDepth: CGFloat  = 46
    private let maxAmplitude: CGFloat = 14
    private let nPoints               = 48

    func path(in rect: CGRect) -> Path {
        var p = Path()

        func dy(_ xFrac: Double, base: CGFloat) -> CGFloat {
            let amp = maxAmplitude * CGFloat(pow(1.0 - xFrac, 1.8))
            return base + amp * CGFloat(sin(xFrac * 3.0 * .pi + phase))
        }

        let notchTip = CGPoint(x: notchDepth, y: dy(0, base: rect.midY))
        p.move(to: notchTip)
        p.addLine(to: CGPoint(x: rect.minX, y: dy(0, base: rect.minY)))

        for i in 1...nPoints {
            let t = Double(i) / Double(nPoints)
            p.addLine(to: CGPoint(x: rect.minX + CGFloat(t) * rect.width,
                                  y: dy(t, base: rect.minY)))
        }

        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))

        for i in stride(from: nPoints, through: 0, by: -1) {
            let t = Double(i) / Double(nPoints)
            p.addLine(to: CGPoint(x: rect.minX + CGFloat(t) * rect.width,
                                  y: dy(t, base: rect.maxY)))
        }

        p.addLine(to: notchTip)
        p.closeSubpath()
        return p
    }
}

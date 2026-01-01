import SwiftUI
import Foundation

// MARK: - Main Screen (Single TimelineView: Fireworks + Tree)

struct ContentView: View {
    @State private var fireworks = FireworksSystemModel()
    @State private var startDate = Date()
    @State private var isSpinning = false

    var body: some View {
        TimelineView(.animation) { timeline in
            ZStack {
                Color.black.ignoresSafeArea()

                // Fireworks (Canvas) driven by the same timeline
                Canvas { context, size in
                    fireworks.step(
                        now: timeline.date.timeIntervalSinceReferenceDate,
                        width: size.width,
                        height: size.height
                    )
                    fireworks.draw(in: context, size: size)
                }
                .ignoresSafeArea()

                // Overlay: Title + Tree
                VStack(spacing: 0) {
                    Text("Happy New Year 2026!")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.top, 48)

                    Spacer()

                    GeometryReader { proxy in
                        let baseSize = CGSize(width: 300, height: 500)
                        let scale = min(
                            proxy.size.width / baseSize.width,
                            proxy.size.height / baseSize.height
                        )

                        VStack(spacing: 16) {
                            Text("🎄")
                                .font(.system(size: 64))

                            ChristmasTreeView(
                                now: timeline.date,
                                startDate: startDate,
                                isSpinning: isSpinning
                            )
                            .scaleEffect(scale)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .offset(y: -50)

                    Spacer()
                }
            }
        }
        .onAppear {
            startDate = Date()
            isSpinning = true
        }
    }
}

// MARK: - Fireworks System (Physics + Drawing)

enum ParticleType {
    case trail, explosion
}

struct Particle {
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat
    var vy: CGFloat
    var life: CGFloat
    var maxLife: CGFloat
    var color: Color
    var size: CGFloat
    var type: ParticleType
}

struct Firework {
    var x: CGFloat
    var y: CGFloat
    var vy: CGFloat
    var targetY: CGFloat
    var color: Color
    var exploded: Bool = false
    var particles: [Particle] = []
    var trailParticles: [Particle] = []
}

final class FireworksSystemModel {
    private var fireworks: [Firework] = []
    private var lastTime: TimeInterval?

    private let colors: [Color] = [
        Color(hexARGB: 0xFFFF7E79), // Coral
        Color(hexARGB: 0xFFFFD479), // Peach
        Color(hexARGB: 0xFFD4FB79), // Lime
        Color(hexARGB: 0xFF49FA79), // Spring Green
        Color(hexARGB: 0xFF49FCD6), // Pale Aqua
        Color(hexARGB: 0xFF4AD6FF), // Sky Blue
        Color(hexARGB: 0xFF7A81FF), // Lavender
        Color(hexARGB: 0xFFD883FF), // Purple
        .white
    ]

    func step(now: TimeInterval, width: CGFloat, height: CGFloat) {
        let dt: CGFloat
        if let last = lastTime {
            dt = CGFloat(min(max(now - last, 0.0), 0.1))
        } else {
            dt = 1.0 / 60.0
        }
        lastTime = now

        // Spawn new fireworks (Compose-like: ~0.03 chance per frame)
        if CGFloat.random(in: 0...1) < 0.03 {
            spawnFirework(width: width, height: height)
        }

        var alive: [Firework] = []
        alive.reserveCapacity(fireworks.count)

        for var f in fireworks {
            if !f.exploded {
                // Rising
                f.y += f.vy * dt
                f.vy += 50 * dt

                // Trail particles
                if CGFloat.random(in: 0...1) < 0.8 {
                    f.trailParticles.append(
                        Particle(
                            x: f.x + CGFloat.random(in: -2...2),
                            y: f.y,
                            vx: CGFloat.random(in: -10...10),
                            vy: CGFloat.random(in: 20...70),
                            life: 0.5,
                            maxLife: 0.5,
                            color: f.color.opacity(0.8),
                            size: CGFloat.random(in: 1...4),
                            type: .trail
                        )
                    )
                }

                // Explode condition
                if f.y <= f.targetY || f.vy >= 0 {
                    explode(&f)
                }
            }

            updateParticles(&f.trailParticles, dt: dt, gravity: 80)
            updateParticles(&f.particles, dt: dt, gravity: 60)

            if !(f.exploded && f.particles.isEmpty && f.trailParticles.isEmpty) {
                alive.append(f)
            }
        }

        fireworks = alive
    }

    private func spawnFirework(width: CGFloat, height: CGFloat) {
        let color = colors.randomElement() ?? .white
        let x = CGFloat.random(in: width * 0.1 ... width * 0.9)
        let vy = -CGFloat.random(in: 400...600)
        let targetY = CGFloat.random(in: height * 0.1 ... height * 0.5)

        fireworks.append(
            Firework(x: x, y: height, vy: vy, targetY: targetY, color: color)
        )
    }

    private func explode(_ f: inout Firework) {
        f.exploded = true
        let count = Int.random(in: 120...200)

        for _ in 0..<count {
            let angle = CGFloat.random(in: 0...(2 * .pi))
            let speed = CGFloat.random(in: 50...250)
            let life = CGFloat.random(in: 1.0...2.5)

            f.particles.append(
                Particle(
                    x: f.x,
                    y: f.y,
                    vx: cos(angle) * speed,
                    vy: sin(angle) * speed,
                    life: life,
                    maxLife: life,
                    color: f.color,
                    size: CGFloat.random(in: 2...6),
                    type: .explosion
                )
            )
        }
    }

    private func updateParticles(_ particles: inout [Particle], dt: CGFloat, gravity: CGFloat) {
        var out: [Particle] = []
        out.reserveCapacity(particles.count)

        for var p in particles {
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.vy += gravity * dt
            p.vx *= 0.99
            p.life -= dt

            if p.life > 0 {
                out.append(p)
            }
        }

        particles = out
    }

    func draw(in context: GraphicsContext, size: CGSize) {
        var ctx = context
        ctx.blendMode = .plusLighter

        // Trail + Rising + Explosion
        for f in fireworks {
            // Trail
            for p in f.trailParticles {
                let alpha = (p.life / p.maxLife).clamped01
                drawCircle(
                    &ctx,
                    center: CGPoint(x: p.x, y: p.y),
                    radius: p.size,
                    color: p.color.opacity(Double(alpha * 0.7))
                )
            }

            // Rising head
            if !f.exploded {
                drawCircle(
                    &ctx,
                    center: CGPoint(x: f.x, y: f.y),
                    radius: 4,
                    color: f.color
                )
            }

            // Explosion particles (glow + core)
            for p in f.particles {
                let alpha = (p.life / p.maxLife).clamped01
                let core = p.size * (0.3 + alpha * 0.7)

                // Glow
                drawCircle(
                    &ctx,
                    center: CGPoint(x: p.x, y: p.y),
                    radius: core * 2,
                    color: p.color.opacity(Double(alpha * 0.3))
                )
                // Core
                drawCircle(
                    &ctx,
                    center: CGPoint(x: p.x, y: p.y),
                    radius: core,
                    color: p.color.opacity(Double(alpha))
                )
            }
        }
    }

    private func drawCircle(_ ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let rect = CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        let path = Path(ellipseIn: rect)
        ctx.fill(path, with: .color(color))
    }
}

// MARK: - Christmas Tree (Timeline-based rotations; no onAppear trigger)

enum OrnamentType {
    case sparkle, star, dizzy, circleRed, starIcon, redEnvelope, bouquet

    var text: String {
        switch self {
        case .sparkle: return "✨"
        case .star: return "🌟"
        case .dizzy: return "💫"
        case .circleRed: return ""    // custom dot
        case .starIcon: return "⭐"
        case .redEnvelope: return "🧧"
        case .bouquet: return "💐"
        }
    }
}

struct CircleLayerData: Identifiable {
    let id = UUID()
    let diameter: CGFloat
    let strokeWidth: CGFloat
    let color: Color
    let ornamentType: OrnamentType
    let delay: Double   // seconds
    let yOffset: CGFloat
}

struct ChristmasTreeView: View {
    let now: Date
    let startDate: Date
    let isSpinning: Bool

    private let layers: [CircleLayerData] = [
        CircleLayerData(diameter: 20,  strokeWidth: 1, color: Color(hexARGB: 0xFFFF7E79), ornamentType: .sparkle,     delay: 0.0, yOffset: -160),
        CircleLayerData(diameter: 50,  strokeWidth: 2, color: Color(hexARGB: 0xFFFFD479), ornamentType: .star,        delay: 0.1, yOffset: -120),
        CircleLayerData(diameter: 80,  strokeWidth: 3, color: Color(hexARGB: 0xFFD4FB79), ornamentType: .dizzy,       delay: 0.2, yOffset: -80),
        CircleLayerData(diameter: 110, strokeWidth: 5, color: Color(hexARGB: 0xFF49FA79), ornamentType: .circleRed,   delay: 0.3, yOffset: -40),
        CircleLayerData(diameter: 140, strokeWidth: 5, color: Color(hexARGB: 0xFF49FCD6), ornamentType: .circleRed,   delay: 0.4, yOffset: 0),
        CircleLayerData(diameter: 170, strokeWidth: 5, color: Color(hexARGB: 0xFF4AD6FF), ornamentType: .circleRed,   delay: 0.5, yOffset: 40),
        CircleLayerData(diameter: 200, strokeWidth: 5, color: Color(hexARGB: 0xFF7A81FF), ornamentType: .starIcon,    delay: 0.6, yOffset: 80),
        CircleLayerData(diameter: 230, strokeWidth: 5, color: Color(hexARGB: 0xFFD883FF), ornamentType: .circleRed,   delay: 0.7, yOffset: 120),
        CircleLayerData(diameter: 260, strokeWidth: 5, color: Color(hexARGB: 0xFF935A00), ornamentType: .redEnvelope, delay: 0.8, yOffset: 160),
        CircleLayerData(diameter: 290, strokeWidth: 5, color: Color(hexARGB: 0xFF008F00), ornamentType: .bouquet,     delay: 0.9, yOffset: 200)
    ]

    var body: some View {
        // Compose-like ping-pong (linear) for hue + scale (2s reverse)
        let t = now.timeIntervalSince(startDate)
        let ping = pingPong01(t: t, duration: 2.0) // 0..1..0

        let hue = 150.0 * ping
        let scale = 1.4 + (1.6 - 1.4) * ping

        ZStack {
            ForEach(layers) { layer in
                AnimatedCircleLayerView(layer: layer, isSpinning: isSpinning, now: now, startDate: startDate)
            }
        }
        .frame(width: 300, height: 500)
        .scaleEffect(scale)
        .hueRotation(.degrees(hue))
        .drawingGroup()
    }

    private func pingPong01(t: TimeInterval, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 0 }
        let cycle = (t / duration).truncatingRemainder(dividingBy: 2.0) // 0..2
        return cycle <= 1.0 ? cycle : (2.0 - cycle)                    // 0..1..0
    }
}

struct AnimatedCircleLayerView: View {
    let layer: CircleLayerData
    let isSpinning: Bool
    let now: Date
    let startDate: Date

    // Compose mapping:
    // rotation: 0 -> 180 in 1.5s, delay each loop, RepeatMode.Restart
    private var rotation: Double {
        guard isSpinning else { return 0 }

        let duration = 1.5
        let delay = layer.delay
        let t = now.timeIntervalSince(startDate)

        let cycle = duration + delay
        let phase = t.truncatingRemainder(dividingBy: cycle)

        if phase < delay { return 0 }                 // delay part of each loop
        let progress = (phase - delay) / duration     // 0..1
        return progress * 180.0
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(
                    layer.color,
                    style: StrokeStyle(lineWidth: layer.strokeWidth, lineCap: .round, dash: [7, 7])
                )
                .frame(width: layer.diameter, height: layer.diameter)

            ForEach(0..<4, id: \.self) { i in
                OrnamentView(type: layer.ornamentType, index: i, radius: layer.diameter / 2, rotation: rotation)
            }
        }
        .frame(width: layer.diameter, height: layer.diameter)
        .rotation3DEffect(.degrees(60), axis: (x: 1, y: 0, z: 0))
        .offset(y: layer.yOffset)
    }
}

struct OrnamentView: View {
    let type: OrnamentType
    let index: Int
    let radius: CGFloat
    let rotation: Double

    var body: some View {
        let angle = Double(index) * 90.0 + rotation
        let rad = angle * .pi / 180.0

        let x = cos(rad) * Double(radius)
        let y = sin(rad) * Double(radius)

        return Group {
            if type == .circleRed {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
            } else if type == .bouquet {
                Text(type.text)
                    .font(.system(size: 10))
                    .rotationEffect(.degrees(-45))
            } else {
                Text(type.text)
                    .font(.system(size: type == .starIcon ? 12 : 10))
            }
        }
        .offset(x: x, y: y)
    }
}

// MARK: - Helpers

extension CGFloat {
    var clamped01: CGFloat { Swift.max(0, Swift.min(1, self)) }
}

extension Color {
    /// Supports 0xAARRGGBB (Compose style) or 0xRRGGBB
    init(hexARGB: UInt32) {
        let a, r, g, b: Double
        if hexARGB > 0xFFFFFF {
            a = Double((hexARGB >> 24) & 0xFF) / 255.0
            r = Double((hexARGB >> 16) & 0xFF) / 255.0
            g = Double((hexARGB >> 8) & 0xFF) / 255.0
            b = Double(hexARGB & 0xFF) / 255.0
        } else {
            a = 1.0
            r = Double((hexARGB >> 16) & 0xFF) / 255.0
            g = Double((hexARGB >> 8) & 0xFF) / 255.0
            b = Double(hexARGB & 0xFF) / 255.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

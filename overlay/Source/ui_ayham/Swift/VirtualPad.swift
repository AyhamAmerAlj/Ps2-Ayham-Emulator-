import SwiftUI

/// On-screen PS2 controller. Sends input straight to the engine's pad handler.
struct VirtualPad: View {
    @EnvironmentObject var settings: SettingsStore

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let u = min(geo.size.width, geo.size.height) * (landscape ? 0.20 : 0.16)   // base unit
            ZStack {
                // Left cluster
                VStack(spacing: u * 0.25) {
                    HStack(spacing: u * 0.4) {
                        PadButton(label: "L2", button: .l2, size: u * 0.55, wide: true)
                        PadButton(label: "L1", button: .l1, size: u * 0.55, wide: true)
                    }
                    DPad(size: u * 1.5)
                    Stick(isLeft: true, size: u * 1.35)
                }
                .position(x: u * 1.25 + 8, y: geo.size.height - u * (landscape ? 2.0 : 2.6))

                // Right cluster
                VStack(spacing: u * 0.25) {
                    HStack(spacing: u * 0.4) {
                        PadButton(label: "R1", button: .r1, size: u * 0.55, wide: true)
                        PadButton(label: "R2", button: .r2, size: u * 0.55, wide: true)
                    }
                    FaceButtons(size: u)
                    Stick(isLeft: false, size: u * 1.35)
                }
                .position(x: geo.size.width - u * 1.35 - 8, y: geo.size.height - u * (landscape ? 2.0 : 2.6))

                // Center
                HStack(spacing: u * 0.3) {
                    PadButton(label: "SELECT", button: .select, size: u * 0.42, wide: true)
                    PadButton(label: "START", button: .start, size: u * 0.42, wide: true)
                }
                .position(x: geo.size.width / 2, y: geo.size.height - u * 0.5 - 6)
            }
        }
        .opacity(Double(settings.padOpacity) / 100.0)
    }
}

private func haptic(_ enabled: Bool) {
    guard enabled else { return }
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
}

struct PadButton: View {
    let label: String
    let button: AyhamButton
    let size: CGFloat
    var wide = false
    @EnvironmentObject var settings: SettingsStore
    @State private var down = false

    var body: some View {
        Text(label)
            .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
            .frame(width: wide ? size * 1.7 : size, height: size)
            .glass(cornerRadius: size / 2)
            .overlay(RoundedRectangle(cornerRadius: size / 2).fill(.white.opacity(down ? 0.28 : 0)))
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !down { down = true; haptic(settings.haptics); AyhamEngine.setButton(button, pressed: true) }
                }
                .onEnded { _ in down = false; AyhamEngine.setButton(button, pressed: false) })
    }
}

struct FaceButtons: View {
    let size: CGFloat
    var body: some View {
        let s = size * 0.72
        ZStack {
            PadButton(label: "△", button: .triangle, size: s).offset(y: -s * 0.95)
            PadButton(label: "✕", button: .cross, size: s).offset(y: s * 0.95)
            PadButton(label: "□", button: .square, size: s).offset(x: -s * 0.95)
            PadButton(label: "○", button: .circle, size: s).offset(x: s * 0.95)
        }
        .frame(width: size * 2.4, height: size * 2.4)
    }
}

struct DPad: View {
    let size: CGFloat
    @EnvironmentObject var settings: SettingsStore
    @State private var active: Set<Int> = []

    private let dirs: [(AyhamButton, CGFloat, CGFloat)] = [
        (.dpadUp, 0, -1), (.dpadDown, 0, 1), (.dpadLeft, -1, 0), (.dpadRight, 1, 0),
    ]

    var body: some View {
        ZStack {
            Circle().frame(width: size, height: size).foregroundStyle(.clear).glassCircle(interactive: false)
            ForEach(0..<4, id: \.self) { i in
                let d = dirs[i]
                Image(systemName: "arrowtriangle.up.fill")
                    .rotationEffect(.degrees(d.1 == 0 ? (d.2 < 0 ? 0 : 180) : (d.1 < 0 ? -90 : 90)))
                    .offset(x: d.1 * size * 0.32, y: d.2 * size * 0.32)
                    .foregroundStyle(active.contains(d.0.rawValue) ? Color.accentColor : Color.primary.opacity(0.8))
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { v in
                let dx = v.location.x - size / 2, dy = v.location.y - size / 2
                let dead = size * 0.12
                var next: Set<Int> = []
                if dy < -dead { next.insert(AyhamButton.dpadUp.rawValue) }
                if dy > dead { next.insert(AyhamButton.dpadDown.rawValue) }
                if dx < -dead { next.insert(AyhamButton.dpadLeft.rawValue) }
                if dx > dead { next.insert(AyhamButton.dpadRight.rawValue) }
                update(next)
            }
            .onEnded { _ in update([]) })
    }

    private func update(_ next: Set<Int>) {
        for (b, _, _) in dirs {
            let was = active.contains(b.rawValue), now = next.contains(b.rawValue)
            if was != now {
                if now { haptic(settings.haptics) }
                AyhamEngine.setButton(b, pressed: now)
            }
        }
        active = next
    }
}

struct Stick: View {
    let isLeft: Bool
    let size: CGFloat
    @State private var offset: CGSize = .zero

    var body: some View {
        let radius = size / 2
        ZStack {
            Circle().frame(width: size, height: size).foregroundStyle(.clear).glassCircle(interactive: false)
            Circle().frame(width: size * 0.5, height: size * 0.5).foregroundStyle(.clear)
                .glassCircle(interactive: false)
                .overlay(Circle().fill(Color.accentColor.opacity(0.35)))
                .offset(offset)
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { v in
                var dx = v.location.x - radius, dy = v.location.y - radius
                let len = max(sqrt(dx * dx + dy * dy), 0.0001)
                let limit = radius * 0.6
                if len > limit { dx = dx / len * limit; dy = dy / len * limit }
                offset = CGSize(width: dx, height: dy)
                send(Float(dx / limit), Float(dy / limit))
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { offset = .zero }
                send(0, 0)
            })
    }

    private func send(_ x: Float, _ y: Float) {
        AyhamEngine.setAxis(isLeft ? .leftX : .rightX, value: x)
        AyhamEngine.setAxis(isLeft ? .leftY : .rightY, value: y)   // screen-down is +Y, same as PS2 convention
    }
}

import SwiftUI

/// Liquid Glass on iOS 26+ (when built with the iOS 26 SDK); translucent material everywhere else.
extension View {
    @ViewBuilder
    func glass(cornerRadius: CGFloat = 24, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: .rect(cornerRadius: cornerRadius))
            } else {
                self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            materialFallback(cornerRadius)
        }
        #else
        materialFallback(cornerRadius)
        #endif
    }

    @ViewBuilder
    func glassCircle(interactive: Bool = true) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if interactive { self.glassEffect(.regular.interactive(), in: .circle) }
            else { self.glassEffect(.regular, in: .circle) }
        } else {
            self.background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
        }
        #else
        self.background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
        #endif
    }

    private func materialFallback(_ r: CGFloat) -> some View {
        self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
    }
}

/// Soft animated backdrop that the glass materials refract.
struct AuroraBackground: View {
    @State private var phase = false
    var body: some View {
        ZStack {
            Color(.systemBackground)
            Circle().fill(Color.blue.opacity(0.35)).frame(width: 380).blur(radius: 90)
                .offset(x: phase ? -120 : 100, y: phase ? -220 : -120)
            Circle().fill(Color.purple.opacity(0.30)).frame(width: 340).blur(radius: 90)
                .offset(x: phase ? 140 : -90, y: phase ? 200 : 260)
            Circle().fill(Color.cyan.opacity(0.22)).frame(width: 300).blur(radius: 80)
                .offset(x: phase ? 20 : 140, y: phase ? 60 : -40)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { phase.toggle() } }
    }
}

struct GlassButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background(prominent ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(.clear), in: Capsule())
            .glass(cornerRadius: 30, interactive: true)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

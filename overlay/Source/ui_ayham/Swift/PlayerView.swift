import SwiftUI

/// Hosts the engine's real render surface (CAEAGLLayer / CAMetalLayer).
struct RenderSurface: UIViewRepresentable {
    let onReady: (AyhamRenderView) -> Void
    func makeUIView(context: Context) -> AyhamRenderView {
        let v = AyhamRenderView(frame: .zero)
        v.readyHandler = { [weak v] in if let v { onReady(v) } }
        return v
    }
    func updateUIView(_ uiView: AyhamRenderView, context: Context) {}
}

struct PlayerView: View {
    let game: Game
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var controllers: ControllerManager
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var started = false
    @State private var failed = false
    @State private var menuOpen = false
    @State private var stats = AyhamStats()
    @State private var toast: String?
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var showPad: Bool {
        settings.showPad && !(controllers.isConnected && settings.hidePad)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RenderSurface { view in
                guard !started else { return }
                started = true
                if !AyhamEngine.startGame(atPath: game.path, on: view) { failed = true }
            }
            .ignoresSafeArea()

            if showPad && !menuOpen { VirtualPad().allowsHitTesting(true) }

            VStack {
                HStack(alignment: .top) {
                    Button { pauseMenu(true) } label: {
                        Image(systemName: "pause.fill").font(.title3).frame(width: 44, height: 44)
                    }
                    .glassCircle()
                    .foregroundStyle(.primary)
                    Spacer()
                    if settings.showFPS { HUD(stats: stats) }
                }
                .padding(.horizontal, 16).padding(.top, 8)
                Spacer()
            }

            if let toast {
                Text(toast).padding(.horizontal, 18).padding(.vertical, 10).glass(cornerRadius: 20)
                    .transition(.opacity).frame(maxHeight: .infinity, alignment: .top).padding(.top, 70)
            }

            if menuOpen { PauseMenu(game: game, close: { pauseMenu(false) }, exit: exitGame, notify: show) }

            if failed {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.largeTitle)
                    Text("player.failed").multilineTextAlignment(.center)
                    Button("common.close") { exitGame() }.buttonStyle(GlassButtonStyle(prominent: true))
                }
                .padding(28).glass().padding()
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onReceive(timer) { _ in if settings.showFPS && started { stats = AyhamEngine.sampleStats() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { if !menuOpen { AyhamEngine.resume() } } else { AyhamEngine.pause() }
        }
        .onDisappear { AyhamEngine.stop(); library.markPlayedNow() }
    }

    private func pauseMenu(_ open: Bool) {
        withAnimation(.easeInOut(duration: 0.2)) { menuOpen = open }
        open ? AyhamEngine.pause() : AyhamEngine.resume()
    }

    private func exitGame() {
        AyhamEngine.stop()
        dismiss()
    }

    private func show(_ text: String) {
        withAnimation { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { toast = nil } }
    }
}

struct HUD: View {
    let stats: AyhamStats
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            // Two different things, deliberately labelled separately:
            Label(String(format: L("hud.render"), Int32(stats.renderFPS.rounded())), systemImage: "display")
            Label(String(format: L("hud.speed"), Int32(stats.emulationSpeedPercent.rounded()),
                         stats.emulatedFPS), systemImage: "speedometer")
            Label(String(format: L("hud.dc"), Int32(stats.drawCallsPerFrame)), systemImage: "square.stack.3d.up")
        }
        .font(.system(size: 11, weight: .semibold, design: .monospaced))
        .padding(10).glass(cornerRadius: 14)
    }
}

struct PauseMenu: View {
    let game: Game
    let close: () -> Void
    let exit: () -> Void
    let notify: (String) -> Void
    @State private var slot = 1

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture(perform: close)
            VStack(spacing: 14) {
                Text(game.title).font(.headline).lineLimit(2).multilineTextAlignment(.center)
                Picker("pause.slot", selection: $slot) {
                    ForEach(1...4, id: \.self) { s in
                        Text("\(s)\(AyhamEngine.hasState(forGamePath: game.path, slot: s) ? " ●" : "")").tag(s)
                    }
                }.pickerStyle(.segmented)
                Button("pause.resume", action: close).buttonStyle(GlassButtonStyle(prominent: true))
                HStack {
                    Button("pause.save") {
                        AyhamEngine.saveState(forGamePath: game.path, slot: slot) { ok in
                            notify(L(ok ? "pause.saved" : "pause.save.failed"))
                        }
                    }
                    Button("pause.load") {
                        AyhamEngine.loadState(forGamePath: game.path, slot: slot) { ok in
                            notify(L(ok ? "pause.loaded" : "pause.load.failed"))
                            if ok { close() }
                        }
                    }
                }.buttonStyle(GlassButtonStyle())
                Button("pause.exit", role: .destructive, action: exit).buttonStyle(GlassButtonStyle())
            }
            .padding(24).frame(maxWidth: 360).glass(cornerRadius: 32)
            .padding()
        }
    }
}

import SwiftUI

/// Every key below is a real Play! engine preference (or a front-end preference registered in AyhamEngine.mm).
enum PrefKey {
    static let resolution   = "renderer.opengl.resfactor"        // power of two: 1,2,4,8 (OpenGL ES renderer)
    static let presentation = "renderer.presentationmode"        // 0 fill, 1 fit, 2 original
    static let widescreen   = "renderer.widescreen"
    static let ramReads     = "renderer.ramreads.enabled"        // GS RAM reads: compatibility vs speed
    static let limitFPS     = "ps2.limitframerate"
    static let audio        = "audio.enableoutput"
    static let backend      = "video.gshandler"                  // 0 OpenGL ES, 1 Vulkan (MoltenVK)
    static let showFPS      = "ui.showfps"
    static let showPad      = "ui.showvirtualpad"
    static let padOpacity   = "ui.virtualpadopacity"             // 10...100
    static let hidePad      = "ui.virtualpad.hide.when.controller.connected"
    static let haptics      = "ui.virtualpad.hapticfeedback"
}

enum PerformancePreset: String, CaseIterable, Identifiable {
    case performance, balanced, quality, compatibility
    var id: String { rawValue }
    var titleKey: LocalizedStringKey {
        switch self {
        case .performance: return "preset.performance"
        case .balanced: return "preset.balanced"
        case .quality: return "preset.quality"
        case .compatibility: return "preset.compatibility"
        }
    }
    var detailKey: LocalizedStringKey {
        switch self {
        case .performance: return "preset.performance.detail"
        case .balanced: return "preset.balanced.detail"
        case .quality: return "preset.quality.detail"
        case .compatibility: return "preset.compatibility.detail"
        }
    }
    /// resolution factor, GS RAM reads, frame limiter
    var values: (res: Int, ramReads: Bool, limit: Bool) {
        switch self {
        case .performance: return (1, false, true)
        case .balanced: return (2, true, true)
        case .quality: return (4, true, true)
        case .compatibility: return (1, true, true)
        }
    }
}

final class SettingsStore: ObservableObject {
    // Graphics
    @Published var resolution: Int { didSet { AyhamEngine.setInteger(resolution, forKey: PrefKey.resolution) } }
    @Published var presentation: Int { didSet { AyhamEngine.setInteger(presentation, forKey: PrefKey.presentation) } }
    @Published var widescreen: Bool { didSet { AyhamEngine.setBool(widescreen, forKey: PrefKey.widescreen) } }
    @Published var ramReads: Bool { didSet { AyhamEngine.setBool(ramReads, forKey: PrefKey.ramReads) } }
    @Published var backend: Int { didSet { AyhamEngine.setInteger(backend, forKey: PrefKey.backend) } }
    // Performance
    @Published var limitFPS: Bool { didSet { AyhamEngine.setBool(limitFPS, forKey: PrefKey.limitFPS) } }
    @Published var showFPS: Bool { didSet { AyhamEngine.setBool(showFPS, forKey: PrefKey.showFPS) } }
    @Published var audio: Bool { didSet { AyhamEngine.setBool(audio, forKey: PrefKey.audio) } }
    // Controls
    @Published var showPad: Bool { didSet { AyhamEngine.setBool(showPad, forKey: PrefKey.showPad) } }
    @Published var padOpacity: Int { didSet { AyhamEngine.setInteger(padOpacity, forKey: PrefKey.padOpacity) } }
    @Published var hidePad: Bool { didSet { AyhamEngine.setBool(hidePad, forKey: PrefKey.hidePad) } }
    @Published var haptics: Bool { didSet { AyhamEngine.setBool(haptics, forKey: PrefKey.haptics) } }

    static let defaults: (res: Int, presentation: Int, wide: Bool, ram: Bool, backend: Int, limit: Bool,
                          fps: Bool, audio: Bool, pad: Bool, opacity: Int, hide: Bool, haptics: Bool)
        = (1, 1, false, true, 0, true, false, true, true, 100, true, true)

    var vulkanAvailable: Bool { AyhamEngine.vulkanAvailable() }

    init() {
        resolution = max(1, AyhamEngine.integer(forKey: PrefKey.resolution))
        presentation = AyhamEngine.integer(forKey: PrefKey.presentation)
        widescreen = AyhamEngine.bool(forKey: PrefKey.widescreen)
        ramReads = AyhamEngine.bool(forKey: PrefKey.ramReads)
        backend = AyhamEngine.integer(forKey: PrefKey.backend)
        limitFPS = AyhamEngine.bool(forKey: PrefKey.limitFPS)
        showFPS = AyhamEngine.bool(forKey: PrefKey.showFPS)
        audio = AyhamEngine.bool(forKey: PrefKey.audio)
        showPad = AyhamEngine.bool(forKey: PrefKey.showPad)
        padOpacity = AyhamEngine.integer(forKey: PrefKey.padOpacity)
        hidePad = AyhamEngine.bool(forKey: PrefKey.hidePad)
        haptics = AyhamEngine.bool(forKey: PrefKey.haptics)
    }

    func apply(_ preset: PerformancePreset) {
        let v = preset.values
        resolution = v.res; ramReads = v.ramReads; limitFPS = v.limit
        save()
    }

    func resetToDefaults() {
        let d = Self.defaults
        resolution = d.res; presentation = d.presentation; widescreen = d.wide; ramReads = d.ram
        backend = d.backend; limitFPS = d.limit; showFPS = d.fps; audio = d.audio
        showPad = d.pad; padOpacity = d.opacity; hidePad = d.hide; haptics = d.haptics
        save()
    }

    func save() { AyhamEngine.savePreferences() }

    /// Native size of the PS2 frame buffer is roughly 640x448 (NTSC); the factor multiplies it.
    func resolutionLabel(_ factor: Int) -> String {
        "\(factor)× (\(640 * factor)×\(448 * factor))"
    }
}

import SwiftUI
import GameController

/// Physical inputs that can be mapped to a PS2 button (names follow GCExtendedGamepad;
/// on a DualShock 4 / DualSense: a = Cross, b = Circle, x = Square, y = Triangle, options = Share/Create, menu = Options).
enum PhysicalInput: String, CaseIterable, Identifiable, Codable {
    case a, b, x, y
    case leftShoulder, rightShoulder, leftTrigger, rightTrigger
    case leftThumbstickButton, rightThumbstickButton
    case menu, options
    case dpadUp, dpadDown, dpadLeft, dpadRight
    var id: String { rawValue }

    var title: String {
        switch self {
        case .a: return "A / ✕"
        case .b: return "B / ○"
        case .x: return "X / □"
        case .y: return "Y / △"
        case .leftShoulder: return "L1"
        case .rightShoulder: return "R1"
        case .leftTrigger: return "L2"
        case .rightTrigger: return "R2"
        case .leftThumbstickButton: return "L3"
        case .rightThumbstickButton: return "R3"
        case .menu: return "Menu / Options"
        case .options: return "Options / Share"
        case .dpadUp: return "D-pad ↑"
        case .dpadDown: return "D-pad ↓"
        case .dpadLeft: return "D-pad ←"
        case .dpadRight: return "D-pad →"
        }
    }

    func isPressed(_ g: GCExtendedGamepad) -> Bool {
        switch self {
        case .a: return g.buttonA.isPressed
        case .b: return g.buttonB.isPressed
        case .x: return g.buttonX.isPressed
        case .y: return g.buttonY.isPressed
        case .leftShoulder: return g.leftShoulder.isPressed
        case .rightShoulder: return g.rightShoulder.isPressed
        case .leftTrigger: return g.leftTrigger.isPressed
        case .rightTrigger: return g.rightTrigger.isPressed
        case .leftThumbstickButton: return g.leftThumbstickButton?.isPressed ?? false
        case .rightThumbstickButton: return g.rightThumbstickButton?.isPressed ?? false
        case .menu: return g.buttonMenu.isPressed
        case .options: return g.buttonOptions?.isPressed ?? false
        case .dpadUp: return g.dpad.up.isPressed
        case .dpadDown: return g.dpad.down.isPressed
        case .dpadLeft: return g.dpad.left.isPressed
        case .dpadRight: return g.dpad.right.isPressed
        }
    }
}

struct PS2ButtonInfo: Identifiable {
    let button: AyhamButton
    let title: String
    var id: Int { button.rawValue }
    static let all: [PS2ButtonInfo] = [
        .init(button: .cross, title: "✕ Cross"), .init(button: .circle, title: "○ Circle"),
        .init(button: .square, title: "□ Square"), .init(button: .triangle, title: "△ Triangle"),
        .init(button: .L1, title: "L1"), .init(button: .R1, title: "R1"),
        .init(button: .L2, title: "L2"), .init(button: .R2, title: "R2"),
        .init(button: .L3, title: "L3"), .init(button: .R3, title: "R3"),
        .init(button: .start, title: "Start"), .init(button: .select, title: "Select"),
        .init(button: .dpadUp, title: "D-pad ↑"), .init(button: .dpadDown, title: "D-pad ↓"),
        .init(button: .dpadLeft, title: "D-pad ←"), .init(button: .dpadRight, title: "D-pad →"),
    ]
}

/// Detects physical controllers (DualShock 4, DualSense, MFi / Bluetooth extended gamepads),
/// forwards their input to the engine, and exposes custom button mapping.
final class ControllerManager: ObservableObject {
    static let shared = ControllerManager()

    @Published private(set) var controllerName: String?
    @Published var mapping: [Int: PhysicalInput]          // AyhamButton.rawValue -> physical input
    @Published var listeningFor: AyhamButton?             // set while the user is remapping
    @Published private(set) var keyboardConnected = false // gamepads that pair as a Bluetooth keyboard
    @Published private(set) var isSearching = false

    var isConnected: Bool { controllerName != nil || keyboardConnected }

    /// Fixed layout used by gamepads that present themselves as a Bluetooth keyboard.
    static let keyboardMap: [(key: GCKeyCode, button: AyhamButton, label: String)] = [
        (.upArrow, .dpadUp, "↑"), (.downArrow, .dpadDown, "↓"), (.leftArrow, .dpadLeft, "←"), (.rightArrow, .dpadRight, "→"),
        (.keyZ, .cross, "Z → ✕"), (.keyX, .circle, "X → ○"), (.keyA, .square, "A → □"), (.keyS, .triangle, "S → △"),
        (.keyQ, .L1, "Q → L1"), (.keyW, .R1, "W → R1"), (.keyE, .L2, "E → L2"), (.keyR, .R2, "R → R2"),
        (.returnOrEnter, .start, "Enter → Start"), (.spacebar, .select, "Space → Select"),
    ]

    private static let defaultMapping: [Int: PhysicalInput] = [
        AyhamButton.cross.rawValue: .a, AyhamButton.circle.rawValue: .b,
        AyhamButton.square.rawValue: .x, AyhamButton.triangle.rawValue: .y,
        AyhamButton.L1.rawValue: .leftShoulder, AyhamButton.R1.rawValue: .rightShoulder,
        AyhamButton.L2.rawValue: .leftTrigger, AyhamButton.R2.rawValue: .rightTrigger,
        AyhamButton.L3.rawValue: .leftThumbstickButton, AyhamButton.R3.rawValue: .rightThumbstickButton,
        AyhamButton.start.rawValue: .menu, AyhamButton.select.rawValue: .options,
        AyhamButton.dpadUp.rawValue: .dpadUp, AyhamButton.dpadDown.rawValue: .dpadDown,
        AyhamButton.dpadLeft.rawValue: .dpadLeft, AyhamButton.dpadRight.rawValue: .dpadRight,
    ]

    private let storeKey = "controllerMapping.v1"
    private var current: GCController?

    private init() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let decoded = try? JSONDecoder().decode([Int: PhysicalInput].self, from: data) {
            mapping = Self.defaultMapping.merging(decoded) { _, saved in saved }
        } else {
            mapping = Self.defaultMapping
        }

        let nc = NotificationCenter.default
        nc.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            self?.refresh()
        }
        nc.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            self?.refresh()
        }
        nc.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { [weak self] _ in
            self?.refreshKeyboard()
        }
        nc.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            self?.refreshKeyboard()
        }
        refresh()
        refreshKeyboard()
    }

    /// Looks for wireless controllers that are in pairing mode (MFi / DualShock 4 / DualSense / Xbox / Switch Pro).
    /// iOS itself still does the Bluetooth pairing; an app cannot pair devices by itself.
    func startSearch() {
        isSearching = true
        GCController.startWirelessControllerDiscovery { [weak self] in
            DispatchQueue.main.async { self?.isSearching = false }
        }
    }

    func stopSearch() {
        GCController.stopWirelessControllerDiscovery()
        isSearching = false
    }

    private func refreshKeyboard() {
        guard let input = GCKeyboard.coalesced?.keyboardInput else {
            keyboardConnected = false
            return
        }
        keyboardConnected = true
        input.keyChangedHandler = { _, _, code, pressed in
            if let entry = Self.keyboardMap.first(where: { $0.key == code }) {
                AyhamEngine.setButton(entry.button, pressed: pressed)
            }
        }
    }

    /// Always prefer a connected physical controller; fall back to the on-screen pad when none is present.
    private func refresh() {
        current?.extendedGamepad?.valueChangedHandler = nil
        current = GCController.controllers().first { $0.extendedGamepad != nil }
        controllerName = current.map { $0.vendorName ?? L("controller.generic") }
        guard let pad = current?.extendedGamepad else { return }
        // GameController delivers value changes on the main queue by default.
        pad.valueChangedHandler = { [weak self] gamepad, _ in
            self?.process(gamepad)
        }
    }

    private func process(_ g: GCExtendedGamepad) {
        // Remap mode: the next pressed physical input is assigned to the selected PS2 button.
        if let target = listeningFor {
            if let pressed = PhysicalInput.allCases.first(where: { $0.isPressed(g) }) {
                mapping[target.rawValue] = pressed
                listeningFor = nil
                persist()
            }
            return
        }
        for (ps2, physical) in mapping {
            if let button = AyhamButton(rawValue: ps2) {
                AyhamEngine.setButton(button, pressed: physical.isPressed(g))
            }
        }
        AyhamEngine.setAxis(.leftX, value: g.leftThumbstick.xAxis.value)
        AyhamEngine.setAxis(.leftY, value: -g.leftThumbstick.yAxis.value)
        AyhamEngine.setAxis(.rightX, value: g.rightThumbstick.xAxis.value)
        AyhamEngine.setAxis(.rightY, value: -g.rightThumbstick.yAxis.value)
    }

    func resetMapping() {
        mapping = Self.defaultMapping
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(mapping) { UserDefaults.standard.set(data, forKey: storeKey) }
    }
}

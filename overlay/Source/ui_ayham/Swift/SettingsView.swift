import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: SettingsStore
    @AppStorage("appLanguage") private var language = "system"
    @AppStorage("appearance") private var appearance = "system"
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section("settings.presets") {
                    ForEach(PerformancePreset.allCases) { p in
                        Button { settings.apply(p) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.titleKey).font(.body.weight(.semibold))
                                Text(p.detailKey).font(.footnote).foregroundStyle(.secondary)
                            }
                        }.foregroundStyle(.primary)
                    }
                }

                Section {
                    Picker("settings.renderer", selection: $settings.backend) {
                        Text("OpenGL ES").tag(0)
                        if settings.vulkanAvailable { Text("Vulkan (MoltenVK)").tag(1) }
                    }
                    Picker("settings.resolution", selection: $settings.resolution) {
                        ForEach([1, 2, 4, 8], id: \.self) { Text(settings.resolutionLabel($0)).tag($0) }
                    }
                    .disabled(settings.backend != 0)
                    Picker("settings.presentation", selection: $settings.presentation) {
                        Text("presentation.fit").tag(1)
                        Text("presentation.fill").tag(0)
                        Text("presentation.original").tag(2)
                    }
                    Toggle("settings.widescreen", isOn: $settings.widescreen)
                    Toggle("settings.ramreads", isOn: $settings.ramReads)
                } header: { Text("settings.graphics") } footer: { Text("settings.graphics.footer") }

                Section {
                    Toggle("settings.limit", isOn: $settings.limitFPS)
                    Toggle("settings.showfps", isOn: $settings.showFPS)
                    Toggle("settings.audio", isOn: $settings.audio)
                } header: { Text("settings.performance") } footer: { Text("settings.performance.footer") }

                Section("settings.controls") {
                    NavigationLink("controller.title") { ControllerSettingsView() }
                    Toggle("settings.showpad", isOn: $settings.showPad)
                    HStack {
                        Text("settings.padopacity")
                        Slider(value: Binding(get: { Double(settings.padOpacity) },
                                              set: { settings.padOpacity = Int($0) }), in: 10...100, step: 5)
                    }
                    Toggle("settings.hidepad", isOn: $settings.hidePad)
                    Toggle("settings.haptics", isOn: $settings.haptics)
                }

                Section("settings.system") {
                    NavigationLink("systemfiles.title") { SystemFilesView() }
                }

                Section("settings.appearance") {
                    Picker("settings.language", selection: $language) {
                        Text("settings.language.system").tag("system")
                        Text("English").tag("en")
                        Text("العربية").tag("ar")
                    }
                    Picker("settings.theme", selection: $appearance) {
                        Text("settings.theme.system").tag("system")
                        Text("settings.theme.light").tag("light")
                        Text("settings.theme.dark").tag("dark")
                    }
                }

                Section {
                    Button("settings.reset", role: .destructive) { confirmReset = true }
                } footer: { Text("settings.reset.footer") }

                Section("about.title") {
                    Text("about.body").font(.footnote).foregroundStyle(.secondary)
                    Link("Play! — purei.org", destination: URL(string: "https://purei.org")!)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AuroraBackground())
            .navigationTitle("tab.settings")
            .onDisappear { settings.save() }
            .confirmationDialog("settings.reset.confirm", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("settings.reset", role: .destructive) { settings.resetToDefaults() }
            }
        }
    }
}

struct ControllerSettingsView: View {
    @EnvironmentObject var controllers: ControllerManager

    var body: some View {
        Form {
            Section("controller.status") {
                if let name = controllers.controllerName {
                    Label(name, systemImage: "gamecontroller.fill").foregroundStyle(.green)
                    Text("controller.connected.note").font(.footnote).foregroundStyle(.secondary)
                } else {
                    Label("controller.none", systemImage: "gamecontroller").foregroundStyle(.secondary)
                    Text("controller.none.note").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                Button {
                    controllers.isSearching ? controllers.stopSearch() : controllers.startSearch()
                } label: {
                    HStack {
                        Label(controllers.isSearching ? "controller.search.stop" : "controller.search",
                              systemImage: "dot.radiowaves.left.and.right")
                        if controllers.isSearching { Spacer(); ProgressView() }
                    }
                }
                Button("controller.opensettings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            } header: { Text("controller.pair") } footer: { Text("controller.pair.footer") }

            if controllers.keyboardConnected {
                Section {
                    Label("controller.keyboard", systemImage: "keyboard")
                    ForEach(ControllerManager.keyboardMap.indices, id: \.self) { i in
                        Text(ControllerManager.keyboardMap[i].label).font(.footnote.monospaced())
                    }
                } footer: { Text("controller.keyboard.footer") }
            }

            Section {
                ForEach(PS2ButtonInfo.all) { info in
                    HStack {
                        Text(info.title)
                        Spacer()
                        if controllers.listeningFor == info.button {
                            Text("controller.press").foregroundStyle(Color.accentColor)
                        } else {
                            Text(controllers.mapping[info.button.rawValue]?.title ?? "—").foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard controllers.isConnected else { return }
                        controllers.listeningFor = (controllers.listeningFor == info.button) ? nil : info.button
                    }
                }
            } header: { Text("controller.mapping") } footer: { Text("controller.mapping.footer") }
            Section {
                Text("controller.sticks").font(.footnote).foregroundStyle(.secondary)
                Button("controller.reset", role: .destructive) { controllers.resetMapping() }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuroraBackground())
        .navigationTitle("controller.title")
        .onDisappear { controllers.listeningFor = nil }
    }
}

/// Optional system files. Play! emulates the PS2 BIOS in software (HLE), so no BIOS image is needed to boot.
/// The "rom0:" device it exposes to games can be populated for the few titles that read files from it.
struct SystemFilesView: View {
    @State private var showImporter = false
    @State private var files: [String] = []
    @State private var message: String?

    private var dir: URL { URL(fileURLWithPath: AyhamEngine.systemFilesDirectory()) }

    var body: some View {
        Form {
            Section { Text("systemfiles.explain").font(.footnote) }
            Section("systemfiles.folder") {
                Text(dir.path).font(.caption.monospaced()).textSelection(.enabled)
                Button("systemfiles.import") { showImporter = true }
            }
            Section("systemfiles.contents") {
                if files.isEmpty { Text("systemfiles.empty").foregroundStyle(.secondary) }
                ForEach(files, id: \.self) { Text($0).font(.footnote.monospaced()) }
                    .onDelete { idx in
                        for i in idx { try? FileManager.default.removeItem(at: dir.appendingPathComponent(files[i])) }
                        reload()
                    }
            }
            if let message { Section { Text(message).font(.footnote) } }
        }
        .scrollContentBackground(.hidden)
        .background(AuroraBackground())
        .navigationTitle("systemfiles.title")
        .onAppear(perform: reload)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let target = dir.appendingPathComponent(url.lastPathComponent)
                try? FileManager.default.removeItem(at: target)
                do { try FileManager.default.copyItem(at: url, to: target) }
                catch { message = error.localizedDescription }
            }
            reload()
        }
    }

    private func reload() {
        files = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted()
    }
}

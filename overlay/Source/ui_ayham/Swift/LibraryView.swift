import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject var library: LibraryStore
    var body: some View {
        TabView {
            LibraryView().tabItem { Label("tab.library", systemImage: "square.grid.2x2.fill") }
            SettingsView().tabItem { Label("tab.settings", systemImage: "slider.horizontal.3") }
        }
        .onOpenURL { url in library.importFiles([url]) }   // "Open in Ayham PS2" from the Files app / share sheet
    }
}

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @State private var showImporter = false
    @State private var query = ""
    @State private var playing: Game?
    @State private var selected: Game?
    @State private var jitOn = AyhamEngine.jitEnabled()
    @Environment(\.scenePhase) private var scenePhase
    private let jitTimer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 16)]

    private var filtered: [Game] {
        query.isEmpty ? library.games : library.games.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        JITBanner(enabled: jitOn) { jitOn = AyhamEngine.jitEnabled() }
                        if let g = library.continuePlaying, query.isEmpty {
                            ContinueCard(game: g) { playing = g }
                        }
                        if !library.recent.isEmpty && query.isEmpty {
                            Shelf(titleKey: "library.recent", games: library.recent) { selected = $0 }
                        }
                        if !library.favoriteGames.isEmpty && query.isEmpty {
                            Shelf(titleKey: "library.favorites", games: library.favoriteGames) { selected = $0 }
                        }
                        VStack(alignment: .leading, spacing: 12) {
                            Text("library.all").font(.title3.bold())
                            if filtered.isEmpty { EmptyLibrary(importAction: { showImporter = true }) }
                            LazyVGrid(columns: columns, spacing: 16) {
                                ForEach(filtered) { g in
                                    Button { selected = g } label: { CoverCard(game: g) }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                if library.isImporting || library.isScanning {
                    VStack(spacing: 10) {
                        ProgressView()
                        Text(library.isImporting ? "library.importing" : "library.scanning").font(.footnote)
                    }
                    .padding(20).glass(cornerRadius: 22)
                }
            }
            .navigationTitle("Ayham PS2")
            .searchable(text: $query, prompt: Text("library.search"))
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { library.rescan() } label: { Image(systemName: "arrow.clockwise") }
                    Button { showImporter = true } label: { Image(systemName: "plus") }
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data, .folder], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { library.importFiles(urls) }
            }
            .alert("import.failed", isPresented: Binding(get: { library.importError != nil },
                                                         set: { if !$0 { library.importError = nil } })) {
                Button("common.ok", role: .cancel) {}
            } message: { Text(library.importError ?? "") }
            .sheet(item: $selected) { g in
                GameDetailView(game: g) { selected = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { playing = g } }
            }
            .fullScreenCover(item: $playing) { PlayerView(game: $0) }
            .task { if library.games.isEmpty { library.rescan() } }
            .onReceive(jitTimer) { _ in jitOn = AyhamEngine.jitEnabled() }
            .onChange(of: scenePhase) { phase in
                if phase == .active { jitOn = AyhamEngine.jitEnabled(); library.rescan() }   // picks up files added in Files
            }
            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                for p in providers {
                    _ = p.loadObject(ofClass: URL.self) { url, _ in
                        if let url { DispatchQueue.main.async { library.importFiles([url]) } }
                    }
                }
                return true
            }
            .refreshable { library.rescan() }
        }
    }
}

struct CoverArt: View {
    let game: Game
    var body: some View {
        ZStack {
            LinearGradient(colors: [.indigo.opacity(0.8), .purple.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(String(game.title.prefix(2)).uppercased()).font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
            if let url = game.coverURL {
                AsyncImage(url: url) { phase in
                    if let img = phase.image { img.resizable().scaledToFill() } else { Color.clear }
                }
            }
        }
    }
}

struct CoverCard: View {
    @EnvironmentObject var library: LibraryStore
    let game: Game
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CoverArt(game: game).aspectRatio(0.72, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if library.isFavorite(game) { Image(systemName: "heart.fill").foregroundStyle(.pink).padding(8) }
                }
            Text(game.title).font(.subheadline.weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading)
        }
        .padding(8).glass(cornerRadius: 24)
    }
}

struct Shelf: View {
    let titleKey: LocalizedStringKey
    let games: [Game]
    let open: (Game) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(titleKey).font(.title3.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(games) { g in
                        Button { open(g) } label: { CoverCard(game: g).frame(width: 140) }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct ContinueCard: View {
    let game: Game
    let play: () -> Void
    var body: some View {
        HStack(spacing: 14) {
            CoverArt(game: game).frame(width: 74, height: 100).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                Text("library.continue").font(.caption).foregroundStyle(.secondary)
                Text(game.title).font(.headline).lineLimit(2)
                Button(action: play) { Label("game.play", systemImage: "play.fill") }
                    .buttonStyle(GlassButtonStyle(prominent: true))
            }
            Spacer()
        }
        .padding(14).glass(cornerRadius: 28)
    }
}

struct EmptyLibrary: View {
    let importAction: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "opticaldisc").font(.system(size: 44)).foregroundStyle(.secondary)
            Text("library.empty.title").font(.headline)
            Text("library.empty.body").font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
            Button("library.import", action: importAction).buttonStyle(GlassButtonStyle(prominent: true))
        }
        .frame(maxWidth: .infinity).padding(28).glass(cornerRadius: 28)
    }
}

struct GameDetailView: View {
    let game: Game
    let play: () -> Void
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmRemove = false

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        CoverArt(game: game).frame(width: 180, height: 250)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).shadow(radius: 18)
                        Text(game.title).font(.title2.bold()).multilineTextAlignment(.center)
                        HStack {
                            Button(action: play) { Label("game.play", systemImage: "play.fill") }
                                .buttonStyle(GlassButtonStyle(prominent: true))
                            Button { library.toggleFavorite(game) } label: {
                                Image(systemName: library.isFavorite(game) ? "heart.fill" : "heart")
                            }.buttonStyle(GlassButtonStyle())
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            InfoRow(key: "info.discid", value: game.discId.isEmpty ? "—" : game.discId)
                            InfoRow(key: "info.format", value: game.format)
                            InfoRow(key: "info.size", value: game.fileSize.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "—")
                            InfoRow(key: "info.file", value: game.fileName)
                            InfoRow(key: "info.lastplayed", value: game.lastPlayed.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "—")
                            if !game.overview.isEmpty { Text(game.overview).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .padding(16).glass(cornerRadius: 24)
                        Button("game.remove", role: .destructive) { confirmRemove = true }.buttonStyle(GlassButtonStyle())
                    }
                    .padding(20)
                }
            }
            .navigationTitle("game.info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("common.close") { dismiss() } } }
            .confirmationDialog("game.remove.confirm", isPresented: $confirmRemove, titleVisibility: .visible) {
                Button("game.remove.library") { library.remove(game, deleteFile: false); dismiss() }
                Button("game.remove.delete", role: .destructive) { library.remove(game, deleteFile: true); dismiss() }
            }
        }
    }
}

private struct InfoRow: View {
    let key: LocalizedStringKey
    let value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
        }.font(.subheadline)
    }
}

struct JITBanner: View {
    let enabled: Bool
    let recheck: () -> Void
    var body: some View {
        if enabled {
            Label("jit.ok", systemImage: "bolt.fill").font(.footnote).foregroundStyle(.green)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label("jit.title", systemImage: "bolt.slash.fill").font(.headline)
                Text("jit.body").font(.footnote).foregroundStyle(.secondary)
                HStack {
                    Button("jit.recheck", action: recheck).buttonStyle(GlassButtonStyle())
                    Button("jit.copyid") { UIPasteboard.general.string = Bundle.main.bundleIdentifier }
                        .buttonStyle(GlassButtonStyle())
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading).glass(cornerRadius: 24)
        }
    }
}

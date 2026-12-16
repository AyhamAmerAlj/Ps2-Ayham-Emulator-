import SwiftUI
import UniformTypeIdentifiers

struct Game: Identifiable, Hashable {
    var id: String { path }
    let path: String
    let title: String
    let discId: String
    let coverURL: URL?
    let overview: String
    let lastPlayed: Date?
    let isDiscImage: Bool

    var fileName: String { (path as NSString).lastPathComponent }
    var fileSize: Int64? {
        (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.int64Value
    }
    var format: String { (path as NSString).pathExtension.uppercased() }
}

final class LibraryStore: ObservableObject {
    @Published private(set) var games: [Game] = []
    @Published var isScanning = false
    @Published var isImporting = false
    @Published var importError: String?

    @AppStorage("favorites") private var favoritesRaw = ""   // newline separated file names

    private var favorites: Set<String> {
        get { Set(favoritesRaw.split(separator: "\n").map(String.init)) }
        set { favoritesRaw = newValue.sorted().joined(separator: "\n") }
    }

    var recent: [Game] {
        games.filter { $0.lastPlayed != nil }.sorted { $0.lastPlayed! > $1.lastPlayed! }.prefix(10).map { $0 }
    }
    var favoriteGames: [Game] { games.filter { isFavorite($0) } }
    var continuePlaying: Game? { recent.first }

    func isFavorite(_ g: Game) -> Bool { favorites.contains(g.fileName) }
    func toggleFavorite(_ g: Game) {
        objectWillChange.send()
        if favorites.contains(g.fileName) { favorites.remove(g.fileName) } else { favorites.insert(g.fileName) }
    }

    init() { reloadFromDatabase() }

    private static func convert(_ list: [AyhamGameInfo]) -> [Game] {
        list.map {
            Game(path: $0.path, title: $0.title, discId: $0.discId,
                 coverURL: URL(string: $0.coverURL), overview: $0.overview,
                 lastPlayed: $0.lastPlayed, isDiscImage: $0.isDiscImage)
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func reloadFromDatabase() { games = Self.convert(AyhamEngine.cachedGames()) }

    /// Scan app storage (Documents), refresh titles/covers (needs internet), rebuild the list.
    func rescan() {
        guard !isScanning else { return }
        isScanning = true
        AyhamEngine.scanLibrary { [weak self] list in
            guard let self else { return }
            self.games = Self.convert(list)
            self.isScanning = false
        }
    }

    /// Copies files picked in the Files app into the app's Documents folder and registers them.
    func importFiles(_ urls: [URL]) {
        isImporting = true
        let dest = URL(fileURLWithPath: AyhamEngine.gamesDirectory())
        DispatchQueue.global(qos: .userInitiated).async {
            var failure: String?
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let target = dest.appendingPathComponent(url.lastPathComponent)
                do {
                    guard AyhamEngine.isSupportedGamePath(url.path) else {
                        failure = L("import.unsupported") + " " + url.lastPathComponent
                        continue
                    }
                    if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
                    try FileManager.default.copyItem(at: url, to: target)
                    _ = AyhamEngine.registerGame(atPath: target.path)
                } catch {
                    failure = error.localizedDescription
                }
            }
            DispatchQueue.main.async {
                self.isImporting = false
                self.importError = failure
                self.rescan()
            }
        }
    }

    func remove(_ game: Game, deleteFile: Bool) {
        AyhamEngine.forgetGame(atPath: game.path)
        if deleteFile { try? FileManager.default.removeItem(atPath: game.path) }
        reloadFromDatabase()
    }

    func markPlayedNow() { reloadFromDatabase() }
}

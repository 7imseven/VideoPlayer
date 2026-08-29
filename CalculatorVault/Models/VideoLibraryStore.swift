import AVFoundation
import Combine
import Foundation

struct VideoCategory: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
}

struct VaultVideo: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var fileName: String
    var categoryID: UUID?
    var importedAt: Date
}

struct VideoBookmark: Codable, Identifiable, Hashable {
    let id: UUID
    var videoID: UUID
    var seconds: Double
    var createdAt: Date
}

@MainActor
final class VideoLibraryStore: ObservableObject {
    @Published private(set) var categories: [VideoCategory] = []
    @Published private(set) var videos: [VaultVideo] = []
    @Published private(set) var bookmarks: [VideoBookmark] = []

    private struct Database: Codable {
        var categories: [VideoCategory]
        var videos: [VaultVideo]
        var bookmarks: [VideoBookmark]
    }

    private let fileManager = FileManager.default
    private let databaseURL: URL
    private let videosDirectory: URL

    init() {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let root = support.appendingPathComponent("CalculatorVault", isDirectory: true)
        videosDirectory = root.appendingPathComponent("VaultVideos", isDirectory: true)
        databaseURL = root.appendingPathComponent("library.json")
        try? fileManager.createDirectory(at: videosDirectory, withIntermediateDirectories: true)
        load()
    }

    func addCategory(named name: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !categories.contains(where: { $0.name == cleanName }) else { return }
        categories.append(VideoCategory(id: UUID(), name: cleanName))
        save()
    }

    func importVideo(from sourceURL: URL, categoryID: UUID?) throws {
        let accessGranted = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessGranted { sourceURL.stopAccessingSecurityScopedResource() } }

        let id = UUID()
        let ext = sourceURL.pathExtension.isEmpty ? "mp4" : sourceURL.pathExtension
        let destinationName = "\(id.uuidString).\(ext)"
        let destination = videosDirectory.appendingPathComponent(destinationName)
        try fileManager.copyItem(at: sourceURL, to: destination)
        videos.append(VaultVideo(id: id, title: sourceURL.deletingPathExtension().lastPathComponent, fileName: destinationName, categoryID: categoryID, importedAt: Date()))
        save()
    }

    func fileURL(for video: VaultVideo) -> URL {
        videosDirectory.appendingPathComponent(video.fileName)
    }

    func bookmarks(for videoID: UUID) -> [VideoBookmark] {
        bookmarks.filter { $0.videoID == videoID }.sorted { $0.seconds < $1.seconds }
    }

    func addBookmark(videoID: UUID, at seconds: Double) {
        guard seconds.isFinite, seconds >= 0 else { return }
        bookmarks.append(VideoBookmark(id: UUID(), videoID: videoID, seconds: seconds, createdAt: Date()))
        save()
    }

    func delete(video: VaultVideo) {
        try? fileManager.removeItem(at: fileURL(for: video))
        videos.removeAll { $0.id == video.id }
        bookmarks.removeAll { $0.videoID == video.id }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: databaseURL), let database = try? JSONDecoder().decode(Database.self, from: data) else { return }
        categories = database.categories
        videos = database.videos
        bookmarks = database.bookmarks
    }

    private func save() {
        let database = Database(categories: categories, videos: videos, bookmarks: bookmarks)
        guard let data = try? JSONEncoder().encode(database) else { return }
        try? data.write(to: databaseURL, options: .atomic)
    }
}

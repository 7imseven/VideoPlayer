import AVFoundation
import Combine
import Foundation
import UIKit

struct VideoCategory: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
}

struct VaultVideo: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var fileName: String
    var categoryID: UUID?
    var thumbnailFileName: String?
    var lastPlaybackSeconds: Double? = nil
    var importedAt: Date
}

struct VideoBookmark: Codable, Identifiable, Hashable {
    let id: UUID
    var videoID: UUID
    var seconds: Double
    var note: String?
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
    private let thumbnailsDirectory: URL

    init() {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let root = support.appendingPathComponent("CalculatorVault", isDirectory: true)
        videosDirectory = root.appendingPathComponent("VaultVideos", isDirectory: true)
        thumbnailsDirectory = root.appendingPathComponent("Thumbnails", isDirectory: true)
        databaseURL = root.appendingPathComponent("library.json")
        try? fileManager.createDirectory(at: videosDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: thumbnailsDirectory, withIntermediateDirectories: true)
        load()
        generateMissingThumbnails()
    }

    func addCategory(named name: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, !categories.contains(where: { $0.name == cleanName }) else { return }
        categories.append(VideoCategory(id: UUID(), name: cleanName))
        save()
    }

    func deleteCategory(_ category: VideoCategory) {
        categories.removeAll { $0.id == category.id }
        for index in videos.indices where videos[index].categoryID == category.id { videos[index].categoryID = nil }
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
        let thumbnailFileName = createThumbnail(for: destination, id: id)
        videos.append(VaultVideo(id: id, title: sourceURL.deletingPathExtension().lastPathComponent, fileName: destinationName, categoryID: categoryID, thumbnailFileName: thumbnailFileName, importedAt: Date()))
        save()
    }

    func rename(video: VaultVideo, to title: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, let index = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[index].title = cleanTitle
        save()
    }

    func move(video: VaultVideo, to categoryID: UUID?) {
        guard let index = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[index].categoryID = categoryID
        save()
    }

    func updatePlaybackPosition(videoID: UUID, seconds: Double) {
        guard seconds.isFinite, seconds >= 0, let index = videos.firstIndex(where: { $0.id == videoID }) else { return }
        videos[index].lastPlaybackSeconds = seconds
        save()
    }

    func fileURL(for video: VaultVideo) -> URL {
        videosDirectory.appendingPathComponent(video.fileName)
    }

    func thumbnailURL(for video: VaultVideo) -> URL? {
        guard let fileName = video.thumbnailFileName else { return nil }
        return thumbnailsDirectory.appendingPathComponent(fileName)
    }

    func bookmarks(for videoID: UUID) -> [VideoBookmark] {
        bookmarks.filter { $0.videoID == videoID }.sorted { $0.seconds < $1.seconds }
    }

    func addBookmark(videoID: UUID, at seconds: Double, note: String?) {
        guard seconds.isFinite, seconds >= 0 else { return }
        bookmarks.append(VideoBookmark(id: UUID(), videoID: videoID, seconds: seconds, note: note?.trimmingCharacters(in: .whitespacesAndNewlines), createdAt: Date()))
        save()
    }

    func updateBookmark(_ bookmark: VideoBookmark, note: String?) {
        guard let index = bookmarks.firstIndex(where: { $0.id == bookmark.id }) else { return }
        bookmarks[index].note = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        save()
    }

    func deleteBookmark(_ bookmark: VideoBookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        save()
    }

    func storageSize(for video: VaultVideo) -> Int64 {
        let values = try? fileURL(for: video).resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    func delete(video: VaultVideo) {
        try? fileManager.removeItem(at: fileURL(for: video))
        if let thumbnail = thumbnailURL(for: video) { try? fileManager.removeItem(at: thumbnail) }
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

    private func generateMissingThumbnails() {
        var changed = false
        for index in videos.indices where videos[index].thumbnailFileName == nil {
            if let thumbnail = createThumbnail(for: fileURL(for: videos[index]), id: videos[index].id) {
                videos[index].thumbnailFileName = thumbnail
                changed = true
            }
        }
        if changed { save() }
    }

    private func createThumbnail(for url: URL, id: UUID) -> String? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 270)
        guard let image = try? generator.copyCGImage(at: .zero, actualTime: nil), let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.78) else { return nil }
        let name = "\(id.uuidString).jpg"
        try? data.write(to: thumbnailsDirectory.appendingPathComponent(name), options: .atomic)
        return name
    }
}

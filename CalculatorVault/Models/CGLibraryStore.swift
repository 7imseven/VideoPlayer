import Combine
import Foundation
import ImageIO
import UIKit

struct CGAlbum: Codable, Identifiable, Hashable {
    let id: UUID
    var title: String
    var coverFileName: String?
    var lastReadIndex: Int
    var importedAt: Date
}

struct CGPage: Codable, Identifiable, Hashable {
    let id: UUID
    let albumID: UUID
    let index: Int
    let fileName: String
    let thumbnailFileName: String
}

/// Stores CG images independently from videos. Every imported source is copied to
/// Application Support so the reader never depends on Files/iCloud after import.
@MainActor
final class CGLibraryStore: ObservableObject {
    @Published private(set) var albums: [CGAlbum] = []
    @Published private(set) var pages: [CGPage] = []

    private struct Database: Codable { var albums: [CGAlbum]; var pages: [CGPage] }
    private let fileManager = FileManager.default
    private let root: URL
    private let databaseURL: URL
    private let thumbnailsDirectory: URL

    init() {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        root = support.appendingPathComponent("CalculatorVault/CGAlbums", isDirectory: true)
        thumbnailsDirectory = root.appendingPathComponent("Thumbnails", isDirectory: true)
        databaseURL = root.appendingPathComponent("library.json")
        try? fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: thumbnailsDirectory, withIntermediateDirectories: true)
        load()
    }

    func importImages(from urls: [URL], named requestedTitle: String? = nil) throws {
        guard !urls.isEmpty else { return }
        let id = UUID()
        let albumDirectory = root.appendingPathComponent(id.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: albumDirectory, withIntermediateDirectories: true)
        var imported: [CGPage] = []
        do {
            for (index, sourceURL) in urls.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }).enumerated() {
                let granted = sourceURL.startAccessingSecurityScopedResource()
                defer { if granted { sourceURL.stopAccessingSecurityScopedResource() } }
                let ext = sourceURL.pathExtension.isEmpty ? "jpg" : sourceURL.pathExtension.lowercased()
                let fileName = String(format: "%04d.%@", index + 1, ext)
                let destination = albumDirectory.appendingPathComponent(fileName)
                try fileManager.copyItem(at: sourceURL, to: destination)
                let thumbName = "\(id.uuidString)-\(index).jpg"
                guard CGImageRenderer.writeThumbnail(from: destination, to: thumbnailsDirectory.appendingPathComponent(thumbName)) else { continue }
                imported.append(CGPage(id: UUID(), albumID: id, index: index, fileName: fileName, thumbnailFileName: thumbName))
            }
            guard !imported.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            let fallback = urls[0].deletingPathExtension().lastPathComponent
            let title = requestedTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
            albums.append(CGAlbum(id: id, title: (title?.isEmpty == false ? title! : fallback), coverFileName: imported[0].thumbnailFileName, lastReadIndex: 0, importedAt: Date()))
            pages.append(contentsOf: imported)
            save()
        } catch {
            try? fileManager.removeItem(at: albumDirectory)
            throw error
        }
    }

    func pages(for album: CGAlbum) -> [CGPage] { pages.filter { $0.albumID == album.id }.sorted { $0.index < $1.index } }
    func imageURL(for page: CGPage) -> URL { root.appendingPathComponent(page.albumID.uuidString, isDirectory: true).appendingPathComponent(page.fileName) }
    func thumbnailURL(for page: CGPage) -> URL { thumbnailsDirectory.appendingPathComponent(page.thumbnailFileName) }
    func coverURL(for album: CGAlbum) -> URL? { guard let name = album.coverFileName else { return nil }; return thumbnailsDirectory.appendingPathComponent(name) }

    func rename(_ album: CGAlbum, to title: String) {
        let cleaned = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let index = albums.firstIndex(where: { $0.id == album.id }) else { return }
        albums[index].title = cleaned; save()
    }

    func updateLastRead(albumID: UUID, index: Int) {
        guard let albumIndex = albums.firstIndex(where: { $0.id == albumID }) else { return }
        albums[albumIndex].lastReadIndex = max(0, index); save()
    }

    func delete(_ album: CGAlbum) {
        try? fileManager.removeItem(at: root.appendingPathComponent(album.id.uuidString, isDirectory: true))
        for page in pages(for: album) { try? fileManager.removeItem(at: thumbnailURL(for: page)) }
        pages.removeAll { $0.albumID == album.id }; albums.removeAll { $0.id == album.id }; save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: databaseURL), let value = try? JSONDecoder().decode(Database.self, from: data) else { return }
        albums = value.albums; pages = value.pages
    }
    private func save() {
        guard let data = try? JSONEncoder().encode(Database(albums: albums, pages: pages)) else { return }
        try? data.write(to: databaseURL, options: .atomic)
    }
}

enum CGImageRenderer {
    static func image(at url: URL, maxPixel: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
    static func writeThumbnail(from source: URL, to destination: URL) -> Bool {
        guard let image = image(at: source, maxPixel: 560), let data = image.jpegData(compressionQuality: 0.78) else { return false }
        do { try data.write(to: destination, options: .atomic); return true } catch { return false }
    }
}

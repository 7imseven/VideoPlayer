import AVKit
import SwiftUI
import UniformTypeIdentifiers

struct VideoVaultView: View {
    @ObservedObject var store: VideoLibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCategoryID: UUID?
    @State private var isImporting = false
    @State private var showAddCategory = false
    @State private var categoryName = ""
    @State private var importError: String?

    private var visibleVideos: [VaultVideo] {
        store.videos.filter { selectedCategoryID == nil || $0.categoryID == selectedCategoryID }
            .sorted { $0.importedAt > $1.importedAt }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        categoryBar
                        if visibleVideos.isEmpty {
                            ContentUnavailableView("还没有视频", systemImage: "film", description: Text("从“文件”导入视频后，它会保存在此 App 的私有空间。"))
                                .frame(maxWidth: .infinity, minHeight: 300)
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(visibleVideos) { video in
                                    NavigationLink { VideoPlayerScreen(store: store, video: video) } label: { VideoRow(video: video, categoryName: store.categories.first(where: { $0.id == video.categoryID })?.name) }
                                        .contextMenu { Button(role: .destructive) { store.delete(video: video) } label: { Label("删除视频", systemImage: "trash") } }
                                }
                            }
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("视频资料库")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("返回") { dismiss() } }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showAddCategory = true } label: { Image(systemName: "folder.badge.plus") }
                    Button { isImporting = true } label: { Image(systemName: "plus") }
                }
            }
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.movie]) { result in
                do { try store.importVideo(from: try result.get(), categoryID: selectedCategoryID) }
                catch { importError = "导入失败：\(error.localizedDescription)" }
            }
            .alert("新建分类", isPresented: $showAddCategory) {
                TextField("分类名称", text: $categoryName)
                Button("取消", role: .cancel) { categoryName = "" }
                Button("添加") { store.addCategory(named: categoryName); categoryName = "" }
            }
            .alert("无法导入视频", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) { Button("好", role: .cancel) {} } message: { Text(importError ?? "") }
        }
        .preferredColorScheme(.dark)
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                CategoryPill(title: "全部", selected: selectedCategoryID == nil) { selectedCategoryID = nil }
                ForEach(store.categories) { category in
                    CategoryPill(title: category.name, selected: selectedCategoryID == category.id) { selectedCategoryID = category.id }
                }
            }
        }
    }
}

private struct CategoryPill: View {
    let title: String; let selected: Bool; let action: () -> Void
    var body: some View { Button(title, action: action).buttonStyle(.borderedProminent).tint(selected ? .cyan : .gray.opacity(0.4)) }
}

private struct VideoRow: View {
    let video: VaultVideo; let categoryName: String?
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "play.rectangle.fill").font(.system(size: 34)).foregroundStyle(.cyan)
            VStack(alignment: .leading, spacing: 5) { Text(video.title).font(.headline).lineLimit(1); Text(categoryName ?? "未分类").font(.caption).foregroundStyle(.secondary) }
            Spacer(); Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }.padding(16).background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct VideoPlayerScreen: View {
    @ObservedObject var store: VideoLibraryStore
    let video: VaultVideo
    @State private var player: AVPlayer?
    @State private var rate: Float = 1
    @State private var showBookmarks = false

    var body: some View {
        VStack(spacing: 20) {
            Group {
                if let player { VideoPlayer(player: player).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)) }
                else { ProgressView().frame(height: 230) }
            }.frame(maxWidth: .infinity).aspectRatio(16/9, contentMode: .fit)

            HStack(spacing: 18) {
                control("gobackward.15") { seek(by: -15) }
                control(rate == 2 ? "2x" : "1x") { toggleRate() }
                control("goforward.15") { seek(by: 15) }
                control("bookmark") { saveBookmark() }
                control("list.bullet") { showBookmarks = true }
            }
            Spacer()
        }
        .padding(20)
        .background(Color.black.ignoresSafeArea())
        .navigationTitle(video.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if player == nil { player = AVPlayer(url: store.fileURL(for: video)) } }
        .onDisappear { player?.pause() }
        .sheet(isPresented: $showBookmarks) { BookmarkList(bookmarks: store.bookmarks(for: video.id)) { seek(to: $0.seconds); showBookmarks = false } }
    }

    private func control(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if symbol.hasSuffix("x") { Text(symbol).font(.headline) }
                else { Image(systemName: symbol).font(.title3) }
            }
            .frame(width: 46, height: 46)
            .background(.white.opacity(0.13), in: Circle())
        }
    }
    private func seek(by seconds: Double) { guard let player else { return }; let current = player.currentTime().seconds; seek(to: max(0, current + seconds)) }
    private func seek(to seconds: Double) { player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600)) }
    private func toggleRate() { guard let player else { return }; rate = rate == 1 ? 2 : 1; player.rate = rate }
    private func saveBookmark() { guard let seconds = player?.currentTime().seconds else { return }; store.addBookmark(videoID: video.id, at: seconds) }
}

private struct BookmarkList: View {
    let bookmarks: [VideoBookmark]; let select: (VideoBookmark) -> Void
    var body: some View {
        NavigationStack { List(bookmarks) { bookmark in Button { select(bookmark) } label: { Text(timeText(bookmark.seconds)).font(.headline) } }.overlay { if bookmarks.isEmpty { ContentUnavailableView("暂无收藏节点", systemImage: "bookmark") } }.navigationTitle("收藏节点") }
    }
    private func timeText(_ seconds: Double) -> String { String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60) }
}

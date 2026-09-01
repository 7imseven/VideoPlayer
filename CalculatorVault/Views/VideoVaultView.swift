import AVFoundation
import AVKit
import Combine
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct VideoVaultView: View {
    @ObservedObject var store: VideoLibraryStore
    var embedded = false
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCategoryID: UUID?
    @State private var isImporting = false
    @State private var showCategoryManager = false
    @State private var importError: String?
    @State private var videoToRename: VaultVideo?
    @State private var renameText = ""
    @State private var searchText = ""
    @State private var sortOrder: SortOrder = .recent
    @State private var importCount = 0

    private enum SortOrder: String, CaseIterable, Identifiable { case recent = "最近导入", title = "名称"; var id: String { rawValue } }

    private var visibleVideos: [VaultVideo] {
        let filtered = store.videos.filter { video in
            (selectedCategoryID == nil || video.categoryID == selectedCategoryID) && (searchText.isEmpty || video.title.localizedCaseInsensitiveContains(searchText))
        }
        return filtered.sorted { sortOrder == .recent ? $0.importedAt > $1.importedAt : $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        Group {
            if embedded { vaultContent } else { NavigationStack { vaultContent } }
        }
    }

    private var vaultContent: some View {
            ZStack {
                LinearGradient(colors: [.black, Color(red: 0.04, green: 0.07, blue: 0.12)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("我的视频").font(.title2.bold())
                                Text("仅保存在本机私有空间").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button { isImporting = true } label: { Label("导入视频", systemImage: "plus") }
                                .buttonStyle(.borderedProminent).tint(.cyan)
                        }

                        categoryBar
                        if importCount > 0 { ProgressView("正在导入 \(importCount) 个视频…") }
                        Button { showCategoryManager = true } label: {
                            Label("分类管理", systemImage: "folder.badge.gearshape")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        if visibleVideos.isEmpty {
                            ContentUnavailableView("还没有视频", systemImage: "film", description: Text("点击“导入视频”从文件 App 添加视频。"))
                                .frame(maxWidth: .infinity, minHeight: 260)
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(visibleVideos) { video in
                                    NavigationLink { VideoPlayerScreen(store: store, video: video) } label: {
                                        VideoRow(video: video, categoryName: store.categories.first(where: { $0.id == video.categoryID })?.name, thumbnailURL: store.thumbnailURL(for: video))
                                    }
                                    .contextMenu {
                                        Button { videoToRename = video; renameText = video.title } label: { Label("重命名", systemImage: "pencil") }
                                        Menu { Button("未分类") { store.move(video: video, to: nil) }; ForEach(store.categories) { category in Button(category.name) { store.move(video: video, to: category.id) } } } label: { Label("移动到分类", systemImage: "folder") }
                                        Button(role: .destructive) { store.delete(video: video) } label: { Label("删除视频", systemImage: "trash") }
                                    }
                                }
                            }
                        }
                    }.padding(20)
                }
            }
            .navigationTitle("视频资料库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !embedded { ToolbarItem(placement: .topBarLeading) { Button("返回") { dismiss() } } }
                ToolbarItem(placement: .topBarTrailing) { Menu { Picker("排序", selection: $sortOrder) { ForEach(SortOrder.allCases) { Text($0.rawValue).tag($0) } } } label: { Image(systemName: "arrow.up.arrow.down") } }
            }
            .searchable(text: $searchText, prompt: "搜索视频名称")
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.movie], allowsMultipleSelection: true) { result in
                do {
                    let urls = try result.get()
                    importCount = urls.count
                    for url in urls { try store.importVideo(from: url, categoryID: selectedCategoryID); importCount -= 1 }
                }
                catch { importError = "导入失败：\(error.localizedDescription)" }
                importCount = 0
            }
            .sheet(isPresented: $showCategoryManager) { CategoryManager(store: store) }
            .alert("重命名视频", isPresented: Binding(get: { videoToRename != nil }, set: { if !$0 { videoToRename = nil } })) {
                TextField("视频名称", text: $renameText)
                Button("取消", role: .cancel) { videoToRename = nil }
                Button("保存") { if let videoToRename { store.rename(video: videoToRename, to: renameText) }; videoToRename = nil }
            }
            .alert("无法导入视频", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) { Button("好", role: .cancel) {} } message: { Text(importError ?? "") }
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
    var body: some View { Button(title, action: action).buttonStyle(.borderedProminent).tint(selected ? .cyan : .gray.opacity(0.35)) }
}

private struct CategoryManager: View {
    @ObservedObject var store: VideoLibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    var body: some View {
        NavigationStack {
            List {
                Section("新建分类") { HStack { TextField("例如：课程", text: $name); Button("添加") { store.addCategory(named: name); name = "" }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) } }
                Section("已有分类") { ForEach(store.categories) { category in Text(category.name) }.onDelete { indexSet in for index in indexSet.sorted(by: >) { store.deleteCategory(store.categories[index]) } } }
            }
            .navigationTitle("分类管理")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } } }
        }
    }
}

private struct VideoRow: View {
    let video: VaultVideo; let categoryName: String?; let thumbnailURL: URL?
    var body: some View {
        HStack(spacing: 14) {
            ThumbnailImage(url: thumbnailURL).frame(width: 118, height: 70).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                Text(video.title).font(.headline).lineLimit(2).multilineTextAlignment(.leading)
                Label(categoryName ?? "未分类", systemImage: "folder").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(); Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }.padding(10).background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct ThumbnailImage: View {
    let url: URL?
    var body: some View {
        Group {
            if let url, let image = UIImage(contentsOfFile: url.path) { Image(uiImage: image).resizable().scaledToFill() }
            else { ZStack { Color.white.opacity(0.10); Image(systemName: "play.rectangle.fill").font(.title2).foregroundStyle(.cyan) } }
        }.clipped()
    }
}

private struct VideoPlayerScreen: View {
    @ObservedObject var store: VideoLibraryStore
    let video: VaultVideo
    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var rate: Float = 1
    @State private var showBookmarks = false
    @State private var showBookmarkEditor = false
    @State private var bookmarkSeconds = 0.0
    @State private var currentTime = 0.0
    @State private var duration = 0.0
    @State private var isScrubbing = false
    @State private var previewImage: UIImage?
    @State private var lastPreviewRequest = Date.distantPast

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(spacing: 0) {
                    if let player {
                        SystemPlayerView(player: player, onSeek: { seconds in currentTime = seconds })
                    } else { ProgressView().frame(maxWidth: .infinity).frame(height: 320) }
                }
                .frame(height: max(320, UIScreen.main.bounds.height * 0.48))
                .background(.black)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                VStack(alignment: .leading, spacing: 7) {
                    Text(video.title).font(.title3.bold())
                    Text("本地视频 · 播放进度仅保存在本机").font(.caption).foregroundStyle(.secondary)
                }

                VStack(spacing: 8) {
                    ZStack(alignment: .bottom) {
                        Slider(value: Binding(get: { currentTime }, set: { value in currentTime = value; requestPreview(at: value) }), in: 0...max(duration, 1), onEditingChanged: { editing in
                        isScrubbing = editing
                        if !editing { seek(to: currentTime); previewImage = nil }
                    })
                        .padding(.top, isScrubbing ? 102 : 0)
                        if isScrubbing, let previewImage {
                            VStack(spacing: 5) {
                                Image(uiImage: previewImage).resizable().scaledToFill().frame(width: 152, height: 86).clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                Text(timeText(currentTime)).font(.caption.monospacedDigit()).padding(.horizontal, 8).padding(.vertical, 4).background(.black.opacity(0.7), in: Capsule())
                            }
                            .offset(y: -27)
                        }
                    }
                    HStack { Text(timeText(currentTime)); Spacer(); Text(timeText(duration)) }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    control("gobackward.15", label: "后退") { seek(by: -15) }
                    control(isPlaying ? "pause.fill" : "play.fill", label: isPlaying ? "暂停" : "播放") { togglePlay() }
                    control("goforward.15", label: "前进") { seek(by: 15) }
                    control(rate == 2 ? "2x" : "1x", label: "倍速") { toggleRate() }
                }
                HStack(spacing: 12) {
                    wideControl("bookmark.fill", title: "收藏当前节点") { beginBookmark() }
                    wideControl("list.bullet", title: "收藏列表") { showBookmarks = true }
                }
            }.padding(20)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("正在播放")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if player == nil {
                let newPlayer = AVPlayer(url: store.fileURL(for: video))
                if let position = video.lastPlaybackSeconds, position > 0 { newPlayer.seek(to: CMTime(seconds: position, preferredTimescale: 600)); currentTime = position }
                player = newPlayer
            }
        }
        .onReceive(Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()) { _ in
            guard let player else { return }
            isPlaying = player.timeControlStatus == .playing
            let playerDuration = player.currentItem?.duration.seconds ?? 0
            if playerDuration.isFinite, playerDuration > 0 { duration = playerDuration }
            if !isScrubbing { let seconds = player.currentTime().seconds; if seconds.isFinite { currentTime = seconds } }
        }
        .onDisappear { player?.pause(); store.updatePlaybackPosition(videoID: video.id, seconds: currentTime); OrientationLock.set(.portrait); isPlaying = false }
        .sheet(isPresented: $showBookmarks) { BookmarkList(store: store, bookmarks: store.bookmarks(for: video.id)) { seek(to: $0.seconds); showBookmarks = false } }
        .sheet(isPresented: $showBookmarkEditor) { BookmarkEditor(seconds: bookmarkSeconds) { note in store.addBookmark(videoID: video.id, at: bookmarkSeconds, note: note); showBookmarkEditor = false } }
    }

    private func control(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { VStack(spacing: 7) { if symbol.hasSuffix("x") { Text(symbol).font(.headline) } else { Image(systemName: symbol).font(.title3) }; Text(label).font(.caption2) }.frame(maxWidth: .infinity).padding(.vertical, 12).background(.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 15, style: .continuous)) }
    }
    private func wideControl(_ symbol: String, title: String, action: @escaping () -> Void) -> some View { Button(action: action) { Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 15).background(.cyan.opacity(0.17), in: RoundedRectangle(cornerRadius: 15, style: .continuous)) } }
    private func seek(by seconds: Double) { guard let player else { return }; seek(to: max(0, player.currentTime().seconds + seconds)) }
    private func seek(to seconds: Double) { player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600)) }
    private func togglePlay() { guard let player else { return }; isPlaying.toggle(); isPlaying ? player.playImmediately(atRate: rate) : player.pause() }
    private func toggleRate() { guard let player else { return }; rate = rate == 1 ? 2 : 1; if isPlaying { player.rate = rate } }
    private func beginBookmark() { guard let seconds = player?.currentTime().seconds else { return }; bookmarkSeconds = seconds; showBookmarkEditor = true }
    private func timeText(_ seconds: Double) -> String { guard seconds.isFinite else { return "00:00" }; let value = max(0, Int(seconds)); return value >= 3600 ? String(format: "%d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60) : String(format: "%02d:%02d", value / 60, value % 60) }
    private func requestPreview(at seconds: Double) {
        guard Date().timeIntervalSince(lastPreviewRequest) > 0.12 else { return }
        lastPreviewRequest = Date()
        let url = store.fileURL(for: video)
        DispatchQueue.global(qos: .userInitiated).async {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 300, height: 170)
            guard let image = try? generator.copyCGImage(at: CMTime(seconds: seconds, preferredTimescale: 600), actualTime: nil) else { return }
            DispatchQueue.main.async { previewImage = UIImage(cgImage: image) }
        }
    }
}

/// Uses Apple's production player UI instead of a hand-built AVPlayerLayer.
/// It provides the native full-screen transition, exit control, AirPlay and transport bar.
private struct SystemPlayerView: UIViewControllerRepresentable {
    let player: AVPlayer
    let onSeek: (Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(player: player, onSeek: onSeek) }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.delegate = context.coordinator
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.entersFullScreenWhenPlaybackBegins = false
        controller.exitsFullScreenWhenPlaybackEnds = false
        controller.view.backgroundColor = .black
        controller.loadViewIfNeeded()
        context.coordinator.attachPanGesture(to: controller)
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player { controller.player = player }
    }

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate, UIGestureRecognizerDelegate {
        let player: AVPlayer
        let onSeek: (Double) -> Void
        private var startTime = 0.0
        private weak var indicator: UILabel?

        init(player: AVPlayer, onSeek: @escaping (Double) -> Void) {
            self.player = player
            self.onSeek = onSeek
        }

        func attachPanGesture(to controller: AVPlayerViewController) {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.delegate = self
            pan.cancelsTouchesInView = false
            controller.view.addGestureRecognizer(pan)

            let indicator = UILabel()
            indicator.textAlignment = .center
            indicator.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
            indicator.textColor = .white
            indicator.backgroundColor = UIColor.black.withAlphaComponent(0.72)
            indicator.layer.cornerRadius = 16
            indicator.clipsToBounds = true
            indicator.alpha = 0
            indicator.translatesAutoresizingMaskIntoConstraints = false
            guard let overlay = controller.contentOverlayView else { return }
            overlay.addSubview(indicator)
            NSLayoutConstraint.activate([
                indicator.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
                indicator.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
                indicator.widthAnchor.constraint(greaterThanOrEqualToConstant: 112),
                indicator.heightAnchor.constraint(equalToConstant: 42)
            ])
            self.indicator = indicator
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let duration = player.currentItem?.duration.seconds ?? 0
            guard duration.isFinite, duration > 0 else { return }
            if recognizer.state == .began { startTime = max(0, player.currentTime().seconds) }
            let translation = recognizer.translation(in: view)
            let target = min(max(startTime + Double(translation.x / max(view.bounds.width, 1)) * duration, 0), duration)
            indicator?.text = timeText(target)
            indicator?.alpha = recognizer.state == .ended || recognizer.state == .cancelled ? 0 : 1
            if recognizer.state == .ended || recognizer.state == .cancelled {
                player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
                onSeek(target)
            }
        }

        func playerViewController(_ playerViewController: AVPlayerViewController, willBeginFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator) {
            OrientationLock.set(.allButUpsideDown)
        }

        func playerViewController(_ playerViewController: AVPlayerViewController, willEndFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator) {
            OrientationLock.set(.portrait)
        }

        private func timeText(_ seconds: Double) -> String {
            let value = max(0, Int(seconds))
            return value >= 3600 ? String(format: "%d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60) : String(format: "%02d:%02d", value / 60, value % 60)
        }
    }
}

private struct BookmarkEditor: View {
    let seconds: Double; let save: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    var body: some View { NavigationStack { Form { Section("收藏位置") { Text(timeText(seconds)) }; Section("备注（可选）") { TextField("例如：重点讲解", text: $note, axis: .vertical).lineLimit(3...6) } }.navigationTitle("收藏节点").toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("保存") { save(note.isEmpty ? nil : note) } } } } }
    private func timeText(_ seconds: Double) -> String { String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60) }
}

private struct BookmarkList: View {
    @ObservedObject var store: VideoLibraryStore
    let bookmarks: [VideoBookmark]; let select: (VideoBookmark) -> Void
    @State private var editingBookmark: VideoBookmark?
    @State private var noteText = ""
    var body: some View {
        NavigationStack {
            List(bookmarks) { bookmark in
                Button { select(bookmark) } label: {
                    VStack(alignment: .leading, spacing: 5) { Text(timeText(bookmark.seconds)).font(.headline); if let note = bookmark.note, !note.isEmpty { Text(note).font(.subheadline).foregroundStyle(.secondary) } }
                }
                .contextMenu {
                    Button { editingBookmark = bookmark; noteText = bookmark.note ?? "" } label: { Label("编辑备注", systemImage: "pencil") }
                    Button(role: .destructive) { store.deleteBookmark(bookmark) } label: { Label("删除节点", systemImage: "trash") }
                }
            }
            .overlay { if bookmarks.isEmpty { ContentUnavailableView("暂无收藏节点", systemImage: "bookmark") } }
            .navigationTitle("收藏节点")
            .alert("编辑备注", isPresented: Binding(get: { editingBookmark != nil }, set: { if !$0 { editingBookmark = nil } })) { TextField("备注", text: $noteText); Button("取消", role: .cancel) { editingBookmark = nil }; Button("保存") { if let editingBookmark { store.updateBookmark(editingBookmark, note: noteText) }; editingBookmark = nil } }
        }
    }
    private func timeText(_ seconds: Double) -> String { String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60) }
}

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CGVaultView: View {
    @ObservedObject var store: CGLibraryStore
    @State private var importing = false
    @State private var error: String?
    @State private var renameTarget: CGAlbum?
    @State private var renameText = ""

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) { Text("CG 图集").font(.title2.bold()); Text("图片仅保存在本机私有空间").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Button { importing = true } label: { Label("导入图集", systemImage: "plus") }.buttonStyle(.borderedProminent).tint(.pink)
                }
                if store.albums.isEmpty {
                    ContentUnavailableView("还没有 CG 图集", systemImage: "photo.on.rectangle.angled", description: Text("一次选择多张图片，即可建立一个私密图集。"))
                        .frame(maxWidth: .infinity, minHeight: 330)
                } else {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(store.albums.sorted { $0.importedAt > $1.importedAt }) { album in
                            NavigationLink { CGAlbumGridView(store: store, album: album) } label: { AlbumCard(album: album, coverURL: store.coverURL(for: album), pageCount: store.pages(for: album).count) }
                                .contextMenu {
                                    Button { renameTarget = album; renameText = album.title } label: { Label("重命名", systemImage: "pencil") }
                                    Button(role: .destructive) { store.delete(album) } label: { Label("删除图集", systemImage: "trash") }
                                }
                        }
                    }
                }
            }.padding(20)
        }
        .navigationTitle("CG")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            do { try store.importImages(from: result.get()) } catch { self.error = "导入失败：\(error.localizedDescription)" }
        }
        .alert("重命名图集", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) { TextField("图集名称", text: $renameText); Button("取消", role: .cancel) { renameTarget = nil }; Button("保存") { if let renameTarget { store.rename(renameTarget, to: renameText) }; renameTarget = nil } }
        .alert("无法导入图集", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("好", role: .cancel) {} } message: { Text(error ?? "") }
    }
}

private struct AlbumCard: View {
    let album: CGAlbum; let coverURL: URL?; let pageCount: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            LocalImage(url: coverURL).frame(height: 176).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(album.title).font(.subheadline.weight(.semibold)).lineLimit(1).foregroundStyle(.primary)
            Text("\(pageCount) 张 · 上次看到第 \(min(album.lastReadIndex + 1, max(pageCount, 1))) 张").font(.caption2).foregroundStyle(.secondary)
        }.padding(8).background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct CGAlbumGridView: View {
    @ObservedObject var store: CGLibraryStore
    let album: CGAlbum
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    var body: some View {
        let items = store.pages(for: album)
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(items) { page in
                    NavigationLink { CGReaderScreen(store: store, album: album, startIndex: page.index) } label: {
                        ZStack(alignment: .bottomLeading) {
                            LocalImage(url: store.thumbnailURL(for: page)).frame(height: 225).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            Text("\(page.index + 1)").font(.caption.monospacedDigit().weight(.bold)).padding(7).background(.black.opacity(0.7), in: Capsule()).padding(8)
                        }
                    }
                }
            }.padding(14)
        }
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LocalImage: View {
    let url: URL?
    var body: some View { Group { if let url, let image = UIImage(contentsOfFile: url.path) { Image(uiImage: image).resizable().scaledToFill() } else { ZStack { Color.white.opacity(0.08); Image(systemName: "photo").foregroundStyle(.secondary) } } }.clipped() }
}

struct CGReaderScreen: View {
    @ObservedObject var store: CGLibraryStore
    let album: CGAlbum
    let startIndex: Int
    @Environment(\.dismiss) private var dismiss
    @State private var currentIndex: Int = 0
    @State private var controlsVisible = true
    var body: some View {
        let items = store.pages(for: album)
        ZStack {
            Color.black.ignoresSafeArea()
            CGPagedReader(urls: items.map { store.imageURL(for: $0) }, startIndex: startIndex, currentIndex: $currentIndex, onTap: { withAnimation(.easeOut(duration: 0.18)) { controlsVisible.toggle() } })
                .ignoresSafeArea()
            if controlsVisible {
                VStack {
                    HStack { Button { dismiss() } label: { Image(systemName: "chevron.down").font(.title3.weight(.bold)).frame(width: 42, height: 42).background(.black.opacity(0.55), in: Circle()) }; Spacer(); Text("\(min(currentIndex + 1, items.count)) / \(items.count)").font(.subheadline.monospacedDigit().weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 8).background(.black.opacity(0.55), in: Capsule()) }.padding(.horizontal, 18).padding(.top, 12)
                    Spacer()
                }.foregroundStyle(.white)
            }
        }
        .navigationBarBackButtonHidden()
        .onAppear { currentIndex = startIndex }
        .onChange(of: currentIndex) { _, value in store.updateLastRead(albumID: album.id, index: value) }
    }
}

private struct CGPagedReader: UIViewControllerRepresentable {
    let urls: [URL]; let startIndex: Int; @Binding var currentIndex: Int; let onTap: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> CGReaderController { let controller = CGReaderController(urls: urls, startIndex: startIndex); controller.onPageChanged = { context.coordinator.parent.currentIndex = $0 }; controller.onTap = onTap; return controller }
    func updateUIViewController(_ uiViewController: CGReaderController, context: Context) {}
    final class Coordinator { var parent: CGPagedReader; init(_ parent: CGPagedReader) { self.parent = parent } }
}

private final class CGReaderController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDataSourcePrefetching {
    let urls: [URL]; var onPageChanged: ((Int) -> Void)?; var onTap: (() -> Void)?
    private let collection: UICollectionView
    private let startIndex: Int
    init(urls: [URL], startIndex: Int) {
        self.urls = urls
        self.startIndex = startIndex
        let layout = UICollectionViewFlowLayout(); layout.scrollDirection = .horizontal; layout.minimumLineSpacing = 0; layout.minimumInteritemSpacing = 0
        collection = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(nibName: nil, bundle: nil)
        collection.isPagingEnabled = true; collection.showsHorizontalScrollIndicator = false; collection.backgroundColor = .black; collection.dataSource = self; collection.delegate = self; collection.prefetchDataSource = self; collection.register(CGPageCell.self, forCellWithReuseIdentifier: "page")
        collection.contentInsetAdjustmentBehavior = .never
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func loadView() { view = collection; let tap = UITapGestureRecognizer(target: self, action: #selector(tapped)); tap.cancelsTouchesInView = false; collection.addGestureRecognizer(tap) }
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); guard urls.indices.contains(startIndex) else { return }; collection.scrollToItem(at: IndexPath(item: startIndex, section: 0), at: .centeredHorizontally, animated: false); onPageChanged?(startIndex) }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); guard let layout = collection.collectionViewLayout as? UICollectionViewFlowLayout else { return }; if layout.itemSize != collection.bounds.size { layout.itemSize = collection.bounds.size; layout.invalidateLayout() } }
    @objc private func tapped() { onTap?() }
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { urls.count }
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell { let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "page", for: indexPath) as! CGPageCell; cell.configure(url: urls[indexPath.item]); return cell }
    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) { indexPaths.forEach { CGPageImageCache.shared.prefetch(url: urls[$0.item]) } }
    func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {}
    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) { let page = Int(round(scrollView.contentOffset.x / max(scrollView.bounds.width, 1))); onPageChanged?(min(max(page, 0), max(urls.count - 1, 0))) }
}

private final class CGPageCell: UICollectionViewCell, UIScrollViewDelegate {
    private let zoom = UIScrollView(); private let imageView = UIImageView(); private var url: URL?
    override init(frame: CGRect) { super.init(frame: frame); zoom.minimumZoomScale = 1; zoom.maximumZoomScale = 4; zoom.delegate = self; zoom.showsVerticalScrollIndicator = false; zoom.showsHorizontalScrollIndicator = false; imageView.contentMode = .scaleAspectFit; zoom.addSubview(imageView); contentView.addSubview(zoom); zoom.translatesAutoresizingMaskIntoConstraints = false; imageView.translatesAutoresizingMaskIntoConstraints = false; NSLayoutConstraint.activate([zoom.leadingAnchor.constraint(equalTo: contentView.leadingAnchor), zoom.trailingAnchor.constraint(equalTo: contentView.trailingAnchor), zoom.topAnchor.constraint(equalTo: contentView.topAnchor), zoom.bottomAnchor.constraint(equalTo: contentView.bottomAnchor), imageView.leadingAnchor.constraint(equalTo: zoom.contentLayoutGuide.leadingAnchor), imageView.trailingAnchor.constraint(equalTo: zoom.contentLayoutGuide.trailingAnchor), imageView.topAnchor.constraint(equalTo: zoom.contentLayoutGuide.topAnchor), imageView.bottomAnchor.constraint(equalTo: zoom.contentLayoutGuide.bottomAnchor), imageView.widthAnchor.constraint(equalTo: zoom.frameLayoutGuide.widthAnchor), imageView.heightAnchor.constraint(equalTo: zoom.frameLayoutGuide.heightAnchor)]) ; let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped(_:))); doubleTap.numberOfTapsRequired = 2; zoom.addGestureRecognizer(doubleTap) }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func prepareForReuse() { super.prepareForReuse(); url = nil; imageView.image = nil; zoom.zoomScale = 1 }
    func configure(url: URL) { self.url = url; if let image = CGPageImageCache.shared.image(for: url) { imageView.image = image; return }; CGPageImageCache.shared.load(url: url) { [weak self] image in guard self?.url == url else { return }; self?.imageView.image = image } }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }
    @objc private func doubleTapped(_ recognizer: UITapGestureRecognizer) { zoom.setZoomScale(zoom.zoomScale > 1 ? 1 : 2.5, animated: true) }
}

private final class CGPageImageCache {
    static let shared = CGPageImageCache(); private let cache = NSCache<NSURL, UIImage>(); private let queue = DispatchQueue(label: "cg.image.decode", qos: .userInitiated)
    private init() { cache.countLimit = 5 }
    func image(for url: URL) -> UIImage? { cache.object(forKey: url as NSURL) }
    func prefetch(url: URL) { guard image(for: url) == nil else { return }; load(url: url) { _ in } }
    func load(url: URL, completion: @escaping (UIImage?) -> Void) { if let image = image(for: url) { completion(image); return }; queue.async { let image = CGImageRenderer.image(at: url, maxPixel: 3000); if let image { self.cache.setObject(image, forKey: url as NSURL) }; DispatchQueue.main.async { completion(image) } } }
}

import SwiftUI

struct PrivateLibraryView: View {
    @ObservedObject var videoLibrary: VideoLibraryStore
    @ObservedObject var cgLibrary: CGLibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var section = 0
    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [.black, Color(red: 0.04, green: 0.07, blue: 0.12)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                Group { if section == 0 { VideoVaultView(store: videoLibrary, embedded: true) } else { CGVaultView(store: cgLibrary) } }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("返回") { dismiss() } }
                ToolbarItem(placement: .principal) { Picker("资料类型", selection: $section) { Text("视频").tag(0); Text("CG").tag(1) }.pickerStyle(.segmented).frame(width: 150) }
            }
        }.preferredColorScheme(.dark)
    }
}

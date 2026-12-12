import SwiftUI
import PhotosUI
import AVFoundation

@main
struct MyStatusApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

struct Movie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("input.mov")
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Movie(url: dest)
        }
    }
}

struct ContentView: View {
    @State private var item: PhotosPickerItem?
    @State private var status = "Video ekak select karanna"
    @State private var shareURLs: [URL] = []
    @State private var showShare = false

    var body: some View {
        VStack(spacing: 20) {
            PhotosPicker(selection: $item, matching: .videos) {
                Text("Video select karanna")
            }
            Text(status)
        }
        .onChange(of: item) { newItem in
            guard let newItem else { return }
            status = "Kapanawa, tikak inna..."
            Task {
                if let movie = try? await newItem.loadTransferable(type: Movie.self) {
                    let parts = await split(url: movie.url)
                    shareURLs = parts
                    status = "\(parts.count) clips haduna"
                    showShare = true
                }
            }
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareURLs) }
    }
}

func split(url: URL) async -> [URL] {
    let asset = AVURLAsset(url: url)
    guard let dur = try? await asset.load(.duration) else { return [] }
    let total = CMTimeGetSeconds(dur)
    var results: [URL] = []
    var start = 0.0
    var n = 1
    while start < total {
        let len = min(30.0, total - start)
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("part_\(n).mp4")
        try? FileManager.default.removeItem(at: out)
        if let s = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) {
            s.outputURL = out
            s.outputFileType = .mp4
            s.timeRange = CMTimeRange(
                start: CMTime(seconds: start, preferredTimescale: 600),
                duration: CMTime(seconds: len, preferredTimescale: 600))
            await s.export()
            if s.status == .completed { results.append(out) }
        }
        start += 30
        n += 1
    }
    return results
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

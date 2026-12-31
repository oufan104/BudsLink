import SwiftUI
import AVFoundation
import PhotosUI
import UIKit

struct HeroVideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let dest = docs.appendingPathComponent("hero_video.mov")
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Self(url: dest)
        }
    }
}

final class LoopingVideoPlayerView: UIView {
    private var queuePlayer: AVQueuePlayer?
    private var playerLooper: AVPlayerLooper?
    private var playerLayer: AVPlayerLayer?
    private var tracksObservation: NSKeyValueObservation?
    private var foregroundObserver: NSObjectProtocol?
    private var activeObserver: NSObjectProtocol?

    override init(frame: CGRect) {
        super.init(frame: frame)
        registerLifecycleObservers()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerLifecycleObservers()
    }

    deinit {
        if let obs = foregroundObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        if let obs = activeObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        stop()
    }

    private func registerLifecycleObservers() {
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resumeIfNeeded()
        }
        activeObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resumeIfNeeded()
        }
    }

    private func ensureAmbientAudioSession() {
        // 绝不调用 setActive(true)，只声明 .ambient + .mixWithOthers，零打断背景音乐
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }

    private func disableAudioTracks(in item: AVPlayerItem) {
        for track in item.tracks where track.assetTrack?.mediaType == .audio {
            track.isEnabled = false
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = bounds
    }

    func resumeIfNeeded() {
        ensureAmbientAudioSession()
        guard let player = queuePlayer else { return }
        player.isMuted = true
        player.volume = 0
        if player.timeControlStatus != .playing {
            player.play()
        }
    }

    func load(url: URL) {
        stop()
        ensureAmbientAudioSession()

        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        disableAudioTracks(in: item)

        // 监听轨道加载完成后立即禁用所有音轨，彻底切断音频管线
        tracksObservation = item.observe(\.status, options: [.new, .initial]) { [weak self] observedItem, _ in
            DispatchQueue.main.async {
                self?.disableAudioTracks(in: observedItem)
            }
        }

        let player = AVQueuePlayer()
        player.isMuted = true
        player.volume = 0
        player.automaticallyWaitsToMinimizeStalling = false
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.actionAtItemEnd = .none

        let looper = AVPlayerLooper(player: player, templateItem: item)
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspectFill
        layer.frame = bounds
        self.layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        self.layer.addSublayer(layer)

        self.queuePlayer = player
        self.playerLooper = looper
        self.playerLayer = layer
        player.play()
    }

    func stop() {
        tracksObservation?.invalidate()
        tracksObservation = nil
        queuePlayer?.pause()
        playerLooper = nil
        queuePlayer = nil
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
    }
}

struct LoopingVideoRepresentable: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> LoopingVideoPlayerView {
        let view = LoopingVideoPlayerView()
        view.backgroundColor = .black
        view.load(url: url)
        return view
    }

    func updateUIView(_ uiView: LoopingVideoPlayerView, context: Context) {
        // Reload only handled via .id(videoURL)
    }
}

struct HeroMediaView: View {
    let videoURL: URL?
    let deviceName: String
    let statusLine: String
    let codecTag: String

    @State private var breathe = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black

            if let videoURL, FileManager.default.fileExists(atPath: videoURL.path) {
                LoopingVideoRepresentable(url: videoURL)
                    .id(videoURL.lastPathComponent + "\(FileManager.default.fileExists(atPath: videoURL.path))")
                    .clipped()
            } else {
                Image("BudsHero")
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(breathe ? 1.035 : 0.99)
                    .offset(y: breathe ? -4 : 2)
                    .animation(.easeInOut(duration: 4.5).repeatForever(autoreverses: true), value: breathe)
                    .onAppear { breathe = true }
            }

            // OLED 边缘黑色羽化，完美融入纯黑背景
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.35), location: 0.0),
                    .init(color: .clear, location: 0.2),
                    .init(color: .clear, location: 0.62),
                    .init(color: .black, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(deviceName)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                    Text(statusLine)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(white: 0.62))
                }
                Spacer()
                Text(codecTag)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Color(red: 0.04, green: 0.52, blue: 1.0))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 0.6))
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .frame(height: 238)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.09), lineWidth: 0.8)
        )
    }
}

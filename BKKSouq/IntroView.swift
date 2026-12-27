import SwiftUI
import AVFoundation

/// One-time silent intro on cold launch: the approved maroon brand splash
/// (bundled splash.mp4 — the file has no audio track at all).
/// Plays once, tap anywhere to skip, then ContentView crossfades to the site.
struct IntroView: View {
  let onFinish: () -> Void
  var body: some View {
    ZStack {
      Color(red: 0.439, green: 0.043, blue: 0.161) // #700B29 — the video's maroon brand colour
      IntroPlayer(onFinish: onFinish)
    }
    .ignoresSafeArea()
    .contentShape(Rectangle())
    .onTapGesture { onFinish() }
  }
}

private struct IntroPlayer: UIViewRepresentable {
  let onFinish: () -> Void
  func makeUIView(context: Context) -> PlayerView {
    let view = PlayerView()
    view.onFinish = onFinish
    view.start()
    return view
  }
  func updateUIView(_ uiView: PlayerView, context: Context) {}
  static func dismantleUIView(_ uiView: PlayerView, coordinator: ()) { uiView.stop() }
}

private final class PlayerView: UIView {
  var onFinish: (() -> Void)?
  private var player: AVPlayer?
  private var endObserver: NSObjectProtocol?
  private var finished = false

  override class var layerClass: AnyClass { AVPlayerLayer.self }
  private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

  func start() {
    let maroon = UIColor(red: 0.439, green: 0.043, blue: 0.161, alpha: 1) // #700B29
    backgroundColor = maroon
    playerLayer.backgroundColor = maroon.cgColor
    playerLayer.videoGravity = .resizeAspectFill
    guard let url = Bundle.main.url(forResource: "splash", withExtension: "mp4") else { finish(); return }
    let item = AVPlayerItem(url: url)
    let p = AVPlayer(playerItem: item)
    p.isMuted = true
    player = p
    playerLayer.player = p
    endObserver = NotificationCenter.default.addObserver(
      forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
    ) { [weak self] _ in self?.finish() }
    p.play()
    // Safety net: the intro must never trap the user.
    DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in self?.finish() }
  }

  func stop() {
    player?.pause()
    if let o = endObserver { NotificationCenter.default.removeObserver(o); endObserver = nil }
  }

  private func finish() {
    guard !finished else { return }
    finished = true
    onFinish?()
  }
}

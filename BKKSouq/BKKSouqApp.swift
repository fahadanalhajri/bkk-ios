import SwiftUI
import OneSignalFramework

/// Push notifications (OneSignal) for BKK Souq.
enum PushConfig {
  static let oneSignalAppID = "4d67639c-bdf6-4c6c-a260-85502a07b9b9"
}

/// Holds the URL of a tapped notification until the WebView exists and can load it.
/// Set by the OneSignal click listener (possibly on a cold start, before any view),
/// consumed by WebModel / SiteWebView in ContentView.
final class PushRouter: ObservableObject {
  static let shared = PushRouter()
  @Published var pendingURL: URL?
  private init() {}
  func open(_ url: URL) {
    DispatchQueue.main.async { self.pendingURL = url }
  }
}

final class AppDelegate: NSObject, UIApplicationDelegate, OSNotificationClickListener {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
    OneSignal.initialize(PushConfig.oneSignalAppID, withLaunchOptions: launchOptions)
    // Registered from the very first moment so a cold-start tap is never lost.
    OneSignal.Notifications.addClickListener(self)
    return true
  }

  /// A notification tap: prefer the notification's launch URL, then additionalData
  /// "url" (full URL) or "path" (site path). No URL = the app just opens on its home page.
  func onClick(event: OSNotificationClickEvent) {
    let notification = event.notification
    if let raw = notification.launchURL, let url = URL(string: raw) {
      PushRouter.shared.open(url)
      return
    }
    guard let data = notification.additionalData else { return }
    if let raw = data["url"] as? String, let url = URL(string: raw) {
      PushRouter.shared.open(url)
      return
    }
    if let path = data["path"] as? String {
      let suffix = path.hasPrefix("/") ? path : "/" + path
      if let url = URL(string: "https://bkksouq.com" + suffix) {
        PushRouter.shared.open(url)
      }
    }
  }
}

@main struct BKKSouqApp: App {
  @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
  var body: some Scene { WindowGroup { ContentView() } }
}

import SwiftUI
import WebKit

/// BKK Souq for iPhone: the live bkksouq.com inside a native shell, so places, shops, photos,
/// settings and the admin stay exactly the same as the website (one database, no copy to keep in sync).
enum Site {
  static let home = URL(string: "https://bkksouq.com/")!
  /// Hosts that stay inside the app. Everything else (WhatsApp, Maps, Bolt, Grab, Instagram…) opens in its own app.
  static func staysInApp(_ url: URL) -> Bool {
    switch url.scheme?.lowercased() {
    case "about", "blob", "data": return true
    case "https", "http":
      guard let host = url.host?.lowercased() else { return false }
      return host == "bkksouq.com" || host == "www.bkksouq.com" || host.hasSuffix(".supabase.co")
    default: return false
    }
  }
  static let cream = UIColor(red: 0.969, green: 0.941, blue: 0.894, alpha: 1) // #F7F0E4
  static let wine = UIColor(red: 0.416, green: 0.063, blue: 0.153, alpha: 1)  // #6A1027
}

final class WebModel: ObservableObject {
  @Published var loadedOnce = false
  @Published var offline = false
  weak var webView: WKWebView?

  func retry() {
    offline = false
    guard let web = webView else { return }
    if web.url == nil { web.load(URLRequest(url: Site.home)) } else { web.reload() }
  }
}

struct ContentView: View {
  @StateObject private var model = WebModel()
  @State private var introDone = false // silent photo splash, once per cold start
  var body: some View {
    ZStack {
      Color(Site.cream).ignoresSafeArea()
      SiteWebView(model: model)
      if !model.loadedOnce && !model.offline { SplashView().environment(\.layoutDirection, .rightToLeft) }
      if model.offline { OfflineView(retry: model.retry).environment(\.layoutDirection, .rightToLeft) }
      if !introDone {
        IntroView { withAnimation(.easeInOut(duration: 0.45)) { introDone = true } }
          .transition(.opacity)
          .zIndex(10)
      }
    }
  }
}

struct SplashView: View {
  var body: some View {
    VStack(spacing: 18) {
      Text("BKK Souq").font(.system(size: 34, weight: .bold)).foregroundStyle(Color(Site.wine))
      Text("دليلك إلى بانكوك").foregroundStyle(.secondary)
      ProgressView().tint(Color(Site.wine))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(Site.cream))
  }
}

struct OfflineView: View {
  let retry: () -> Void
  var body: some View {
    VStack(spacing: 16) {
      Image(systemName: "wifi.slash").font(.system(size: 44)).foregroundStyle(Color(Site.wine))
      Text("ما فيه اتصال بالإنترنت").font(.title3.bold())
      Text("تأكد من الاتصال وحاول مرة ثانية.").foregroundStyle(.secondary)
      Button("حاول مرة ثانية", action: retry)
        .buttonStyle(.borderedProminent).tint(Color(Site.wine))
    }
    .multilineTextAlignment(.center)
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(Site.cream))
  }
}

struct SiteWebView: UIViewRepresentable {
  @ObservedObject var model: WebModel
  func makeCoordinator() -> Coordinator { Coordinator(model: model) }

  func makeUIView(context: Context) -> WKWebView {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .default() // keeps sign-in, saved places and language between launches
    config.allowsInlineMediaPlayback = true
    config.applicationNameForUserAgent = "BKKSouqApp/1.1 Mobile/15E148 Safari/604.1"
    let web = WKWebView(frame: .zero, configuration: config)
    web.navigationDelegate = context.coordinator
    web.uiDelegate = context.coordinator
    web.allowsBackForwardNavigationGestures = true
    web.isOpaque = false
    web.backgroundColor = Site.cream
    web.scrollView.backgroundColor = Site.cream
    let refresh = UIRefreshControl()
    refresh.tintColor = Site.wine
    refresh.addTarget(context.coordinator, action: #selector(Coordinator.pullToRefresh(_:)), for: .valueChanged)
    web.scrollView.refreshControl = refresh
    model.webView = web
    web.load(URLRequest(url: Site.home))
    return web
  }
  func updateUIView(_ uiView: WKWebView, context: Context) {}

  final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    let model: WebModel
    init(model: WebModel) { self.model = model }

    @objc func pullToRefresh(_ control: UIRefreshControl) {
      model.offline = false
      model.webView?.reload()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { control.endRefreshing() }
    }

    private func openOutside(_ url: URL) {
      UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
      guard let url = action.request.url else { return decisionHandler(.allow) }
      // Embedded frames (Google map, video) load normally; only top-level navigations are routed.
      if let frame = action.targetFrame, !frame.isMainFrame { return decisionHandler(.allow) }
      if url.host?.lowercased() == "accounts.google.com" {
        decisionHandler(.cancel)
        alert(on: webView, title: "تسجيل الدخول بقوقل", message: "قوقل ما يسمح بتسجيل الدخول داخل التطبيقات. سجّل دخولك بالإيميل وكلمة المرور.")
        return
      }
      if Site.staysInApp(url) { return decisionHandler(.allow) }
      decisionHandler(.cancel)
      openOutside(url)
    }

    // target="_blank" / window.open: our own pages open in place, anything else in its app.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
      if let url = action.request.url {
        if Site.staysInApp(url) { webView.load(action.request) } else { openOutside(url) }
      }
      return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
      model.loadedOnce = true
      model.offline = false
      webView.scrollView.refreshControl?.endRefreshing()
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
    private func failed(_ error: Error) {
      let e = error as NSError
      if e.domain == NSURLErrorDomain && e.code == NSURLErrorCancelled { return }
      if e.domain == "WebKitErrorDomain" && e.code == 102 { return } // navigation handed to another app
      let offlineCodes = [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorTimedOut, NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed]
      if e.domain == NSURLErrorDomain && offlineCodes.contains(e.code) { model.offline = true }
      model.webView?.scrollView.refreshControl?.endRefreshing()
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    // JavaScript alert / confirm from the site (e.g. admin confirmations).
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
      let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
      a.addAction(UIAlertAction(title: "تمام", style: .default) { _ in completionHandler() })
      present(a, from: webView, orElse: completionHandler)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
      let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
      a.addAction(UIAlertAction(title: "إلغاء", style: .cancel) { _ in completionHandler(false) })
      a.addAction(UIAlertAction(title: "موافق", style: .default) { _ in completionHandler(true) })
      present(a, from: webView) { completionHandler(false) }
    }

    private func alert(on webView: WKWebView, title: String, message: String) {
      let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
      a.addAction(UIAlertAction(title: "تمام", style: .default))
      present(a, from: webView) {}
    }
    private func present(_ controller: UIAlertController, from view: UIView, orElse fallback: @escaping () -> Void) {
      guard var top = view.window?.rootViewController else { return fallback() }
      while let next = top.presentedViewController { top = next }
      top.present(controller, animated: true)
    }
  }
}

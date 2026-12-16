import ParkCore
import SwiftUI
import WebKit

#if os(iOS)
  typealias PlatformWebView = UIViewRepresentable
#else
  typealias PlatformWebView = NSViewRepresentable
#endif

@MainActor struct IsolatedSitePage: PlatformWebView {
  let policy: SitePagePolicy
  var originalSite: String? = nil
  var verification: VerificationWindow? = nil
  var controls: GamePageControls? = nil
  var videoOnly = false
  var suspended = false
  @Binding var ready: Bool
  @Binding var failed: Bool
  func makeCoordinator() -> Delegate {
    Delegate(policy: policy, originalSite: originalSite, controls: controls, verification: verification, videoOnly: videoOnly) { loaded, error in
      ready = loaded
      failed = error
    }
  }
  #if os(iOS)
    func makeUIView(context: Context) -> WKWebView { context.coordinator.open() }
    func updateUIView(_ view: WKWebView, context: Context) {
      context.coordinator.setSuspended(suspended, view)
    }
    static func dismantleUIView(_ view: WKWebView, coordinator: Delegate) {
      coordinator.close(view)
    }
  #else
    func makeNSView(context: Context) -> WKWebView { context.coordinator.open() }
    func updateNSView(_ view: WKWebView, context: Context) {
      context.coordinator.setSuspended(suspended, view)
    }
    static func dismantleNSView(_ view: WKWebView, coordinator: Delegate) {
      coordinator.close(view)
    }
  #endif

  @MainActor final class Delegate: NSObject, WKNavigationDelegate {
    let policy: SitePagePolicy
    let originalSite: String?
    let controls: GamePageControls?
    let verification: VerificationWindow?
    let state: (Bool, Bool) -> Void
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    private let videoOnly: Bool
    private var generation = 0
    private var active = true
    private var suspended = false
    func setSuspended(_ value: Bool, _ view: WKWebView) {
      guard active, value != suspended else { return }
      suspended = value
      if value { controls?.releaseKeys() }
      view.setAllMediaPlaybackSuspended(value, completionHandler: nil)
    }
    init(policy: SitePagePolicy, originalSite: String?, controls: GamePageControls?, verification: VerificationWindow?, videoOnly: Bool, state: @escaping (Bool, Bool) -> Void)
    {
      if case .video = policy { self.videoOnly = videoOnly } else { self.videoOnly = false }
      self.verification = verification
      self.originalSite = originalSite
      self.policy = policy
      self.controls = controls
      self.state = state
    }
    func open() -> WKWebView {
      let config = WKWebViewConfiguration()
      if case .game(let game) = policy, #available(iOS 17, macOS 14, *),
        let id = game.websiteDataIdentifier
      {
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: id)
      } else if case .confirmation = policy, let originalSite {
        // 关联到站点的原站窗口共用同一分区。临时验证和无痕窗口不传入站点标识。
        config.websiteDataStore = SiteBrowserCookies.store(for: originalSite)
      } else {
        config.websiteDataStore = .nonPersistent()
      }
      #if os(iOS)
        config.allowsInlineMediaPlayback = true
      #endif
      config.preferences.javaScriptCanOpenWindowsAutomatically = false
      config.mediaTypesRequiringUserActionForPlayback = .all
      let view = WKWebView(frame: .zero, configuration: config)
      view.navigationDelegate = self
      Task { await prepare(view) }
      return view
    }
    private func prepare(_ view: WKWebView) async {
      guard active else { return }
      guard let url = policy.url, policy.permits(url) else {
        state(false, true)
        return
      }
      if case .game(let game) = policy {
        guard #available(iOS 17, macOS 14, *), let id = game.websiteDataIdentifier,
          view.configuration.websiteDataStore.identifier == id
        else {
          state(false, true)
          return
        }
      }
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let store = WKContentRuleListStore(url: directory) else {
          throw SiteReadError.malformed
        }
        let json = try policy.resourceRules()
        let compiled: WKContentRuleList = try await withCheckedThrowingContinuation { result in
          store.compileContentRuleList(forIdentifier: "resources", encodedContentRuleList: json) {
            list, error in
            if let list {
              result.resume(returning: list)
            } else {
              result.resume(throwing: error ?? SiteReadError.malformed)
            }
          }
        }
        guard active else { return }
        view.configuration.userContentController.add(compiled)
        let request = try await verification?.prepare(view, url: url) ?? URLRequest(url: url)
        guard active else { return }
        view.load(request)
      } catch { if active { state(false, true) } }
    }
    // The page keeps its original video node, scripts and cookie partition.
    // A document-scoped observer handles replacement players without a polling loop.
    static let fitVideo = #"""
      return await new Promise(resolve => {
        const style = document.createElement('style');
        style.textContent = `
          html, body { margin:0!important; padding:0!important; overflow:hidden!important;
            background:black!important; width:100%!important; height:100%!important }
          body *, body::before, body::after { visibility:hidden!important; pointer-events:none!important }
          html[data-park-surface=video] body video[data-park-video] {
            visibility:visible!important; pointer-events:auto!important; position:fixed!important;
            inset:0!important; margin:0!important; width:100vw!important; height:100vh!important;
            max-width:none!important; max-height:none!important; object-fit:contain!important;
            background:black!important; z-index:2147483647!important }
          html[data-park-surface=prompt] [data-park-prompt],
          html[data-park-surface=prompt] [data-park-prompt] * {
            visibility:visible!important; pointer-events:auto!important }
        `;
        document.head.appendChild(style);
        if (!style.sheet || !style.sheet.cssRules.length) { resolve(false); return; }
        let player, prompt, scheduled = 0, deadline = 0, reportUnavailable;
        globalThis.parkVideoUnavailable = new Promise(done => { reportUnavailable = done; });
        function timedOut() {
          observer.disconnect();
          clearTimeout(scheduled);
          resolve(false);
          reportUnavailable(true);
        }
        function select() {
          scheduled = 0;
          const dialog = Array.from(document.querySelectorAll('dialog[open],[aria-modal="true"],input[type=password]'))
            .find(node => node.getClientRects().length && !node.hidden);
          const nextPrompt = dialog?.closest('dialog,[aria-modal="true"],form') || dialog;
          const videos = document.querySelectorAll('video');
          const next = document.querySelector('video.player_3') || (videos.length === 1 ? videos[0] : null);
          if (prompt !== nextPrompt) {
            prompt?.removeAttribute('data-park-prompt');
            nextPrompt?.setAttribute('data-park-prompt', '');
            prompt = nextPrompt;
          }
          if (next !== player) {
            player?.removeAttribute('data-park-video');
            next?.setAttribute('data-park-video', '');
            player = next;
          }
          if (player && !prompt) player.controls = true;
          document.documentElement.dataset.parkSurface = prompt ? 'prompt' : 'video';
          const box = player?.getBoundingClientRect();
          if (prompt || (box && Math.abs(box.left) <= 1 && Math.abs(box.top) <= 1 &&
              Math.abs(box.width - innerWidth) <= 1 && Math.abs(box.height - innerHeight) <= 1 &&
              document.elementFromPoint(innerWidth / 2, innerHeight / 2) === player)) {
            clearTimeout(deadline);
            deadline = 0;
            resolve(true);
          } else if (!deadline) {
            deadline = setTimeout(timedOut, 10000);
          }
        }
        // WebKit can suspend animation frames until the hidden player becomes ready.
        function changed() { if (!scheduled) scheduled = setTimeout(select, 16); }
        const observer = new MutationObserver(changed);
        observer.observe(document.documentElement, {childList:true, subtree:true, attributes:true,
          attributeFilter:['open','aria-modal','class','hidden','style']});
        select();
      });
      """#

    func close(_ view: WKWebView) {
      active = false
      verification?.close()
      controls?.detach(view)
      view.navigationDelegate = nil
      view.stopLoading()
      view.pauseAllMediaPlayback(completionHandler: nil)
      view.configuration.userContentController.removeAllContentRuleLists()
    }
    deinit { try? FileManager.default.removeItem(at: directory) }
    func webView(
      _ view: WKWebView, decidePolicyFor action: WKNavigationAction,
      decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
      guard let frame = action.targetFrame, !action.shouldPerformDownload else {
        decisionHandler(.cancel)
        return
      }
      decisionHandler(
        policy.permits(action.request.url, subframe: !frame.isMainFrame) ? .allow : .cancel)
    }
    func webView(
      _ view: WKWebView, decidePolicyFor response: WKNavigationResponse,
      decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
      if !response.isForMainFrame, response.response.url?.absoluteString == "about:blank",
        policy.permits(response.response.url, subframe: true)
      {
        decisionHandler(.allow)
        return
      }
      let bad =
        (response.response as? HTTPURLResponse).map { !(200..<400).contains($0.statusCode) } ?? true
      let permit =
        policy.permits(response.response.url, subframe: !response.isForMainFrame)
        && (!bad || verification != nil && (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "cf-mitigated") == "challenge")
        && response.canShowMIMEType
      if !permit && response.isForMainFrame { state(false, true) }
      decisionHandler(permit ? .allow : .cancel)
    }
    func webView(_ view: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
      generation += 1
      controls?.detach(view)
      state(false, false)
    }
    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
      guard active, policy.permits(view.url) else { state(false, true); return }
      controls?.attach(view)
      guard videoOnly else { state(true, false); return }
      let current = generation
      view.callAsyncJavaScript(Self.fitVideo, arguments: [:], in: nil, in: .defaultClient) { [weak self] result in
        guard let self, self.active, self.generation == current else { return }
        let fitted = (try? result.get()) as? Bool == true
        self.state(fitted, !fitted)
        guard fitted else { return }
        // A confirmation can be ready before the video exists.
        view.callAsyncJavaScript("return await globalThis.parkVideoUnavailable", arguments: [:],
          in: nil, in: .defaultClient) { [weak self] lost in
          guard let self, self.active, self.generation == current,
                (try? lost.get()) as? Bool == true else { return }
          self.state(false, true)
        }
      }
    }
    func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
      generation += 1
      state(false, true)
    }
    func webView(
      _ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
      withError error: Error
    ) { generation += 1; state(false, true) }
    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
      controls?.detach(view)
      state(false, true)
    }
  }
}

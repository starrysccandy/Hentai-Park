import ParkCore
import SwiftUI
import WebKit

#if os(iOS)
  typealias PlatformWebView = UIViewRepresentable
#else
  typealias PlatformWebView = NSViewRepresentable
#endif

enum WebVideoPhase: String {
  case loading, confirmation, ready, starting, playing, paused, timeout, failed

  var isTerminal: Bool { self == .timeout || self == .failed }

  var isVisible: Bool {
    switch self {
    case .confirmation, .ready, .starting, .playing, .paused: return true
    case .loading, .timeout, .failed: return false
    }
  }
}

@MainActor struct IsolatedSitePage: PlatformWebView {
  let policy: SitePagePolicy
  var originalSite: String? = nil
  var verification: VerificationWindow? = nil
  var controls: GamePageControls? = nil
  var videoOnly = false
  var suspended = false
  var videoPauseRequest = 0
  var videoPhaseChanged: ((WebVideoPhase) -> Void)? = nil
  @Binding var ready: Bool
  @Binding var failed: Bool
  func makeCoordinator() -> Delegate {
    Delegate(policy: policy, originalSite: originalSite, controls: controls, verification: verification,
             videoOnly: videoOnly, videoPhaseChanged: videoPhaseChanged) { loaded, error in
      ready = loaded
      failed = error
    }
  }
  #if os(iOS)
    func makeUIView(context: Context) -> WKWebView { context.coordinator.open() }
    func updateUIView(_ view: WKWebView, context: Context) {
      context.coordinator.setSuspended(suspended, view)
      context.coordinator.pauseVideo(videoPauseRequest, in: view)
    }
    static func dismantleUIView(_ view: WKWebView, coordinator: Delegate) { coordinator.close(view) }
  #else
    func makeNSView(context: Context) -> WKWebView { context.coordinator.open() }
    func updateNSView(_ view: WKWebView, context: Context) {
      context.coordinator.setSuspended(suspended, view)
      context.coordinator.pauseVideo(videoPauseRequest, in: view)
    }
    static func dismantleNSView(_ view: WKWebView, coordinator: Delegate) { coordinator.close(view) }
  #endif

  @MainActor final class Delegate: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let policy: SitePagePolicy
    let originalSite: String?
    let controls: GamePageControls?
    let verification: VerificationWindow?
    let state: (Bool, Bool) -> Void
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    private let videoOnly: Bool
    private let videoPhaseChanged: ((WebVideoPhase) -> Void)?
    private static let videoWorld = WKContentWorld.world(name: "ParkVideo")
    private static let videoHandler = "parkVideoPhase"
    private var videoDocument: String?
    private var videoPhase = WebVideoPhase.loading

    private func updateVideo(_ phase: WebVideoPhase, in view: WKWebView) {
      guard active, videoOnly, !videoPhase.isTerminal, videoPhase != phase else { return }
      videoPhase = phase
      if phase.isTerminal { applySuspension(true, to: view) }
      videoPhaseChanged?(phase)
      state(phase.isVisible, phase.isTerminal)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
      guard active, videoOnly, message.name == Self.videoHandler, message.world == Self.videoWorld,
            message.frameInfo.isMainFrame, let view = message.webView,
            let address = message.frameInfo.request.url, let current = view.url,
            policy.permits(address), policy.permits(current),
            address.scheme?.lowercased() == current.scheme?.lowercased(),
            address.host?.lowercased() == current.host?.lowercased(),
            (address.port ?? 443) == (current.port ?? 443),
            let fields = message.body as? [String: Any],
            let document = videoDocument, fields["document"] as? String == document,
            let raw = fields["phase"] as? String, let phase = WebVideoPhase(rawValue: raw),
            !videoPhase.isTerminal,
            !suspended || (phase != .playing && phase != .starting) else { return }
      updateVideo(phase, in: view)
    }

    private var generation = 0
    private var active = true
    private var navigationInProgress: WKNavigation?
    private var suspended = false
    private var appliedSuspension = false
    private var lastPauseRequest = 0

    func pauseVideo(_ request: Int, in view: WKWebView) {
      guard active, videoOnly, request != lastPauseRequest else { return }
      lastPauseRequest = request
      view.pauseAllMediaPlayback(completionHandler: nil)
    }

    func setSuspended(_ value: Bool, _ view: WKWebView) {
      guard active, value != suspended else { return }
      suspended = value
      if value {
        controls?.releaseKeys()
        if videoPhase == .starting || videoPhase == .playing { updateVideo(.paused, in: view) }
      }
      applySuspension(value || videoPhase.isTerminal, to: view)
    }

    private func applySuspension(_ value: Bool, to view: WKWebView) {
      // WebKit pairs suspend and resume per view, including across navigations.
      guard value != appliedSuspension else { return }
      appliedSuspension = value
      if value && videoOnly { view.pauseAllMediaPlayback(completionHandler: nil) }
      view.setAllMediaPlaybackSuspended(value, completionHandler: nil)
      if videoDocument != nil {
        view.callAsyncJavaScript("globalThis.parkSuspendVideo?.(suspended)", arguments: ["suspended": value],
          in: nil, in: Self.videoWorld, completionHandler: nil)
      }
    }
    init(policy: SitePagePolicy, originalSite: String?, controls: GamePageControls?, verification: VerificationWindow?,
         videoOnly: Bool, videoPhaseChanged: ((WebVideoPhase) -> Void)?,
         state: @escaping (Bool, Bool) -> Void) {
      if case .video = policy { self.videoOnly = videoOnly } else { self.videoOnly = false }
      self.videoPhaseChanged = videoPhaseChanged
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
      if videoOnly {
        if #available(iOS 15.4, macOS 12.3, *) { config.preferences.isElementFullscreenEnabled = true }
        config.userContentController.add(self, contentWorld: Self.videoWorld, name: Self.videoHandler)
      }
      SiteProxy.apply(to: config)
      let view = WKWebView(frame: .zero, configuration: config)
      view.navigationDelegate = self
      #if os(iOS)
        if videoOnly {
          view.scrollView.contentInsetAdjustmentBehavior = .never
        }
      #endif
      Task { await prepare(view) }
      return view
    }
    private func isGameResource(_ address: String, on origin: URL) -> Bool {
      guard let resource = URL(string: address), resource.scheme == "https" else { return false }
      guard resource.user == nil, resource.password == nil else { return false }
      guard let host = origin.host, resource.host == host else { return false }
      let port: Int = resource.port ?? 443
      return port == (origin.port ?? 443)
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
        if case .game(let game) = policy, let player = game.player() {
          let movie = game.movie()
          guard isGameResource(player, on: url), isGameResource(movie, on: url),
            game.allowsResource(address: player), game.allowsResource(address: movie)
          else { throw SiteReadError.malformed }
          let data = try JSONEncoder().encode([player, movie])
          let args = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "<", with: "\\u003c")
          navigationInProgress = view.loadHTMLString("""
            <!doctype html><meta name="viewport" content="width=device-width">
            <style>html,body,ruffle-player{margin:0;width:100%;height:100%;overflow:hidden}</style>
            <body><script>
            const [src,movie]=\(args);
            window.RufflePlayer={config:{polyfills:false,allowScriptAccess:false,openUrlMode:"deny"}};
            const script=document.createElement("script");
            script.onload=async()=>{const player=window.RufflePlayer.newest().createPlayer();
              document.body.replaceChildren(player);await player.load(movie);player.focus()};
            script.src=src;document.head.appendChild(script);
            </script>
            """, baseURL: url)
        } else {
          navigationInProgress = view.load(request)
        }
        if navigationInProgress == nil { state(false, true) }
      } catch { if active { state(false, true) } }
    }
    // Use the Flutter WebVideoPage layout on the page's own video element.
    static let observePlayer = #"""
      let player, style, mediaEvents, timer, deadline, lastPhase, attempts = 0, stopped = false;
      let suspended = initiallySuspended;
      const events = new AbortController();
      const options = {signal: events.signal};

      function publish(phase) {
        if (phase === lastPhase) return;
        lastPhase = phase;
        window.webkit?.messageHandlers?.parkVideoPhase?.postMessage({document: documentID, phase});
      }
      function restorePage() {
        style?.remove();
        style = undefined;
        player?.removeAttribute('data-park-player');
        player = undefined;
        mediaEvents?.abort();
      }
      function fail(phase) {
        stopped = true;
        clearTimeout(timer);
        clearTimeout(deadline);
        events.abort();
        player?.pause();
        restorePage();
        publish(phase);
      }
      function schedule() {
        clearTimeout(timer);
        if (!stopped && !suspended) timer = setTimeout(inspect, 1500);
      }
      function fitted(video) {
        const box = video.getBoundingClientRect();
        return Math.abs(box.top) <= 1 && Math.abs(box.left) <= 1 &&
          Math.abs(box.width - innerWidth) <= 1 && Math.abs(box.height - innerHeight) <= 1 &&
          document.elementFromPoint(innerWidth / 2, innerHeight / 2) === video;
      }
      function fit(video) {
        restorePage();
        player = video;
        style = document.createElement('style');
        style.textContent = `
          html, body {
            margin: 0 !important; padding: 0 !important;
            width: 100% !important; height: 100% !important;
            overflow: hidden !important; overscroll-behavior: none !important;
            background: black !important;
          }
          body { position: fixed !important; inset: 0 !important; }
          body * { visibility: hidden !important; pointer-events: none !important; }
          body video[data-park-player] {
            visibility: visible !important; pointer-events: auto !important;
            position: fixed !important; inset: 0 !important; z-index: 2147483647 !important;
            box-sizing: border-box !important; margin: 0 !important; padding: 0 !important;
            width: 100% !important; height: 100% !important;
            min-width: 0 !important; min-height: 0 !important;
            max-width: none !important; max-height: none !important;
            object-fit: contain !important; background: black !important;
            transition: none !important; transform: none !important;
          }
        `;
        video.setAttribute('data-park-player', '');
        document.head.appendChild(style);
        if (fitted(video)) return true;
        restorePage();
        return false;
      }
      function watch(video) {
        mediaEvents = new AbortController();
        let position = video.currentTime;
        const on = (name, handler) => video.addEventListener(name, event => {
          if (event.isTrusted && player === video && video.isConnected) handler();
        }, {signal: mediaEvents.signal});
        const start = () => {
          if (suspended || document.hidden) { video.pause(); return; }
          position = video.currentTime;
          publish('starting');
        };
        publish('ready');
        if (!video.paused) start();
        on('play', start);
        on('seeked', () => { position = video.currentTime; });
        on('timeupdate', () => {
          if (lastPhase === 'starting' && !video.paused && !video.seeking &&
              video.currentTime > position + 0.05) publish('playing');
        });
        for (const name of ['pause', 'ended']) on(name, () => publish('paused'));
        on('error', () => fail('failed'));
        if (video.error) fail('failed');
      }
      function inspect() {
        clearTimeout(timer);
        if (stopped || suspended || document.hidden || !innerHeight) return;
        if (!deadline) deadline = setTimeout(() => {
          if (lastPhase !== 'confirmation') fail('timeout');
        }, 45000);
        const prompts = document.querySelectorAll('dialog[open], [aria-modal="true"], input[type="password"]');
        if (Array.from(prompts).some(el => el.getClientRects().length)) {
          restorePage();
          publish('confirmation');
          schedule();
          return;
        }
        const videos = document.querySelectorAll('video');
        const video = videos.length === 1 && videos[0].controls ? videos[0] : null;
        if (video === player && player && fitted(player)) return;
        const rect = video?.getBoundingClientRect();
        if (rect && rect.width > 0 && rect.height > 0 && fit(video)) {
          clearTimeout(deadline);
          deadline = undefined;
          attempts = 0;
          watch(video);
          return;
        }
        restorePage();
        publish('loading');
        if (++attempts >= 8) fail('timeout');
        else schedule();
      }
      function pause() {
        clearTimeout(timer);
        clearTimeout(deadline);
        deadline = undefined;
        document.querySelectorAll('video,audio').forEach(media => media.pause());
      }
      window.addEventListener('resize', inspect, options);
      document.addEventListener('visibilitychange', () => {
        if (document.hidden) pause();
        else inspect();
      }, options);
      globalThis.parkSuspendVideo = value => {
        suspended = value;
        if (value) pause();
        else inspect();
      };
      inspect();
      return true;
      """#

    func close(_ view: WKWebView) {
      active = false
      videoDocument = nil
      if videoOnly {
        view.configuration.userContentController.removeScriptMessageHandler(forName: Self.videoHandler, contentWorld: Self.videoWorld)
      }
      navigationInProgress = nil
      verification?.close(view)
      controls?.detach(view)
      view.navigationDelegate = nil
      view.stopLoading()
      view.pauseAllMediaPlayback(completionHandler: nil)
      applySuspension(false, to: view)
      view.configuration.userContentController.removeAllContentRuleLists()
    }
    deinit { try? FileManager.default.removeItem(at: directory) }
    func webView(
      _ view: WKWebView, decidePolicyFor action: WKNavigationAction,
      decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
      guard let frame = action.targetFrame, !action.shouldPerformDownload,
            !frame.isMainFrame || !videoPhase.isTerminal else {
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
      if response.isForMainFrame && videoPhase.isTerminal {
        decisionHandler(.cancel)
        return
      }
      if !response.isForMainFrame, response.response.url?.absoluteString == "about:blank",
        policy.permits(response.response.url, subframe: true)
      {
        decisionHandler(.allow)
        return
      }
      if response.isForMainFrame, !(response.response is HTTPURLResponse),
        case .game(let game) = policy, game.player() != nil,
        let url = policy.url, response.response.url == url, policy.permits(url),
        response.response.mimeType == "text/html", response.canShowMIMEType
      {
        // The local Ruffle wrapper has no HTTP status.
        decisionHandler(.allow)
        return
      }
      let bad =
        (response.response as? HTTPURLResponse).map { !(200..<400).contains($0.statusCode) } ?? true
      let permit =
        policy.permits(response.response.url, subframe: !response.isForMainFrame)
        && (!bad || verification != nil && (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "cf-mitigated") == "challenge")
        && response.canShowMIMEType
      if !permit && response.isForMainFrame { navigationFailed(view) }
      decisionHandler(permit ? .allow : .cancel)
    }
    func webView(_ view: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
      guard active else { return }
      navigationInProgress = navigation
      verification?.navigationStarted()
      guard !videoPhase.isTerminal else { view.stopLoading(); return }
      generation += 1
      videoDocument = nil
      updateVideo(.loading, in: view)
      controls?.detach(view)
      state(false, false)
    }
    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
      guard active, navigation === navigationInProgress else { return }
      navigationInProgress = nil
      guard active, !videoPhase.isTerminal else { return }
      guard policy.permits(view.url) else { navigationFailed(view); return }
      controls?.attach(view)
      guard videoOnly else { state(true, false); return }
      let current = generation
      let document = UUID().uuidString
      videoDocument = document
      view.callAsyncJavaScript(Self.observePlayer,
        arguments: ["documentID": document, "initiallySuspended": suspended], in: nil, in: Self.videoWorld) {
        [weak self, weak view] result in
        guard let self, let view, self.active, self.generation == current,
              self.videoDocument == document, !self.videoPhase.isTerminal else { return }
        if case .failure = result { self.navigationFailed(view) }
      }
    }
    private func navigationFailed(_ view: WKWebView) {
      guard active, !videoPhase.isTerminal else { return }
      generation += 1
      videoDocument = nil
      updateVideo(.failed, in: view)
      state(false, true)
    }
    func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
      guard active, navigation === navigationInProgress else { return }
      navigationInProgress = nil
      navigationFailed(view)
    }
    func webView(
      _ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
      withError error: Error
    ) { webView(view, didFail: navigation, withError: error) }
    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
      guard active else { return }
      navigationInProgress = nil
      verification?.navigationStarted()
      controls?.detach(view)
      navigationFailed(view)
    }
  }
}

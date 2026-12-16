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
  var videoPhaseChanged: ((WebVideoPhase) -> Void)? = nil
  @Binding var ready: Bool
  @Binding var failed: Bool
  func makeCoordinator() -> Delegate {
    Delegate(policy: policy, originalSite: originalSite, controls: controls, verification: verification, videoOnly: videoOnly, videoPhaseChanged: videoPhaseChanged) { loaded, error in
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
      if phase == .loading && videoPhase.isVisible {
        view.pauseAllMediaPlayback(completionHandler: nil)
      }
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
            let fields = message.body as? [String: String],
            let document = videoDocument, fields["document"] == document,
            let phase = fields["phase"].flatMap(WebVideoPhase.init(rawValue:)),
            !videoPhase.isTerminal,
            !suspended || (phase != .playing && phase != .starting) else { return }
      updateVideo(phase, in: view)
    }

    private var generation = 0
    private var active = true
    private var suspended = false
    private var appliedSuspension = false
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
    init(policy: SitePagePolicy, originalSite: String?, controls: GamePageControls?, verification: VerificationWindow?, videoOnly: Bool, videoPhaseChanged: ((WebVideoPhase) -> Void)?, state: @escaping (Bool, Bool) -> Void)
    {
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
      if self.videoOnly { config.userContentController.add(self, contentWorld: Self.videoWorld, name: Self.videoHandler) }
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
    static let awaitVideoFailure = "return await globalThis.parkVideoFailure"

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
        if (!style.sheet || !style.sheet.cssRules.length) { resolve('failed'); return; }
        let finishFailure;
        globalThis.parkVideoFailure = new Promise(finish => { finishFailure = finish; });
        let player, prompt, scheduled = 0, deadline = 0, startDeadline = 0, lastPhase;
        let mediaListeners, position, terminal = false, suspended = initiallySuspended;
        function report(phase) {
          if (lastPhase === phase) return;
          lastPhase = phase;
          window.webkit?.messageHandlers?.parkVideoPhase?.postMessage({document: documentID, phase});
        }
        function stopStartTimer() {
          clearTimeout(startDeadline);
          startDeadline = 0;
        }
        globalThis.parkSuspendVideo = value => {
          suspended = value;
          if (!value || terminal) return;
          stopStartTimer();
          player?.pause();
          if (lastPhase === 'starting' || lastPhase === 'playing') report('paused');
        };
        function watchVideo(video) {
          mediaListeners?.abort();
          stopStartTimer();
          if (!video) return;
          mediaListeners = new AbortController();
          const on = (name, handle) => video.addEventListener(name, event => {
            if (event.isTrusted && player === video && !prompt) handle();
          }, {signal: mediaListeners.signal});
          on('play', () => {
            if (suspended || lastPhase === 'loading') { video.pause(); return; }
            position = video.currentTime;
            report('starting');
            stopStartTimer();
            startDeadline = setTimeout(() => stop('timeout'), 10000);
          });
          on('seeked', () => { position = video.currentTime; });
          on('timeupdate', () => {
            if (!suspended && lastPhase === 'starting' && !video.paused && !video.seeking &&
                video.currentTime > position + 0.05) {
              stopStartTimer();
              report('playing');
            }
          });
          for (const event of ['pause', 'ended']) on(event, () => {
            stopStartTimer();
            if (lastPhase === 'starting' || lastPhase === 'playing') report('paused');
          });
          on('error', () => stop('failed'));
        }
        function stop(phase) {
          terminal = true;
          observer.disconnect();
          mediaListeners?.abort();
          clearTimeout(scheduled);
          clearTimeout(deadline);
          stopStartTimer();
          player?.pause();
          finishFailure(phase);
          resolve(phase);
          report(phase);
        }
        function select() {
          scheduled = 0;
          const dialog = Array.from(document.querySelectorAll('dialog[open],[aria-modal="true"],input[type=password]'))
            .find(node => node.getClientRects().length && !node.hidden);
          const nextPrompt = dialog?.closest('dialog,[aria-modal="true"],form') || dialog;
          const videos = document.querySelectorAll('video');
          const next = document.querySelector('video.player_3') || (videos.length === 1 ? videos[0] : null);
          if (prompt !== nextPrompt) {
            stopStartTimer();
            prompt?.removeAttribute('data-park-prompt');
            nextPrompt?.setAttribute('data-park-prompt', '');
            prompt = nextPrompt;
          }
          const replaced = next !== player;
          if (replaced) {
            mediaListeners?.abort();
            player?.pause();
            player?.removeAttribute('data-park-video');
            next?.setAttribute('data-park-video', '');
            player = next;
            watchVideo(player);
          }
          if (player && !prompt) player.controls = true;
          if (player && (prompt || suspended) && !player.paused) player.pause();
          document.documentElement.dataset.parkSurface = prompt ? 'prompt' : 'video';
          const box = player?.getBoundingClientRect();
          if (prompt || (box && Math.abs(box.left) <= 1 && Math.abs(box.top) <= 1 &&
              Math.abs(box.width - innerWidth) <= 1 && Math.abs(box.height - innerHeight) <= 1 &&
              document.elementFromPoint(innerWidth / 2, innerHeight / 2) === player)) {
            clearTimeout(deadline);
            deadline = 0;
            if (prompt) report('confirmation');
            else if (replaced || !lastPhase || lastPhase === 'confirmation' || lastPhase === 'loading') report('ready');
            resolve(prompt ? 'confirmation' : 'ready');
          } else if (!deadline) {
            stopStartTimer();
            report('loading');
            player?.pause();
            deadline = setTimeout(() => stop('timeout'), 10000);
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
      videoDocument = nil
      if videoOnly {
        view.configuration.userContentController.removeScriptMessageHandler(forName: Self.videoHandler, contentWorld: Self.videoWorld)
      }
      verification?.close()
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
      guard !videoPhase.isTerminal else { view.stopLoading(); return }
      generation += 1
      videoDocument = nil
      updateVideo(.loading, in: view)
      controls?.detach(view)
      state(false, false)
    }
    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
      guard active, !videoPhase.isTerminal else { return }
      guard policy.permits(view.url) else { navigationFailed(view); return }
      controls?.attach(view)
      guard videoOnly else { state(true, false); return }
      let current = generation
      let document = UUID().uuidString
      videoDocument = document
      view.callAsyncJavaScript(Self.fitVideo, arguments: ["documentID": document, "initiallySuspended": suspended],
        in: nil, in: Self.videoWorld) { [weak self] result in
        guard let self, self.active, self.generation == current, self.videoDocument == document,
              !self.videoPhase.isTerminal else { return }
        let resolved = ((try? result.get()) as? String).flatMap(WebVideoPhase.init(rawValue:)) ?? .failed
        if resolved.isTerminal || self.videoPhase == .loading {
          self.updateVideo(resolved, in: view)
        }
        guard !resolved.isTerminal else { return }
        // The first reply reports readiness. Keep a separate reply for a later failure.
        view.callAsyncJavaScript(Self.awaitVideoFailure, arguments: [:], in: nil, in: Self.videoWorld) {
          [weak self, weak view] result in
          guard let self, let view, self.active, self.videoDocument == document, !self.videoPhase.isTerminal,
                let raw = (try? result.get()) as? String, let phase = WebVideoPhase(rawValue: raw),
                phase.isTerminal else { return }
          self.updateVideo(phase, in: view)
        }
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
      navigationFailed(view)
    }
    func webView(
      _ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
      withError error: Error
    ) { navigationFailed(view) }
    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
      controls?.detach(view)
      navigationFailed(view)
    }
  }
}

import ParkCore
import SwiftUI

@MainActor struct SiteSettingsPage: View {
  let session: ProgressSession
  let library: SourceLibrary
  let site: (key: String, name: String?)
  let brand: String?
  let management: Bool
  let locale: String
  let tr: (String) -> String
  var changed: (() -> Void)? = nil
  var signedIn: (() -> Void)? = nil
  init(session: ProgressSession, library: SourceLibrary, site: InstalledSite, locale: String,
       tr: @escaping (String) -> String, changed: (() -> Void)? = nil, signedIn: (() -> Void)? = nil) {
    self.session = session; self.library = library; self.site = (site.key, site.name)
    self.locale = locale; self.tr = tr; self.changed = changed; self.signedIn = signedIn
    management = false
    brand = site.brandColor
  }
  init(session: ProgressSession, library: SourceLibrary, managed: ProgressSession.ManagedSite,
       locale: String, tr: @escaping (String) -> String, changed: (() -> Void)? = nil) {
    self.session = session; self.library = library; self.site = (managed.id, managed.name)
    self.changed = changed
    self.locale = locale; self.tr = tr; management = !managed.enabled
    brand = nil
  }
  @Environment(\.dismiss) private var dismiss
  @Environment(\.privacyObscured) private var obscured
  @State private var settings: SiteSettings?
  @State private var state: SiteOptionState?
  @State private var account: SiteAccount?
  @State private var signingIn = false
  @Environment(\.openURL) private var openURL
  @State private var advanced = false
  @State private var editingDomain = false
  @State private var domainDraft = ""
  @State private var status: String?
  @State private var accountRevision = 0
  @State private var accountFailed = false
  @State private var pending: Confirmation?
  @State private var browser: Browser?

  private struct Browser: Identifiable {
    let id = UUID()
    let page: PlaybackConfirmation
    let login: Bool
  }
  private enum Confirmation: Identifiable {
    case logout, clearCookies, update(ProgressSession.SiteUpdate)
    case domain(ProgressSession.SiteReview), restore(ProgressSession.SiteReview)
    var id: String {
      switch self {
      case .logout: return "退出登录"
      case .clearCookies: return "清除 Cookie"
      case .update: return "更新"
      case .domain: return "更改域名"
      case .restore: return "恢复内置版本"
      }
    }
  }
  @State private var values = [String: String]()
  @State private var editing: PluginOption?
  @State private var draft = ""
  @State private var importedCookies = false
  @State private var error: String?
  @State private var attempt = 0
  @State private var operation: Task<Void, Never>?
  @State private var savingSwitch = false

  @Environment(\.colorScheme) private var scheme

  private func goBack() {
    error = nil; status = nil
    if editingDomain { editingDomain = false; domainDraft = "" }
    else if signingIn { signingIn = false; values = [:] }
    else if editing != nil { editing = nil; draft = "" }
    else { dismiss() }
  }

  private var title: String {
    if editingDomain { return tr("域名设置") }
    if signingIn { return tr("登录") }
    if let editing, let settings { return settings.localized(editing.label ?? editing.key) }
    return tr("站点设置")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ParkPageHeader(title: title, tr: tr, back: goBack)
      if let status {
        Label(tr(status), systemImage: "checkmark.circle")
          .font(.subheadline).padding(.horizontal, ParkGap.page).padding(.vertical, 8)
          .accessibilityIdentifier("site-notice")
      }
      if let error {
        Text(tr(error)).font(.subheadline).foregroundStyle(.red).padding(.horizontal).accessibilityIdentifier("site-error")
        if settings == nil { Button(tr("重试")) { attempt += 1 }.padding(.horizontal) }
      }
      if let settings {
        if editingDomain { domainEditor(settings) }
        else if signingIn, let form = settings.login { login(form, settings) }
        else if let editing { editor(editing, settings) }
        else { overview(settings) }
      } else if error == nil { ParkPageLoading() }
      if operation != nil && !savingSwitch { ProgressView().padding() }
    }.padding(.top, 6).parkPage().disabled(operation != nil && !savingSwitch)
      .allowsHitTesting(!savingSwitch).interactiveDismissDisabled(operation != nil)
    #if os(macOS)
    .frame(minWidth: 420, idealWidth: 520, minHeight: 320, idealHeight: 420)
    #endif
    .opacity(obscured ? 0 : 1).accessibilityHidden(obscured)
    .task(id: attempt) {
      do {
        let result = try await session.siteSettings(library, source: site.key, locale: locale, management: management)
        try Task.checkCancellation()
        settings = result; state = result.state; error = nil
        account = nil; accountRevision += 1
      } catch { if !Task.isCancelled { self.error = siteMessage(error) } }
    }
    .task(id: accountRevision) {
      accountFailed = false
      guard settings?.canReadAccount == true else { return }
      do {
        let current = try await session.readSiteAccount(library, source: site.key)
        try Task.checkCancellation()
        account = current
      } catch { if !Task.isCancelled { accountFailed = true } }
    }
    .onDisappear { operation?.cancel(); operation = nil; values = [:]; draft = "" }
    .alert(item: $pending, content: confirmation)
    .parkSheet(item: $browser) { item in
      SiteVisit(playback: item.page, tr: tr, purpose: item.login ? "登录" : "Cloudflare 验证", isCurrent: { browser?.id == item.id }) { completed in
        browser = nil
        if completed {
          status = item.login ? "会话已保存" : "验证完成"
          sessionChanged()
        }
      }
      .opacity(obscured ? 0 : 1).accessibilityHidden(obscured)
    }
    .onChange(of: obscured) { if $0 { browser = nil } }
  }

  private func overview(_ settings: SiteSettings) -> some View {
    let reserved: Set<String> = ["siteUserAgent", "siteRequestHeaders", "siteCookieImport"]
    let options = settings.options.filter { !management || (!$0.isPrivate && $0.key != "managedAccount") }
    let normal = options.filter { !reserved.contains($0.key) }
    let network = options.filter { reserved.contains($0.key) }
    return ParkList {
      SiteInfoRow(settings: settings, brand: brand, tr: tr)
      if let url = settings.homepage {
        Section(header: Text(tr("访问管理"))) {
          if !management {
            ParkLinkRow(title: tr("Cloudflare 验证"), symbol: "checkmark.shield") { openBrowser(login: nil) }
              .accessibilityIdentifier("site-verify")
          }
          ParkLinkRow(title: tr("打开原站"), symbol: "safari") {
            openURL(url) { ok in if !ok { error = "无法打开原站，请稍后重试" } }
          }.accessibilityIdentifier("site-homepage")
          ParkLinkRow(title: tr("域名设置"), symbol: "globe") {
            error = nil; status = nil
            domainDraft = url.host ?? ""
            editingDomain = true
          }.accessibilityIdentifier("site-domain")
        }
      }
      Section(header: Text(tr("插件管理"))) {
        if settings.plugin.canCheck {
          ParkLinkRow(title: tr("检查更新"), symbol: "arrow.triangle.2.circlepath") {
            perform {
              do {
                if let change = try await session.checkSiteUpdate(library, plugin: settings.plugin) {
                  pending = .update(change)
                } else { status = "已是最新版本" }
              } catch { if !Task.isCancelled { self.error = "无法检查此插件的更新" } }
            }
          }.accessibilityIdentifier("site-update")
        } else { Text(tr("没有插件更新地址")).foregroundStyle(.secondary) }
        if settings.plugin.canRestore {
          ParkLinkRow(title: tr("恢复内置版本"), symbol: "arrow.uturn.backward.circle") {
            perform { pending = .restore(try await session.reviewSiteChange(library, plugin: settings.plugin, domain: nil)) }
          }.accessibilityIdentifier("site-restore")
        }
      }
      if !management {
        Section(header: Text(tr("账号管理"))) {
          accountRows(settings)
          ParkLinkRow(title: tr("清除 Cookie"), symbol: "trash") { pending = .clearCookies }
            .accessibilityIdentifier("site-cookies")
        }
      }
      if !normal.isEmpty {
        Section(header: Text(tr("站点设置"))) { optionRows(normal, settings) }
      }
      if !network.isEmpty {
        Section {
          DisclosureGroup(isExpanded: $advanced) {
            optionRows(network, settings)
          } label: {
            ParkRowLabel(title: tr("高级设置"), symbol: "slider.horizontal.3", accessory: "")
          }.accessibilityIdentifier("site-advanced")
        }
      }
    }
  }

  @ViewBuilder private func accountRows(_ settings: SiteSettings) -> some View {
    if let form = settings.login {
      if let account, account.loggedIn {
        Text(account.name.isEmpty ? tr("已登录") : account.name)
        ParkLinkRow(title: tr("退出登录"), symbol: "rectangle.portrait.and.arrow.right") { pending = .logout }
      } else if !(form.fields ?? []).isEmpty {
        ParkLinkRow(title: tr("登录"), symbol: "person.crop.circle") {
          error = nil; status = nil; values = [:]; signingIn = true
        }
      } else if let url = form.loginUrl, !url.isEmpty {
        ParkLinkRow(title: tr("登录"), symbol: "person.crop.circle") { openBrowser(login: url) }
      }
      if accountFailed {
        Button(tr("重新检查登录状态")) { accountRevision += 1 }
      }
    }
  }

  private func openBrowser(login: String?) {
    perform {
      let page = try await session.openSiteWindow(library, source: site.key, loginAddress: login)
      browser = Browser(page: page, login: login != nil)
    }
  }

  private func domainEditor(_ settings: SiteSettings) -> some View {
    let current = settings.homepage?.host ?? ""
    let original = settings.plugin.defaultHost ?? current
    return ParkForm {
      Section(header: Text(tr("默认域名"))) {
        Text(original).textSelection(.enabled)
      }
      if settings.supportsDomainChange {
        Section(header: Text(tr("域名设置")), footer: Text(tr("仅输入可信的 HTTPS 域名，不要填写路径或端口。"))) {
          TextField(text: $domainDraft) { Text(verbatim: "example.com") }
            #if os(iOS)
            .keyboardType(.URL).textInputAutocapitalization(.never)
            #endif
            .disableAutocorrection(true).accessibilityIdentifier("site-domain-input")
            .submitLabel(.done).onSubmit { if normalizedDomain != current { reviewDomain(domainDraft, settings) } }
            .onChange(of: domainDraft) { _ in error = nil }
        }
        Section {
          Button(tr("保存")) { reviewDomain(domainDraft, settings) }
            .buttonStyle(ParkPrimaryButtonStyle()).listRowBackground(Color.clear)
            .disabled(normalizedDomain == current || domainDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("site-domain-save")
          if current != original {
            Button(tr("恢复默认域名")) { reviewDomain(original, settings) }
              .accessibilityIdentifier("site-domain-reset")
          }
        }
      } else {
        Text(tr("此插件不支持直接更改域名，请检查插件更新。")).foregroundStyle(.secondary)
      }
    }
  }

  private var normalizedDomain: String? { Self.host(domainDraft) }

  private static func host(_ input: String) -> String? {
    var raw = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if raw.hasPrefix("https://") { raw.removeFirst(8) }
    if raw.last == "/" { raw.removeLast() }
    guard raw.contains("."), raw.utf8.count <= 253, raw.utf8.allSatisfy({
      (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 46
    }) else { return nil }
    return raw
  }

  private func reviewDomain(_ text: String, _ settings: SiteSettings) {
    guard let host = Self.host(text) else { error = "请输入有效的公开域名"; return }
    perform {
      do { pending = .domain(try await session.reviewSiteChange(library, plugin: settings.plugin, domain: host)) }
      catch SourceFailure.Configuration { error = "请输入有效的公开域名" }
      catch SourceFailure.Unsupported { error = "此插件不支持直接更改域名，请检查插件更新。" }
    }
  }

  private func confirmation(_ action: Confirmation) -> Alert {
    let current = settings?.homepage?.host ?? site.key
    let reset = settings?.plugin.customHost != nil
    let warning = "\n\n" + tr("更改域名会清除此站点的登录、Cookie 和私密设置。请确认新地址可信。")
    let message: String
    let button: String
    switch action {
    case .domain(let item):
      message = current + " → " + item.host + warning
      button = tr("更改域名")
    case .restore(let item):
      message = item.name + " · v" + item.version + "\n" + item.host + (reset ? warning : "")
      button = tr("恢复")
    case .update(let item):
      message = item.updateSummary(tr)
      button = tr("更新")
    case .clearCookies:
      message = tr("会退出该站点基于 Cookie 的登录，Cloudflare 验证也需要重新通过")
      button = tr("清除")
    case .logout:
      message = settings?.name ?? site.key
      button = tr("退出登录")
    }
    return Alert(title: Text(tr(action.id)), message: Text(message),
                 primaryButton: .cancel(Text(tr("取消"))),
                 secondaryButton: .default(Text(button)) { apply(action) })
  }

  private func apply(_ action: Confirmation) {
    perform {
      switch action {
      case .domain(let review):
        try await session.installSite(library, review: review, resetSession: true)
        pluginChanged()
      case .restore(let review):
        try await session.installSite(library, review: review, resetSession: settings?.plugin.customHost != nil)
        pluginChanged()
      case .update(let item):
        try await session.installUpdate(library, update: item)
        pluginChanged()
      case .logout:
        try await session.signOut(library, source: site.key)
        account = nil; importedCookies = false; sessionChanged()
      case .clearCookies:
        try await session.clearCookies(library, source: site.key)
        account = nil; importedCookies = false; sessionChanged()
      }
      switch action {
      case .domain: status = "域名已更改"
      case .clearCookies: status = "已清除 Cookie"
      default: status = "已保存"
      }
    }
  }

  private func sessionChanged() {
    changed?()
    accountRevision += 1
    NotificationCenter.default.post(name: .parkSiteAccountChanged, object: site.key)
  }

  private func pluginChanged() {
    settings = nil; state = nil; account = nil; editingDomain = false; domainDraft = ""
    attempt += 1; changed?()
    NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
  }

  private func optionRows(_ options: [PluginOption], _ settings: SiteSettings) -> some View {
    ForEach(options) { option in
      let label = settings.localized(option.label ?? option.key)
      let value = state?.values[option.key] ?? option.defaultValue
      if option.type == "switch" {
        Toggle(label, isOn: Binding(get: { value == .flag(true) }, set: { save(option, .flag($0)) }))
          .disabled(option.key == "managedAccount" && settings.login?.managedAccount == true)
      } else {
        Button {
          error = nil; status = nil; draft = option.isPrivate ? "" : value?.fieldText ?? ""; editing = option
        } label: {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
              Text(label).font(.body.weight(.medium))
                .foregroundColor(ParkPalette.onSurface(scheme))
              Group {
                if option.key == "siteCookieImport" {
                  if importedCookies { Text(tr("已导入")) }
                } else if option.isPrivate {
                  Text(state?.configured.contains(option.key) == true ? "••••••" : tr("未设置"))
                } else if let choice = option.values?.first(where: { $0.value == value }) {
                  Text(settings.localized(choice.label))
                } else if let text = value?.fieldText, !text.isEmpty { Text(text) }
                else { Text(tr("未设置")) }
              }.font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 2)
            Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(.secondary)
          }.frame(minHeight: 46).multilineTextAlignment(.leading).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("site-option:" + option.key)
      }
    }
  }

  private func login(_ form: SiteLoginForm, _ settings: SiteSettings) -> some View {
    ParkForm {
      Section {
        Text(tr("登录信息会发送给原站，登录会话会保存在本机。")).font(.caption)
        if let hint = form.hint, !hint.isEmpty { Text(settings.localized(hint)) }
        ForEach(form.fields ?? []) { field in
          let binding = Binding<String>(get: { values[field.key] ?? "" }, set: { values[field.key] = $0 })
          let name = settings.localized(field.label ?? field.key)
          if field.secret == true || ["cookies","session"].contains(form.type ?? "") {
            SecureField(name, text: binding)
          } else { TextField(name, text: binding) }
        }
      }
      Button(settings.localized(form.title ?? "登录")) {
        guard form.accepts(values) else { return }
        let submitted = values
        values = [:]
        perform {
          let result = try await session.signIn(library, source: site.key, values: submitted)
          account = result; signingIn = false
          if result.loggedIn { changed?(); signedIn?() }
        }
      }.buttonStyle(ParkPrimaryButtonStyle()).disabled(!form.accepts(values))
        .listRowBackground(Color.clear)
    }
  }

  private func editor(_ option: PluginOption, _ settings: SiteSettings) -> some View {
    ParkForm {
      let title = settings.localized(option.label ?? option.key)
      if option.type == "select" {
        Section(header: Text(title)) {
          ForEach(option.values ?? [], id: \.value) { choice in
            let current = (state?.values[option.key] ?? option.defaultValue) == choice.value
            Button { save(option, choice.value) } label: {
              HStack {
                Text(settings.localized(choice.label))
                Spacer()
                if current { Image(systemName: "checkmark").font(.headline).foregroundColor(.accentColor) }
              }.frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(current ? .isSelected : [])
          }
        }
      } else {
        if option.key == "siteRequestHeaders" {
          Text(tr("Cookie 请使用「导入本站 Cookie」，User-Agent 请使用「自定义 User-Agent」。")).font(.caption)
        }
        if option.isPrivate { SecureField(title, text: $draft) }
        else { TextField(title, text: $draft) }
        Button(tr("保存")) {
          if option.type == "number" {
            guard let n = Decimal(string: draft, locale: Locale(identifier: "en_US_POSIX")) else { error = "保存失败，请重试"; return }
            save(option, .number(n))
          } else { save(option, .text(draft)) }
        }.buttonStyle(ParkPrimaryButtonStyle()).listRowBackground(Color.clear)
      }
    }
  }

  private func save(_ option: PluginOption, _ value: PluginOptionValue) {
    if option.key == "siteCookieImport" { importedCookies = false }
    perform(inPlace: option.type == "switch") {
      do {
        state = try await session.changeSiteOption(library, source: site.key, key: option.key, value: value, management: management)
      } catch SourceFailure.Configuration where option.key == "siteCookieImport" {
        error = "Cookie 格式无效，请检查名称、值和长度。"
        return
      } catch SourceFailure.Storage {
        error = "保存失败，请重试"
        return
      }
      if option.key == "siteCookieImport" { importedCookies = true }
      editing = nil; draft = ""; status = "已保存"; sessionChanged()
    }
  }

  private func perform(inPlace: Bool = false, _ action: @escaping @MainActor () async throws -> Void) {
    guard operation == nil else { return }
    error = nil; status = nil
    savingSwitch = inPlace
    operation = Task {
      defer { operation = nil; savingSwitch = false }
      do { try await action() }
      catch { if !Task.isCancelled { self.error = siteMessage(error) } }
    }
  }
}

private extension PluginOption {
  var isPrivate: Bool { secret == true || type == "password" }
}
private extension PluginOptionValue {
  var fieldText: String? {
    switch self {
    case .text(let v): return v
    case .number(let v): return NSDecimalNumber(decimal: v).stringValue
    case .flag, .list, .none: return nil
    }
  }
}

@MainActor private struct SiteInfoRow: View {
  let settings: SiteSettings
  let brand: String?
  let tr: (String) -> String
  var body: some View {
    HStack(spacing: ParkGap.m) {
      ParkSiteAvatar(name: settings.name, brandColor: brand, size: 44, circular: true)
      VStack(alignment: .leading, spacing: 4) {
        Text(settings.name).font(.title3.bold())
        if let host = settings.homepage?.host {
          Text(host).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
            .accessibilityIdentifier("site-current-host")
        }
      }
      Spacer(minLength: 4)
      VStack(alignment: .trailing, spacing: 4) {
        Text("v" + settings.plugin.version).font(.subheadline.monospacedDigit())
        Text(tr(settings.plugin.origin == "builtin" ? "内置站点" : settings.plugin.origin == "official" ? "官方" : "第三方站点"))
          .font(.caption).foregroundStyle(.secondary)
      }
    }.padding(.vertical, 6)
  }
}

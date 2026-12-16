import ParkCore
import SwiftUI
import ImageIO
#if os(macOS)
import AppKit
#else
import UIKit
#endif

extension Notification.Name {
  static let parkDirectoryScopeChanged = Notification.Name("ParkDirectoryScopeChanged")
  static let parkFavoriteSitesChanged = Notification.Name("ParkFavoriteSitesChanged")
  static let parkSiteOrderChanged = Notification.Name("ParkSiteOrderChanged")
}

@MainActor final class SiteDisplayOrder: ObservableObject {
  @Published private(set) var elapsed: [String: TimeInterval] = [:]
  @Published private(set) var measured = false

  @Published private(set) var retrying = Set<String>()
  @Published private(set) var retryMessages: [String: String] = [:]

  func retryAccess(_ site: InstalledSite, session: ProgressSession, library: SourceLibrary) async {
    guard retrying.insert(site.key).inserted else { return }
    retryMessages.removeValue(forKey: site.key)
    var successful = false
    do {
      _ = try await session.sitePage(library, site: site, keyword: "", page: 1, cursor: nil)
      successful = true
    } catch { /* A failed feed can still record an HTTP 451. */ }
    let restricted = try? await session.siteRestricted(library, key: site.key)
    let message = restricted == true ? "仍受访问限制"
      : (successful && restricted == false ? "站点已恢复访问" : "重试未成功")
    retryMessages[site.key] = message
    retrying.remove(site.key)
    NotificationCenter.default.post(name: .parkSiteAvailabilityChanged, object: nil)
    expiry[site.key]?.cancel()
    expiry[site.key] = Task {
      do { try await Task.sleep(nanoseconds: 5_000_000_000) } catch { return }
      retryMessages.removeValue(forKey: site.key)
      expiry.removeValue(forKey: site.key)
    }
  }

  private var expiry: [String: Task<Void, Never>] = [:]
  @Published private(set) var contentScope = ""
  @Published private(set) var scopeSaving = false
  @Published private(set) var scopeSaveFailed = false

  func loadScope(_ stored: String?, session: ProgressSession) async {
    guard !scopeSaving else { return }
    let legacyKey = "discovery.contentScope"
    if stored == nil, let previous = UserDefaults.standard.string(forKey: legacyKey),
       ["ko", "all"].contains(previous) {
      contentScope = previous
      await saveScope(previous, session: session)
    } else {
      contentScope = stored ?? ""
    }
  }

  func saveScope(_ value: String, session: ProgressSession) async {
    guard !scopeSaving, ["ko", "all"].contains(value) else { return }
    scopeSaving = true
    defer { scopeSaving = false }
    do {
      let json = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
      try await session.setPreference("discoveryContentScope", json: json)
      contentScope = value
      scopeSaveFailed = false
      UserDefaults.standard.removeObject(forKey: "discovery.contentScope")
      NotificationCenter.default.post(name: .parkDirectoryScopeChanged, object: nil)
    } catch { scopeSaveFailed = true }
  }

  func ordered(_ sites: [InstalledSite]) -> [InstalledSite] {
    guard measured else { return sites }
    return sites.enumerated().sorted { first, second in
      let a = elapsed[first.element.id] ?? .infinity, b = elapsed[second.element.id] ?? .infinity
      return a == b ? first.offset < second.offset : a < b
    }.map(\.element)
  }

  func clear() { elapsed = [:]; measured = false }

  func measure(_ session: ProgressSession, library: SourceLibrary) async throws {
    let sites = try await session.sites(library).filter { $0.unavailable != true && $0.entryFeed != nil }
    var result: [String: TimeInterval] = [:]
    await withTaskGroup(of: (String, TimeInterval?).self) { group in
      var remaining = sites.makeIterator()
      func submit(_ site: InstalledSite) {
        group.addTask {
          let start = ProcessInfo.processInfo.systemUptime
          let elapsed = await withTaskGroup(of: TimeInterval?.self) { probe in
            probe.addTask {
              do {
                _ = try await session.sitePage(library, site: site, keyword: "", page: 1, cursor: nil)
                return ProcessInfo.processInfo.systemUptime - start
              } catch { return nil }
            }
            probe.addTask { try? await Task.sleep(nanoseconds: 8_000_000_000); return nil }
            let first = await probe.next() ?? nil
            probe.cancelAll()
            return first
          }
          return (site.id, elapsed)
        }
      }
      for _ in 0..<6 { if let site = remaining.next() { submit(site) } }
      while let (id, time) = await group.next() {
        if let time { result[id] = time }
        if !Task.isCancelled, let site = remaining.next() { submit(site) }
      }
    }
    try Task.checkCancellation()
    elapsed = result
    measured = true
  }
}

enum InstalledSources {
  static let library: SourceLibrary? = {
    guard let resources = Bundle.main.url(forResource: "ParkSources", withExtension: nil),
      let cache = try? FileManager.default.url(
        for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    else { return nil }
    return SourceLibrary(resources: resources, cache: cache)
  }()
}

enum DirectoryPolicy {
  static func koreanOnly(_ scope: String, locale: String) -> Bool {
    let language = locale.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first
    return scope == "ko" || (scope.isEmpty && language == "ko")
  }

  static func includes(_ site: InstalledSite, korean: Bool, search: String = "") -> Bool {
    site.enabled && (!korean || site.koreanContent) &&
      (search.isEmpty || (site.name ?? "").localizedCaseInsensitiveContains(search) ||
       site.key.localizedCaseInsensitiveContains(search))
  }

  // Preserve the user's order. HTTP 451 changes only the displayed sections.
  struct Sections {
    let available: [InstalledSite]
    let restricted: [InstalledSite]
    let favorites: [InstalledSite]
    let starred: Set<String>
    let hiddenFavoriteCount: Int

    init(_ rows: [InstalledSite], favoriteKeys: [String]) {
      available = rows.filter { !$0.restricted }
      restricted = rows.filter(\.restricted)
      favorites = DirectoryPolicy.favorites(favoriteKeys, among: available)
      starred = Set(favoriteKeys)
      hiddenFavoriteCount = starred.subtracting(rows.map(\.key)).count
    }

    var others: [InstalledSite] { available.filter { !starred.contains($0.key) } }
  }

  static func favorites(_ keys: [String], among sites: [InstalledSite]) -> [InstalledSite] {
    guard !keys.isEmpty else { return [] }
    let byKey = Dictionary(sites.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    var seen = Set<String>()
    return keys.compactMap { seen.insert($0).inserted ? byKey[$0] : nil }
  }

  static func previews(_ site: InstalledSite, dataSaver: Bool, hidden: Set<String>) -> Bool {
    site.enabled && !dataSaver && !site.restricted && site.unavailable != true &&
      !hidden.contains(site.key) && site.entryFeed != nil
  }
}

struct DirectoryScopePicker: View {
  @Environment(\.colorScheme) private var scheme
  let locale: String
  let tr: (String) -> String
  let session: ProgressSession
  @EnvironmentObject private var order: SiteDisplayOrder

  @Environment(\.sizeCategory) private var typeSize

  var body: some View {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4),
                             count: typeSize.isAccessibilityCategory ? 1 : 2), spacing: 4) {
      ForEach(["ko", "all"], id: \.self) { value in
        let selected = DirectoryPolicy.koreanOnly(order.contentScope, locale: locale) == (value == "ko")
        Button { Task { await order.saveScope(value, session: session) } } label: {
          HStack(spacing: 6) {
            if selected { Image(systemName: "checkmark").font(.caption.bold()).accessibilityHidden(true) }
            Text(tr(value == "ko" ? "支持韩语" : "显示全部站点"))
              .font(.subheadline.weight(selected ? .semibold : .regular))
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, minHeight: 44)
          .foregroundColor(selected ? .accentColor : ParkPalette.onSurfaceVariant(scheme))
          .background(selected ? Color.accentColor.opacity(0.13) : Color.clear, in: Capsule())
          .contentShape(Rectangle())
        }.buttonStyle(.plain)
         .disabled(order.scopeSaving)
         .accessibilityAddTraits(selected ? .isSelected : [])
      }
    }.padding(3).background(ParkPalette.surfaceLow(scheme), in: RoundedRectangle(cornerRadius: 24))
     .accessibilityElement(children: .contain).accessibilityLabel(tr("内容语言"))
    if order.scopeSaveFailed { Text(tr("保存失败，请重试")).font(.subheadline) }
  }
}

/// A single wake-up per visible list, based on the Rust transport's remaining
/// lifetime. Re-read local status only. No reachability checks or polling.
struct SiteAvailabilityUpdates: ViewModifier {
  let sites: [InstalledSite]
  let reload: () -> Void

  func body(content: Content) -> some View {
    let deadline = sites.lazy.compactMap(\.restrictionDeadline).min()
    content
      .onReceive(NotificationCenter.default.publisher(for: .parkSiteAvailabilityChanged)) { _ in reload() }
      .task(id: deadline) {
        guard let deadline else { return }
        let delay = max(0, deadline - ProcessInfo.processInfo.systemUptime)
        do {
          try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
          try Task.checkCancellation()
          reload()
        } catch { /* List dismissed or another restriction changed the deadline. */ }
      }
  }
}

extension InstalledSite {
  // Moving between sections must not reuse the old row's controls in a LazyVStack.
  var directoryRowID: String { (restricted ? "restricted:" : "available:") + key }

  // Keep the plugin's name and ID intact. Localize a trailing category label only.
  func directoryName(_ tr: (String) -> String) -> String {
    let original = name ?? key
    guard let label = appleCategoryOptions.first(where: { $0.id == category })?.label,
          original.hasSuffix(" " + label) else { return original }
    return String(original.dropLast(label.count)) + tr(label)
  }
}

@MainActor struct DirectorySiteRow: View {
  @Environment(\.colorScheme) private var scheme
  @EnvironmentObject private var status: SiteDisplayOrder
  let site: InstalledSite
  let session: ProgressSession
  let library: SourceLibrary?
  let starred: Bool
  let saving: Bool
  let tr: (String) -> String
  let open: () -> Void
  let toggle: () -> Void
  var settings: (() -> Void)? = nil

  @Environment(\.sizeCategory) private var textSize

  private var separateActions: Bool { textSize.isAccessibilityCategory || site.restricted }

  private var nameButton: some View {
    Button(action: open) {
      HStack(spacing: ParkGap.m) {
        ParkSiteAvatar(name: site.name ?? site.key, brandColor: site.brandColor, size: 34, circular: true)
        Text(site.directoryName(tr)).font(.body.weight(.medium))
          .foregroundColor(ParkPalette.onSurface(scheme)).multilineTextAlignment(.leading)
      }
      .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityIdentifier("site-row:" + site.key)
  }

  private var actions: some View {
    HStack(spacing: 4) {
      if site.restricted, site.entryFeed != nil, let library {
        if status.retrying.contains(site.key) {
          ProgressView().frame(minWidth: 44, minHeight: 44).accessibilityLabel(tr("正在重试"))
        } else {
          Button { Task { await status.retryAccess(site, session: session, library: library) } } label: {
            Image(systemName: "arrow.clockwise").foregroundColor(.accentColor)
              .frame(width: 44, height: 44).contentShape(Rectangle())
          }.accessibilityLabel(tr("重试") + " " + site.directoryName(tr)).help(tr("重试"))
        }
      }
      if let settings {
        Button(action: settings) {
          Image(systemName: "gearshape").foregroundColor(ParkPalette.onSurfaceVariant(scheme))
            .frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(tr("站点设置") + " " + site.directoryName(tr))
          .accessibilityIdentifier("quick-settings:" + site.key)
      }
      Button(action: toggle) {
        Image(systemName: starred ? "star.fill" : "star")
          .foregroundColor(starred ? .accentColor : ParkPalette.onSurfaceVariant(scheme))
          .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }.disabled(saving)
       .accessibilityLabel(tr(starred ? "移出常用站点" : "加入常用站点") + " " + site.directoryName(tr))
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if separateActions {
        nameButton
        actions
      } else {
        HStack { nameButton; actions }
      }
      if site.restricted {
        Label(tr("当前网络限制访问"), systemImage: "exclamationmark.circle")
          .font(.caption).foregroundColor(ParkPalette.onSurfaceVariant(scheme))
          .padding(.bottom, ParkGap.s)
      } else if site.unavailable == true { Text(tr("站点加载失败，请重试")).font(.subheadline) }
      if let message = status.retryMessages[site.key],
         site.restricted || message == "站点已恢复访问" {
        Text(tr(message)).font(.subheadline).foregroundStyle(.secondary)
      }
    }.buttonStyle(.borderless)
  }
}

@MainActor struct SourceDirectory: View {
  @Environment(\.colorScheme) private var scheme
  @EnvironmentObject private var displayOrder: SiteDisplayOrder
  let session: ProgressSession
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  let close: () -> Void
  @State private var sites: [InstalledSite]?
  @State private var chosen: InstalledSite?
  @State private var managing = false
  @State private var options: InstalledSite?
  @State private var searchOnly = false
  @State private var hidden = Set<String>()
  @State private var failed = false
  @State private var retry = 0

  @State private var saveFailedKey: String?
  @State private var favoriteKeys: [String] = []
  @State private var savingStar = false
  @State private var query = ""

  private func toggleStar(_ key: String) {
    guard !savingStar else { return }
    saveFailedKey = nil
    savingStar = true
    Task {
      defer { savingStar = false }
      do {
        favoriteKeys = try await session.setFavoriteSite(key, selected: !favoriteKeys.contains(key))
        NotificationCenter.default.post(name: .parkFavoriteSitesChanged, object: nil)
      } catch { saveFailedKey = key }
    }
  }

  @ViewBuilder private func row(_ site: InstalledSite, starred: Bool) -> some View {
    DirectorySiteRow(site: site, session: session, library: InstalledSources.library, starred: starred,
                     saving: savingStar, tr: tr, open: { searchOnly = false; chosen = site },
                     toggle: { toggleStar(site.key) }, settings: { options = site })
      .contextMenu {
        Button(tr("站点设置")) { options = site }
        if site.search == true { Button(tr("搜索")) { searchOnly = true; chosen = site } }
        Toggle(tr("显示该站点的作品并自动加载"), isOn: Binding(get: { !hidden.contains(site.key) }, set: { value in
          Task {
            do { hidden = Set(try await session.setHomeSite(site.key, visible: value)) }
            catch { saveFailedKey = site.key }
          }
        }))
      }
    if saveFailedKey == site.key { Text(tr("保存失败，请重试")).font(.subheadline) }
  }

  @ViewBuilder private func siteSection(_ rows: [InstalledSite], title: String, starred: Set<String>) -> some View {
    if !rows.isEmpty {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(title).font(.title3.bold())
        Text("(\(rows.count))").font(.subheadline.weight(.medium)).foregroundColor(.accentColor)
      }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader).padding(.top, ParkGap.l)
      ForEach(rows, id: \.directoryRowID) { site in
        VStack(alignment: .leading, spacing: 0) { row(site, starred: starred.contains(site.key)) }
          .padding(.leading, ParkGap.m).padding(.trailing, 4).padding(.vertical, 5)
          .background(ParkPalette.card(scheme), in: RoundedRectangle(cornerRadius: ParkRadii.medium))
      }
    }
  }

  var body: some View {
    if managing, let library = InstalledSources.library {
      SiteOrderView(session: session, library: library, locale: locale, tr: tr) {
        managing = false
        retry += 1
      }
    } else if let chosen, let library = InstalledSources.library {
      SourceResults(
        session: session, library: library, site: chosen, locale: locale, incognito: incognito,
        tr: tr, startInSearch: searchOnly
      ) { self.chosen = nil; searchOnly = false }.id(chosen.id)
    } else {
      VStack(spacing: 0) {
        ParkPageHeader(title: tr("全部站点"), tr: tr, back: close) {
          Button(tr("站点管理")) { managing = true }.font(.subheadline).frame(minHeight: 44)
        }
        if failed {
          Button(tr("站点加载失败，请重试")) { retry += 1 }.padding()
          Spacer()
        } else if let sites {
          let korean = DirectoryPolicy.koreanOnly(displayOrder.contentScope, locale: locale)
          let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
          let visible = sites.filter {
            DirectoryPolicy.includes($0, korean: korean, search: needle) ||
            (!needle.isEmpty && DirectoryPolicy.includes($0, korean: korean) &&
              $0.directoryName(tr).localizedCaseInsensitiveContains(needle))
          }
          let sections = DirectoryPolicy.Sections(displayOrder.ordered(visible), favoriteKeys: favoriteKeys)
          ScrollView {
            LazyVStack(alignment: .leading, spacing: ParkGap.s) {
              HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary).accessibilityHidden(true)
                TextField(tr("按名称搜索站点"), text: $query).textFieldStyle(.plain)
                if !query.isEmpty {
                  Button { query = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44) }
                    .accessibilityLabel(tr("清空")).buttonStyle(.plain)
                }
              }
              .padding(.leading, ParkGap.m).padding(.trailing, 4).frame(minHeight: 48)
              .background(ParkPalette.card(scheme), in: RoundedRectangle(cornerRadius: ParkRadii.medium))
              .overlay(RoundedRectangle(cornerRadius: ParkRadii.medium).stroke(ParkPalette.outlineVariant(scheme)))
              DirectoryScopePicker(locale: locale, tr: tr, session: session)
              let hiddenCount = sections.hiddenFavoriteCount
              if hiddenCount > 0 {
                Text(tr("未显示的常用站点：{count}").replacingOccurrences(of: "{count}", with: String(hiddenCount)))
                  .font(.subheadline).foregroundStyle(.secondary)
              }
              if visible.isEmpty {
                Label(tr("没有符合条件的站点"), systemImage: "magnifyingglass").foregroundStyle(.secondary).padding(.top)
                if korean { Button(tr("显示全部站点")) { Task { await displayOrder.saveScope("all", session: session) } } }
              }
              siteSection(sections.favorites, title: tr("常用站点"), starred: sections.starred)
              siteSection(sections.others, title: tr(sections.favorites.isEmpty ? "全部站点" : "其他站点"), starred: sections.starred)
              siteSection(sections.restricted, title: tr("访问受限") + " · HTTP 451", starred: sections.starred)
            }.padding(.horizontal, ParkGap.page).padding(.bottom, ParkGap.xl)
          }
        } else {
          ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }.foregroundColor(ParkPalette.onSurface(scheme))
       .background(ParkPalette.surface(scheme).ignoresSafeArea())
       .modifier(SiteAvailabilityUpdates(sites: sites ?? []) { retry += 1 })
      .onReceive(NotificationCenter.default.publisher(for: .parkDirectoryScopeChanged)) { _ in
        Task { if let settings = try? await session.privacySettings() { await displayOrder.loadScope(settings.discoveryContentScope, session: session) } }
      }
      .onReceive(NotificationCenter.default.publisher(for: .parkFavoriteSitesChanged)) { _ in
        Task { if let settings = try? await session.privacySettings() { favoriteKeys = settings.favoriteSites ?? [] } }
      }
      .onReceive(NotificationCenter.default.publisher(for: .parkHomeSiteVisibilityChanged)) { _ in
        retry += 1
      }.task(id: retry) {
        failed = false
        do {
          guard let library = InstalledSources.library else { throw CocoaError(.fileNoSuchFile) }
          let loaded = try await session.sites(library)
          let preferences = try await session.privacySettings()
          try Task.checkCancellation()
          await displayOrder.loadScope(preferences.discoveryContentScope, session: session)
          try Task.checkCancellation()
          sites = loaded
          hidden = Set(preferences.homeHiddenSources ?? [])
          favoriteKeys = preferences.favoriteSites ?? []
        } catch { if !Task.isCancelled { failed = true } }
      }.parkSheet(item: $options) { site in
        if let library = InstalledSources.library {
          SiteSettingsPage(session: session, library: library, site: site, locale: locale, tr: tr,
                           changed: { retry += 1 }, signedIn: { options = nil })
        }
      }
    }
  }
}

@MainActor struct ReferenceDirectory: View {
  let session: ProgressSession
  let library: SourceLibrary
  let domain: String
  let sites: [InstalledSite]
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  let back: () -> Void
  @State private var input = ""
  @State private var keyword: String?
  @State private var source: InstalledSite?

  var body: some View {
    if let keyword {
      AggregateSearchPage(session: session, locale: locale, incognito: incognito, tr: tr,
          back: { self.keyword = nil }, initialKeyword: keyword, category: domain, metadataOnly: true)
    } else if let source {
      SourceResults(session: session, library: library, site: source, locale: locale, incognito: incognito,
                    tr: tr, referenceDomain: domain) { self.source = nil }
    } else {
      VStack(alignment: .leading) {
        ParkPageHeader(title: tr("搜索作品资料"), tr: tr, back: back)
        HStack {
          TextField(tr(domain == "jav" ? "搜索番号、作品名或演员" : "搜索作品名、标签或作者"), text: $input).onSubmit(submit)
            .accessibilityIdentifier("reference-keyword")
          Button(tr("搜索"), action: submit)
          if !input.isEmpty {Button(tr("清空")){input=""}}
        }
        ParkList(sites) { site in Button(site.name ?? site.key) { source = site } }
      }.padding()
    }
  }

  private func submit() {
    let term = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if !term.isEmpty { keyword = term }
  }
}

@MainActor struct ReferenceDetailPage: View {
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let id: String
  let locale:String
  let incognito:Bool
  let domain:String?
  let tr: (String) -> String
  let back: () -> Void
  @StateObject private var prompt = SitePrompt()
  @State private var reference: ChartReference?
  @State private var failure: String?
  @State private var attempt = 0

  var body: some View {
    VStack(spacing: 0) {
      ParkPageHeader(title: reference?.title ?? tr("作品详情"), tr: tr, back: back)
      ParkList {
        if let reference {
          ReferenceCodeActions(session:session,code:reference.code,domain:domain,locale:locale,incognito:incognito,tr:tr)
          if let description = reference.description { Text(description) }
          ReferenceResources(session:session,library:library,site:site,item:reference,tr:tr).id([site.key,reference.id])
        } else if let failure {
          Text(tr(failure)); Button(tr("重试")) { attempt += 1 }
        } else { ProgressView() }
      }
    }.task(id: attempt) {
      failure = nil
      do {
        let result = try await prompt.perform { ticket in
          try await session.referenceDetail(library, site: site, referenceID: id, confirmation: ticket)
        }
        try Task.checkCancellation()
        reference = result
      } catch { if !Task.isCancelled { failure = siteMessage(error) } }
    }.siteConfirmation(prompt, tr: tr)
  }
}

@MainActor struct ReferenceCodeActions:View {
  let session:ProgressSession
  let code:String?
  let domain:String?
  let locale:String
  let incognito:Bool
  let tr:(String)->String
  @State private var searching=false
  @State private var copied=false
  var body:some View {
    if let code=code?.trimmingCharacters(in:.whitespacesAndNewlines),!code.isEmpty {
      Text(code).textSelection(.enabled)
      Button(tr(copied ? "已复制":"复制编号")){
        #if os(iOS)
        UIPasteboard.general.string=code
        #elseif os(macOS)
        NSPasteboard.general.clearContents();NSPasteboard.general.setString(code,forType:.string)
        #endif
        copied=true
      }.accessibilityIdentifier("reference-copy-code")
      Button(tr("跨站查找版本")){searching=true}.accessibilityIdentifier("reference-find-code")
        .parkSheet(isPresented:$searching){
          AggregateSearchPage(session:session,locale:locale,incognito:incognito,tr:tr,back:{searching=false},initialKeyword:code,category:domain,metadataOnly:false)
        }
    }
  }
}

@MainActor struct ReferenceResources:View {
  let session:ProgressSession
  let library:SourceLibrary
  let site:InstalledSite
  let item:ChartReference
  let tr:(String)->String
  @Environment(\.openURL) private var openURL
  @State private var expanded=false
  @State private var attempt=0
  @State private var rows:[ChartReferenceMagnet]?
  @State private var failure:String?
  @State private var notice:String?
  @State private var copied:String?
  @State private var image:Selection?
  @StateObject private var prompt=SitePrompt()
  private struct Selection:Identifiable { let id:Int }

  var body:some View {
    Group {
      if let url=item.originalURL {
        Button(tr("打开原站")){
          notice=nil
          openURL(url){ok in if !ok {notice="无法打开原站，请稍后重试"}}
        }.accessibilityIdentifier("reference-open-original")
      }
      if !item.imageURLs.isEmpty {
        DisclosureGroup(tr("预览图")){
          ForEach(item.imageURLs.indices,id:\.self){idx in
            Button(tr("预览图 {index}").replacingOccurrences(of:"{index}",with:String(idx+1))) {image=Selection(id:idx)}
          }
        }.parkSheet(item:$image){selection in
          ReferencePhoto(session:session,library:library,site:site.key,urls:item.imageURLs,start:selection.id,tr:tr,close:{image=nil})
        }
      }
      if site.metadataMagnets {
        DisclosureGroup(tr("磁链资源"),isExpanded:$expanded){
          if let failure {
            Text(tr(failure))
            Button(tr("重试")){self.failure=nil;attempt+=1}.accessibilityIdentifier("reference-retry-magnets")
          } else if let rows {
            if rows.isEmpty { Text(tr("暂无磁链资源")).foregroundStyle(.secondary) }
            ForEach(rows){row in
              VStack(alignment:.leading){
                Text(row.name).font(.headline)
                if !row.info.isEmpty { Text(row.info) }
                if !row.tags.isEmpty { Text(row.tags.joined(separator:" · ")).foregroundStyle(.secondary) }
                HStack {
                  Button(tr(copied==row.id ? "已复制":"复制磁链")){
                    #if os(macOS)
                    NSPasteboard.general.clearContents();NSPasteboard.general.setString(row.url.absoluteString,forType:.string)
                    #else
                    UIPasteboard.general.string=row.url.absoluteString
                    #endif
                    notice=nil;copied=row.id
                  }
                  Button(tr("打开磁链")){notice=nil;openURL(row.url){ok in if !ok {notice="无法打开磁链，请安装支持磁链的应用或复制链接"}}}
                }.buttonStyle(.borderless)
              }
            }
          } else { ProgressView() }
        }.task(id:expanded ? attempt : -1){
          guard expanded,rows==nil else{return}
          do{
            let value=try await prompt.perform{try await session.referenceMagnets(library,site:site,referenceID:item.id,confirmation:$0)}
            try Task.checkCancellation();rows=value;failure=nil
          }catch{if !Task.isCancelled {failure=siteMessage(error)}}
        }.siteConfirmation(prompt,tr:tr)
      }
      if let notice {Text(tr(notice)).foregroundStyle(.secondary)}
    }
  }
}

@MainActor private struct ReferencePhoto:View {
  let session:ProgressSession
  let library:SourceLibrary
  let site:String
  let urls:[URL]
  let tr:(String)->String
  let close:()->Void
  @State private var index:Int
  @State private var image:CGImage?
  @State private var failed=false
  @State private var attempt=0
  @State private var zoom:CGFloat=1
  @GestureState private var pinch:CGFloat=1
  init(session:ProgressSession,library:SourceLibrary,site:String,urls:[URL],start:Int,tr:@escaping(String)->String,close:@escaping()->Void){
    self.session=session;self.library=library;self.site=site;self.urls=urls;self.tr=tr;self.close=close;_index=State(initialValue:start)
  }
  var body:some View{
    VStack{
      HStack{
        ParkBackButton(tr: tr, action: close)
        Spacer()
        Button{move(-1)}label:{Image(systemName:"chevron.backward")}.accessibilityLabel(tr("上一页")).disabled(index==0)
        Text("\(index+1) / \(urls.count)").monospacedDigit()
        Button{move(1)}label:{Image(systemName:"chevron.forward")}.accessibilityLabel(tr("下一页")).disabled(index+1>=urls.count)
      }.padding()
      if let image {
        GeometryReader { geo in
          let fit=min(geo.size.width/CGFloat(image.width),geo.size.height/CGFloat(image.height))
          let scale=max(1,min(6,zoom*pinch))
          ScrollView([.horizontal,.vertical]){
            Image(decorative:image,scale:1).resizable()
              .frame(width:CGFloat(image.width)*fit*scale,height:CGFloat(image.height)*fit*scale)
              .frame(minWidth:geo.size.width,minHeight:geo.size.height)
              .simultaneousGesture(MagnificationGesture().updating($pinch){v,s,_ in s=v}.onEnded{zoom=max(1,min(6,zoom*$0))})
              .onTapGesture(count:2){zoom=zoom>1 ? 1:2}
          }
        }
      } else if failed {
        Text(tr("图片加载失败"));Button(tr("重试")){failed=false;attempt+=1}
      }else{ProgressView()}
    }.task(id:[index,attempt]){
      let requested=index
      guard urls.indices.contains(requested) else{failed=true;return}
      do{
        let asset=try await session.siteImage(library,site:site,address:urls[requested].absoluteString)
        let value=try await decodedPage(asset,maxSize:4096)
        try Task.checkCancellation();guard index==requested else{return};image=value
      }catch{if !Task.isCancelled && index==requested{failed=true}}
    }
  }
  private func move(_ off:Int){
    guard urls.indices.contains(index+off) else{return}
    image=nil;failed=false;zoom=1;index+=off
  }
}

// SwiftUI supplies an insertion slot in the original list. Convert it to
// one stable anchor, including for filtered or manually sorted site lists.
enum ParkReorder {
  static func move(_ offsets: IndexSet, to target: Int, keys: [String]) -> (key: String, anchor: String, after: Bool)? {
    guard offsets.count == 1, let old = offsets.first, keys.indices.contains(old),
          (0...keys.count).contains(target), old != target, old + 1 != target else { return nil }
    return (keys[old], keys[target > old ? target - 1 : target], target > old)
  }
}

@MainActor struct SiteOrderView: View {
  @EnvironmentObject private var displayOrder: SiteDisplayOrder
  let session: ProgressSession
  let library: SourceLibrary
  let locale: String
  let tr: (String) -> String
  let back: () -> Void
  var startInFavorites = false
  @State private var favoriteKeys: [String] = []
  @State private var favoritesOnly = false
  @State private var categoryFilter: String?
  @State private var filterQuery = ""
  @State private var rows: [ProgressSession.ManagedSite] = []
  @State private var editingSite: ProgressSession.ManagedSite?
  @State private var busy = false
  @State private var failed = false
  @State private var confirm = false
  @State private var categories = false
  @State private var measuring = false
  @State private var selecting = false
  @State private var selected = Set<String>()
  @State private var removing = false
  @State private var updates: [ProgressSession.SiteUpdate] = []
  @State private var notice: String?
  @State private var adding = false
  @State private var address = ""
  @State private var repository: [ProgressSession.RepositorySite] = []
  @State private var review: ProgressSession.SiteReview?
  @State private var applyingUpdates = false
  @State private var autoCheck = false
  @State private var pendingUpdate: ProgressSession.SiteUpdate?

  private var visibleRows: [ProgressSession.ManagedSite] {
    let candidates: [ProgressSession.ManagedSite]
    if favoritesOnly {
      let byKey = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
      candidates = favoriteKeys.compactMap { byKey[$0] }
    } else { candidates = rows }
    let needle = filterQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    return candidates.filter { row in
      (categoryFilter == nil || row.category == categoryFilter) &&
      (needle.isEmpty || row.name.localizedCaseInsensitiveContains(needle) || row.id.localizedCaseInsensitiveContains(needle))
    }
  }

  private var orderControls: some View {
    VStack(spacing: 4) {
      HStack(spacing: 8) {
        ParkSearchBox(title: tr("按名称搜索站点"), tr: tr, text: $filterQuery, identifier: "manage-search")
        Menu {
          Button(tr("全部分类")) { categoryFilter = nil }
          ForEach(appleCategoryOptions) { category in
            Button(tr(category.label)) { categoryFilter = category.id }
          }
        } label: {
          ParkMenuPill(title: tr(appleCategoryOptions.first { $0.id == categoryFilter }?.label ?? "全部分类"),
                       selected: categoryFilter != nil)
        }.accessibilityIdentifier("manage-category")
      }
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 6) {
          ParkFilterPill(label: tr("全部站点"), selected: !favoritesOnly, icon: "globe") { favoritesOnly = false }
            .accessibilityIdentifier("order-sites")
          ParkFilterPill(label: tr("常用站点"), selected: favoritesOnly, icon: "star") { favoritesOnly = true }
            .accessibilityIdentifier("order-favorites")
          ParkFilterPill(label: tr("分类顺序"), selected: false, icon: "line.3.horizontal") { categories = true }
            .accessibilityIdentifier("order-categories")
        }
      }
    }
    .padding(.horizontal, ParkGap.page).disabled(busy || measuring || selecting)
  }

  private var chosen: [ProgressSession.ManagedSite] { rows.filter { selected.contains($0.id) } }
  private var removable: [ProgressSession.ManagedSite] { chosen.filter(\.thirdParty) }
  private var linkKeys: [String] { repository.filter { $0.linkVersion != nil }.compactMap(\.key) }

  @ViewBuilder private var actions: some View {
    if selecting {
      HStack {
        Button(tr("取消")) { selecting = false; selected.removeAll() }
        Button(tr(selected.count == visibleRows.count ? "取消全选" : "全选")) {
          selected = selected.count == visibleRows.count ? [] : Set(visibleRows.map(\.id))
        }
        Menu(tr("批量操作") + " (\(selected.count))") {
          Button(tr("启用")) { edit("enable") }
          Button(tr("停用")) { edit("disable") }
          Button(tr("置顶")) { edit("first") }
          Button(tr("置底")) { edit("last") }
          Menu(tr("选择分类")) {
            Button(tr("默认")) { edit("category") }
            ForEach(discoveryDomains(order: [], dimension: "all", media: "all"), id: \.self) { id in
              Button(tr(appleCategoryOptions.first { $0.id == id }?.label ?? id)) { edit("category", id) }
            }
          }
          Button(tr("卸载"), role: .destructive) { removing = true }.disabled(removable.isEmpty)
        }.disabled(selected.isEmpty)
      }
    } else {
      HStack {
        if !favoritesOnly {
          ParkFilterPill(label: tr("批量操作"), selected: false, icon: "checkmark.circle") { selecting = true }
            .disabled(visibleRows.isEmpty)
          ParkFilterPill(label: tr("检查更新"), selected: false, icon: "arrow.clockwise") { Task { await checkUpdates() } }
        }
      }
    }
    if let notice { Text(tr(notice)).font(.caption) }
    if !updates.isEmpty && !selecting {
      Button(tr("更新全部") + " (\(updates.count))") { applyingUpdates = true }
    }
  }

  @ViewBuilder private var updateList: some View {
    ForEach(updates) { item in
      Button { pendingUpdate = item } label: {
        VStack(alignment: .leading) {
          Text(item.name + " · " + item.version)
          Text(tr(item.thirdParty ? "第三方站点" : "官方站点仓库") + " · " + item.host).font(.caption)
        }
      }
    }
  }

  var body: some View {
    VStack(alignment: .leading) {
      ParkPageHeader(title: tr("站点管理"), tr: tr, back: back) {
        if measuring {
          Button(tr("取消探测")) { measuring = false }
          ProgressView()
        } else if !selecting {
          Button { adding = true } label: {
            Image(systemName: "plus").frame(width: 44, height: 44)
          }.accessibilityLabel(tr("添加站点"))
          Menu {
            Button { measuring = true } label: { Label(tr("测速并自动排序"), systemImage: "speedometer") }
              .disabled(rows.isEmpty)
            if displayOrder.measured { Button(tr("恢复原显示顺序")) { displayOrder.clear() } }
            Button(tr("恢复站点默认顺序")) { confirm = true }
          } label: { ParkMoreIcon() }.accessibilityLabel(tr("更多")).accessibilityIdentifier("sites-tools")
        }
      }
      orderControls
      actions.disabled(measuring).padding(.horizontal)
      if failed { Button(tr("重试")) { Task { await update {} } }.padding(.horizontal) }
      let presented = visibleRows
      ParkList {
        if !selecting && !favoritesOnly {
          Toggle(tr("自动检查"), isOn: Binding(get: { autoCheck }, set: { value in
            Task { await update {
              try await session.setPrivacyPreference("autoSourceUpdates", enabled: value)
              autoCheck = value
            } }
          }))
          .disabled(measuring)
          if !updates.isEmpty { Section(header: Text(tr("确认前请核对插件来源和版本。"))) { updateList } }
          if !repository.isEmpty {
            Section(header: Text(tr("添加站点"))) {
              if !linkKeys.isEmpty, let url = repository.first?.repositoryUrl {
                Text(linkKeys.joined(separator: " · ")).font(.caption)
                Button(tr("关联已安装站点并检查更新")) {
                  Task {
                    await update {
                      try await session.linkSites(library, address: url, keys: linkKeys)
                      repository = []
                    }
                    if !failed { await checkUpdates() }
                  }
                }
              }
              ForEach(repository) { site in
                Button(site.name + " " + (site.version ?? "")) {
                  Task { await update { review = try await session.previewSite(library, site: site) } }
                }
              }
              Button(tr("取消")) { repository = [] }
            }
          }
        }
        if presented.isEmpty && !busy {
          ParkEmptyState(icon: favoritesOnly ? "star" : "magnifyingglass", title: tr("没有符合条件的站点"))
        }
        ForEach(Array(presented.enumerated()), id: \.element.id) { index, row in
        if selecting {
          Toggle(row.name, isOn: Binding(get: { selected.contains(row.id) }, set: { value in
            if value { selected.insert(row.id) } else { selected.remove(row.id) }
          }))
        } else {
        HStack(spacing: 6) {
          ParkSiteAvatar(name: row.name, brandColor: row.brand, size: 30, circular: true)
          VStack(alignment: .leading, spacing: 4) {
            Text(row.name).font(.body.weight(.medium)).lineLimit(2)
              .accessibilityIdentifier("order-row:" + row.id)
            if let elapsed = displayOrder.elapsed[row.id] {
              Text("\(Int((elapsed * 1000).rounded())) ms").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            if !row.enabled { Text(tr("未启用")).font(.caption).foregroundStyle(.secondary) }
          }
          Spacer(minLength: 0)
          Button { editingSite = row } label: { Image(systemName: "gearshape").frame(width: 44, height: 44) }
            .accessibilityLabel(Text(tr("站点设置") + " " + row.name))
            .accessibilityIdentifier("managed-options:" + row.id)
          if favoritesOnly {
            Button {
              Task { await update {
                favoriteKeys = try await session.setFavoriteSite(row.id, selected: false)
                NotificationCenter.default.post(name: .parkFavoriteSitesChanged, object: nil)
              } }
            } label: {
              Image(systemName: "star.fill").foregroundColor(.accentColor).frame(width: 44, height: 44)
            }.accessibilityLabel(tr("移出常用站点") + " " + row.name)
          } else {
            Toggle(tr("启用"), isOn: Binding(get: { row.enabled }, set: { enabled in
              Task { await update {
                try await session.setSiteEnabled(library, key: row.id, enabled: enabled)
                displayOrder.clear()
                NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
              } }
            })).labelsHidden().accessibilityLabel(tr("启用") + " " + row.name)
              .accessibilityIdentifier("site-enabled:" + row.id)
          }
          #if os(macOS)
          Menu {
            Button(tr("上移")) { move(IndexSet(integer: index), to: index-1, in: presented) }.disabled(index == 0)
            Button(tr("下移")) { move(IndexSet(integer: index), to: index+2, in: presented) }.disabled(index+1 == presented.count)
          } label: { Image(systemName: "line.3.horizontal") }
          #endif
        }.buttonStyle(.borderless).disabled(measuring)
        }
        }
        .onMove { offsets, target in move(offsets, to: target, in: presented) }
        .moveDisabled(measuring || busy || selecting)
      }
      #if os(iOS)
      .environment(\.editMode, .constant(selecting || measuring ? .inactive : .active))
      #endif
      .overlay { if busy { ProgressView().padding().background(.regularMaterial, in: Circle()) } }
    }.disabled(busy)
    .parkSheet(item: $editingSite) { site in
      SiteSettingsPage(session: session, library: library, managed: site, locale: locale, tr: tr) {
        updates.removeAll { $0.id == site.id }
        Task { await update {} }
      }.id(site.id)
    }
    .parkSheet(isPresented: $categories) {
      CategoryOrderView(session: session, tr: tr) { categories = false }
    }
    .task {
      favoritesOnly = startInFavorites
      await update {}
      if let settings = try? await session.privacySettings() {
        favoriteKeys = settings.favoriteSites ?? []
        autoCheck = settings.autoSourceUpdates == true
        if autoCheck && !favoritesOnly { await checkUpdates() }
      }
    }
    .alert(tr("添加站点"), isPresented: $adding) {
      TextField("HTTPS URL", text: $address)
      Button(tr("取消"), role: .cancel) {}
      Button(tr("预览")) {
        let url = address.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { await update {
          repository = try await session.repositorySites(library, address: url)
          if repository.isEmpty { throw CocoaError(.fileReadCorruptFile) }
        } }
      }
    }
    .alert(tr("安装"), isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } }),
           presenting: review) { item in
      Button(tr("取消"), role: .cancel) {}
      Button(tr("安装")) {
        Task { await update {
          try await session.installSite(library, review: item)
          repository = []
          changed()
        } }
      }
    } message: { item in
      Text(([item.name + " " + item.version, item.id, item.host] + item.domains).joined(separator: "\n"))
    }
    .alert(tr("卸载所选第三方站点？"), isPresented: $removing) {
      Button(tr("取消"), role: .cancel) {}
      Button(tr("卸载"), role: .destructive) { edit("uninstall") }
    } message: { Text(removable.map(\.name).joined(separator: "\n")) }
    .alert(tr("更新全部"), isPresented: $applyingUpdates) {
      Button(tr("取消"), role: .cancel) {}
      Button(tr("更新全部")) { Task { await install(updates) } }
    } message: {
      Text(updates.map { $0.name + " " + $0.version + " · " + $0.host }.joined(separator: "\n") +
           (updates.contains { $0.resetsDomain } ? "\n" + tr("更新会重置自定义域名并清除该站点的登录与私密设置。") : ""))
    }
    .alert(tr("更新"), isPresented: Binding(get: { pendingUpdate != nil }, set: { if !$0 { pendingUpdate = nil } }),
           presenting: pendingUpdate) { item in
      Button(tr("取消"), role: .cancel) {}
      Button(tr("更新")) { Task { await install([item]) } }
    } message: { item in
      Text(item.name + " " + item.version + " · " + item.host +
           (item.resetsDomain ? "\n" + tr("更新会重置自定义域名并清除该站点的登录与私密设置。") : ""))
    }
    .task(id: measuring) {
      guard measuring else { return }
      do { try await displayOrder.measure(session, library: library) }
      catch { if !Task.isCancelled { failed = true } }
      if !Task.isCancelled { measuring = false }
    }
    .alert(tr("恢复站点默认顺序"), isPresented: $confirm) {
      Button(tr("取消"), role: .cancel) {}
      Button(tr("恢复")) { Task { await update {
        try await session.restoreSiteOrder(library)
        displayOrder.clear()
        NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
      } } }
    } message: { Text(tr("将替换当前手动排列的站点顺序，是否继续？")) }
  }

  private func changed() {
    displayOrder.clear()
    NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
    updates.removeAll()
    notice = nil
  }

  private func edit(_ action: String, _ category: String? = nil) {
    let sites = chosen
    Task { await update {
      defer { changed() }
      try await session.editSites(library, sites: sites, action: action, category: category)
      selecting = false
      selected.removeAll()
    } }
  }

  private func checkUpdates() async {
    await update {
      let result = try await session.siteUpdates(library)
      updates = result.0
      notice = result.1 ? "部分站点更新失败" : (updates.isEmpty ? "站点已是最新版本" : nil)
    }
  }

  private func install(_ items: [ProgressSession.SiteUpdate]) async {
    await update {
      notice = nil
      for item in items {
        try Task.checkCancellation()
        do {
          try await session.installUpdate(library, update: item)
          updates.removeAll { $0.id == item.id }
          displayOrder.clear()
          NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
        } catch { notice = "部分站点更新失败" }
      }
    }
  }

  private func move(_ offsets: IndexSet, to target: Int, in presented: [ProgressSession.ManagedSite]) {
    guard !busy && !selecting && !measuring,
          let step = ParkReorder.move(offsets, to: target, keys: presented.map(\.id)) else { return }
    let favorites = favoritesOnly
    Task { await update {
      if favorites {
        favoriteKeys = try await session.moveFavoriteSite(step.key, anchor: step.anchor, after: step.after)
        NotificationCenter.default.post(name: .parkFavoriteSitesChanged, object: nil)
      } else {
        try await session.moveSite(library, key: step.key, anchor: step.anchor, after: step.after)
        displayOrder.clear()
        NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
      }
    } }
  }

  private func update(_ change: () async throws -> Void) async {
    guard !busy else { return }
    busy = true
    defer { busy = false }
    do {
      try await change()
      rows = try await session.managedSites(library)
      failed = false
    } catch {
      if !Task.isCancelled {
        failed = true
        if let current = try? await session.managedSites(library) {
          rows = current
          selected.formIntersection(current.map(\.id))
        }
      }
    }
  }
}

@MainActor private struct CategoryOrderView: View {
  let session: ProgressSession
  let tr: (String) -> String
  let close: () -> Void
  @State private var rows: [String] = []
  @State private var confirm = false
  @State private var failed = false
  @State private var saving = false
  @State private var retry = 0

  var body: some View {
    VStack(alignment: .leading) {
      ParkPageHeader(title: tr("分类顺序"), tr: tr, back: close) {
        Button(tr("恢复默认顺序")) { confirm = true }.font(.subheadline)
      }
      if failed { Button(tr("重试")) { retry += 1 } }
      ParkList {
        ForEach(Array(rows.enumerated()), id: \.element) { index, id in
        let label = tr(appleCategoryOptions.first { $0.id == id }?.label ?? id)
        HStack {
          Text(label)
          Spacer()
          #if os(macOS)
          Button { move(index, -1) } label: { Image(systemName: "arrow.up") }
            .accessibilityLabel(Text(tr("上移") + " " + label)).disabled(index == 0)
          Button { move(index, 1) } label: { Image(systemName: "arrow.down") }
            .accessibilityLabel(Text(tr("下移") + " " + label)).disabled(index + 1 == rows.count)
          #endif
        }.buttonStyle(.borderless)
        }.onMove { offsets, target in
          var updated = rows
          updated.move(fromOffsets: offsets, toOffset: target)
          if rows != updated { save(updated) }
        }
      }
      #if os(iOS)
      .environment(\.editMode, .constant(.active))
      #endif
    }
    .disabled(saving).interactiveDismissDisabled(saving)
    .task(id: retry) {
      do {
        let prefs = try await session.privacySettings()
        rows = discoveryDomains(order: prefs.domainOrder ?? [], dimension: "all", media: "all")
        failed = false
      } catch { if !Task.isCancelled { failed = true } }
    }
    .alert(tr("恢复默认顺序"), isPresented: $confirm) {
      Button(tr("取消"), role: .cancel) {}
      Button(tr("恢复")) { save(discoveryDomains(order: [], dimension: "all", media: "all")) }
    } message: { Text(tr("将替换当前手动排列的分类顺序，是否继续？")) }
  }

  private func move(_ index: Int, _ offset: Int) {
    guard rows.indices.contains(index + offset) else { return }
    var updated = rows
    updated.swapAt(index, index + offset)
    save(updated)
  }

  private func save(_ order: [String]) {
    guard !saving else { return }
    saving = true
    Task {
      defer { saving = false }
      do {
        let json = String(decoding: try JSONEncoder().encode(order), as: UTF8.self)
        try await session.setPreference("domainOrder", json: json)
        rows = order
        NotificationCenter.default.post(name: .parkSiteOrderChanged, object: nil)
        failed = false
      } catch { failed = true }
    }
  }
}

enum SourceResultsMerge {
  static func page<Item, ID: Hashable>(_ current: [Item], _ incoming: [Item], replace: Bool, id: (Item) -> ID) -> [Item] {
    let base = replace ? [] : current
    var seen = Set(base.map(id))
    return base + incoming.filter { seen.insert(id($0)).inserted }
  }
}

@MainActor struct SourceResults: View {
  @Environment(\.dataSavingMode) private var savingMode
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  var startingTag: DetailSearchTag? = nil
  var startingLink: URL? = nil
  var referenceDomain: String? = nil
  var startInSearch = false
  let close: () -> Void
  @State private var filterSearch = false
  @State private var input = ""
  @State private var keyword = ""
  @State private var works: [SiteWork] = []
  @State private var statuses: [String: WorkCardStatus] = [:]
  @State private var replacingResults = false
  @State private var voiceForm = "all"
  @State private var voiceLanguage = "all"
  @State private var selected: SiteWork?
  @State private var randomTarget: String?
  @State private var randomRequest: UUID?
  @State private var randomError: String?
  @StateObject private var randomPrompt = SitePrompt()
  @State private var page = 1
  @State private var cursor: String?
  @State private var next = false
  @State private var emptyPages = 0
  @State private var paused = false
  @State private var loading = true
  @State private var catalog: SiteBrowseOptions?
  @State private var chosenFeed: String?
  @State private var filters: [String: [String: PluginOptionValue]] = [:]
  @State private var limits: [String: [String: [String: String]]] = [:]
  @State private var dateRanges: [String: ClosedRange<Date>] = [:]
  @State private var remembered: Set<String> = []
  @State private var showFilters = false
  @State private var preparingFilters = false
  @State private var settingsChanged = false
  @State private var showLogin = false
  @State private var albumScope: Data?
  @State private var showShorts = false
  @State private var shortStart: String?
  @StateObject private var translationPage = TranslationPage()
  @State private var problem: String?
  @State private var attempt = 0
  @State private var delivered: Int?
  @StateObject private var prompt = SitePrompt()
  @StateObject private var filterPrompt = SitePrompt()

  private var feed: String? { chosenFeed ?? site.entryFeed?.key }
  private var searchOnly: Bool {
    startInSearch || (savingMode.searchOnlySources && startingLink == nil && referenceDomain == nil)
  }
  private var awaitingSearch: Bool { searchOnly && (site.search != true || keyword.isEmpty && !filterSearch) }
  private var searching: Bool { searchOnly || !keyword.isEmpty || filterSearch || startingLink != nil }
  private var scope: String { !searching ? "feed:" + (feed ?? "") : "search" }
  private var commonRules: [String: SiteCommonRule] {
    if searching { return catalog?.searchCommonFilters ?? [:] }
    return catalog?.feeds.first { $0.key == feed }?.commonFilters ?? [:]
  }
  private var sharedDimensions: Set<String> {
    guard !searching, let catalog, catalog.feeds.count > 1 else { return [] }
    return Set(commonRules.keys.filter { dimension in
      catalog.feeds.allSatisfy { $0.commonFilters?[dimension] == commonRules[dimension] }
    })
  }
  private var definitions: [PluginOption] {
    if searching { return catalog?.searchFilters ?? [] }
    return catalog?.feeds.first { $0.key == feed }?.options ?? []
  }

  @Environment(\.colorScheme) private var scheme
  @State private var searchFocused = false
  @State private var searchComposing = false
  @StateObject private var searchInput = ParkSearchInputActions()
  @State private var suggestedInput: String?
  @State private var suggestions: [SiteQuerySuggestion] = []
  @State private var suggestionsFor = ""
  private var suggestionWord: String {
    guard site.searchSuggestions, searchFocused, !searchComposing, !incognito, referenceDomain == nil,
          input.last?.isWhitespace != true else { return "" }
    return input.trimmingCharacters(in: .whitespacesAndNewlines)
  }
  @State private var searchPresented = false
  @State private var videoGrid = false

  private var supportsVideoFeed: Bool {
    referenceDomain == nil && site.mediaType == "video" && site.detail &&
      ParkAspect.defaultAspect(mediaType: site.mediaType, category: site.category) == ParkAspect.landscape
  }
  private var canSearch: Bool {
    startingLink == nil && (site.search == true || referenceDomain != nil && site.metadataSearch)
  }
  private var showsSearch: Bool {
    canSearch && (searchPresented || searchOnly || !keyword.isEmpty || filterSearch || feed == nil)
  }
  private var canRefresh: Bool {
    !loading && !awaitingSearch && (!keyword.isEmpty || filterSearch || startingLink != nil || feed != nil)
  }

  private var headerBar: some View {
    ParkSiteBar(site: site, tr: tr, back: close) {
      if canSearch && !showsSearch {
        Button {
          searchPresented = true
        } label: {
          Image(systemName: "magnifyingglass").frame(width: 44, height: 44).contentShape(Rectangle())
        }.accessibilityLabel(tr("搜索")).accessibilityIdentifier("site-search-toggle")
      }
      Button { refreshResults() } label: {
        Image(systemName: "arrow.clockwise").frame(width: 44, height: 44).contentShape(Rectangle())
      }.accessibilityLabel(tr("刷新")).accessibilityIdentifier("site-results-refresh").disabled(!canRefresh)
      Menu {
        TranslationControls(page: translationPage, tr: tr).labelStyle(.titleAndIcon)
        if supportsVideoFeed {
          Button { videoGrid.toggle() } label: {
            Label(tr(videoGrid ? "列表" : "网格"), systemImage: videoGrid ? "rectangle.grid.1x2" : "square.grid.2x2")
          }.accessibilityIdentifier("site-layout")
        }
        if catalog?.hasSettings == true {
          Button { showLogin = true } label: { Label(tr("站点设置"), systemImage: "gearshape") }
        }
        if site.album, catalog != nil, startingLink == nil, !awaitingSearch, searching || feed != nil {
          Button { openAlbum() } label: { Label(tr("相册"), systemImage: "photo.on.rectangle") }
        }
        if site.category == "shortvideo", site.nativeVideo, catalog != nil, !awaitingSearch {
          Button { shortStart = nil; showShorts = true } label: { Label(tr("短视频模式"), systemImage: "play.rectangle") }
            .accessibilityIdentifier("short-range")
        }
      } label: { ParkMoreIcon() }.accessibilityLabel(tr("更多")).accessibilityIdentifier("site-options")
    }
  }

  private var searchBar: some View {
    HStack(spacing: 8) {
      HStack(spacing: 0) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary).padding(.horizontal, 12)
        ParkSearchInput(title: tr("搜索"), identifier: "site-keyword", text: $input,
                        focused: $searchFocused, composing: $searchComposing, actions: searchInput, submit: { submit() })
        if !input.isEmpty || searchComposing {
          Button { replaceSearchInput(""); searchFocused = true } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 44, height: 44)
          }.accessibilityLabel(tr("清空"))
        }
        Button {
          searchInput.finishComposition?()
          submit()
        } label: {
          Image(systemName: "arrow.right.circle.fill").font(.title2).frame(width: 44, height: 44)
        }.disabled(!searchComposing && input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && keyword.isEmpty)
          .accessibilityLabel(tr("搜索")).accessibilityIdentifier("site-submit")
      }.frame(minHeight: 46)
        .background(ParkPalette.surfaceLow(scheme), in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(ParkPalette.outlineVariant(scheme)))
      if !searchOnly && feed != nil {
        Button(tr("取消")) {
          replaceSearchInput("")
          searchFocused = false
          searchPresented = false
          if !keyword.isEmpty || filterSearch { submit() }
        }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
      }
    }.padding(.horizontal, ParkGap.page).padding(.bottom, 6)
      .onAppear { if searchPresented { searchFocused = true } }
  }

  private var suggestionRows: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(suggestions.prefix(5), id: \.keyword) { item in
        HStack {
          Button {
            replaceSearchInput(item.keyword, fromSuggestion: true)
            submit()
          } label: {
            Text(item.label).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
              .contentShape(Rectangle())
          }
          if item.appendable {
            Button {
              replaceSearchInput(item.keyword + " ", fromSuggestion: true)
              searchFocused = true
            } label: {
              Image(systemName: "arrow.up.left").frame(width: 44, height: 44)
            }.accessibilityLabel(tr("补全并继续输入") + " · " + item.label)
          }
        }
      }
    }.buttonStyle(.plain).padding(.horizontal, ParkGap.page)
  }

  private func loadSuggestions(_ word: String) async {
    suggestions = []
    suggestionsFor = ""
    guard !word.isEmpty else { return }
    do {
      try await Task.sleep(nanoseconds: 300_000_000)
      guard !Task.isCancelled, word == suggestionWord else { return }
      let rows = try await session.querySuggestions(library, site: site, keyword: word, locale: locale)
      guard !Task.isCancelled, word == suggestionWord else { return }
      suggestions = rows
      suggestionsFor = word
    } catch {}
  }

  private var controlsBar: some View {
    HStack(spacing: 4) {
      if !searching, let catalog, !catalog.feeds.isEmpty {
        ScrollViewReader { proxy in
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
              ForEach(catalog.feeds) { channel in
                ParkFilterPill(label: catalog.localized(channel.label ?? channel.key), selected: channel.key == feed) {
                  guard channel.key != feed else { return }
                  chosenFeed = channel.key
                  restartResults()
                }.id(channel.key).accessibilityIdentifier("site-feed:" + channel.key)
              }
            }
          }.onChange(of: feed) { key in if let key { proxy.scrollTo(key) } }
        }
      } else if searching && (!keyword.isEmpty || filterSearch) {
        Text(keyword.isEmpty ? tr("搜索") : keyword).font(.subheadline.bold()).lineLimit(1)
        Spacer(minLength: 0)
      } else { Spacer(minLength: 0) }
      if startingLink == nil && (!searchOnly || site.search == true) && (searching || feed != nil) {
        Button {
          searchFocused = false
          if filters[scope] == nil {
            preparingFilters = true
            attempt += 1
          } else { showFilters = true }
        } label: {
          Label(tr("筛选"), systemImage: "slider.horizontal.3")
            .font(.subheadline.weight(.semibold)).fixedSize().padding(.horizontal, 10).frame(minHeight: 44)
        }.buttonStyle(.plain).accessibilityIdentifier("site-filters")
          .disabled(catalog == nil || (loading && filters[scope] == nil))
      }
      if !searchOnly && site.random && startingTag == nil && startingLink == nil {
        Button {
          randomError = nil
          randomRequest = randomRequest == nil ? UUID() : nil
        } label: {
          Image(systemName: randomRequest == nil ? "shuffle" : "xmark.circle").frame(width: 44, height: 44)
        }.accessibilityLabel(tr(randomRequest == nil ? "随机一部" : "取消")).buttonStyle(.plain)
        .task(id: randomRequest) {
          guard randomRequest != nil else { return }
          do {
            let reference = try await randomPrompt.perform { ticket in
              try await session.randomReference(library, site: site, confirmation: ticket)
            }
            let target = try await randomPrompt.perform { ticket in
              try await session.resolveWorkReference(library, site: site, reference: reference, confirmation: ticket)
            }
            try Task.checkCancellation()
            randomRequest = nil
            randomTarget = target
          } catch {
            if !Task.isCancelled { randomError = siteMessage(error); randomRequest = nil }
          }
        }.siteConfirmation(randomPrompt, tr: tr)
      }
    }.padding(.leading, ParkGap.page).padding(.trailing, 6).padding(.bottom, 6)
  }

  private var resultsList: some View {
    let filterVoice = site.mediaType == "voice" && referenceDomain == nil && !awaitingSearch && (searching || feed != nil)
    let visible = filterVoice ? works.filter { $0.matchesVoiceFilters(form: voiceForm, language: voiceLanguage) } : works
    return ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: ParkGap.l) {
          Color.clear.frame(height: 0).id("site-top").padding(.bottom, -ParkGap.l)
          if filterVoice { voiceFilters }
          if supportsVideoFeed && !videoGrid {
            ForEach(visible) { item in
              ParkSiteVideoRow(session: session, library: library, site: site, work: item,
                               locale: locale, tr: tr, translation: translationPage,
                               status: statuses[item.id], open: { proxy.scrollTo("site-top", anchor: .top) },
                               select: { selected = item }, blocked: { works.removeAll { $0.id == item.id } })
            }
          } else {
            otherResults(visible)
          }
          resultFooter(isEmpty: visible.isEmpty, count: visible.count)
            .frame(maxWidth: .infinity, minHeight: 44)
        }.padding(.horizontal, ParkGap.page).padding(.bottom, ParkGap.l)
      }
      .onChange(of: scope) { _ in proxy.scrollTo("site-top", anchor: .top) }
      .onChange(of: keyword) { _ in proxy.scrollTo("site-top", anchor: .top) }
      .onChange(of: videoGrid) { _ in proxy.scrollTo("site-top", anchor: .top) }
    }
  }

  private var voiceFilters: some View {
    VStack(alignment: .leading) {
        Picker(tr("媒体类型"), selection: $voiceForm) {
          ForEach(["all", "audioOnly", "videoOnly", "mixed", "unknown"], id: \.self) { key in
            Text(tr(["audioOnly": "纯音频", "videoOnly": "带视频", "mixed": "音画混合", "unknown": "未标注"][key] ?? "全部")).tag(key)
          }
        }.pickerStyle(.menu)
        Picker(tr("语言"), selection: $voiceLanguage) {
          ForEach(["all", "chineseSpoken", "chineseSubtitled", "foreignOriginal", "unknown"], id: \.self) { key in
            Text(tr(["chineseSpoken": "中文配音", "chineseSubtitled": "中文字幕", "foreignOriginal": "外语原版", "unknown": "未标注"][key] ?? "全部")).tag(key)
          }
        }.pickerStyle(.menu)
    }
  }

  @ViewBuilder private func otherResults(_ visible: [SiteWork]) -> some View {
      if referenceDomain != nil || site.browseLayout == "list" || site.mediaType == "novel" || site.mediaType == "article" {
        ForEach(visible) { item in
          ParkWorkRow(session: session, library: library, site: site, work: item, locale: locale, tr: tr,
            translationPage: translationPage,
            status: statuses[item.id],
            onOpen: { selected = item },
            onBlocked: { works.removeAll { $0.id == item.id } })
        }
      } else {
        let aspect = ParkAspect.batchAspect(for: visible, mediaType: site.mediaType, category: site.category)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: site.category == "shortvideo" ? 108 : 148), spacing: 12)], spacing: 16) {
          ForEach(visible) { item in
            ParkWorkCard(session: session, library: library, site: site, work: item, aspect: aspect,
              locale: locale, tr: tr, translationPage: translationPage,
              status: statuses[item.id],
              isLive: site.category == "live",
              onOpen: { selected = item },
              onBlocked: { works.removeAll { $0.id == item.id } })
          }
        }
      }
  }

  @ViewBuilder private func resultFooter(isEmpty: Bool, count: Int) -> some View {
      if let problem {
        Text(tr(problem))
        if problem == "这个站点需要登录后才能浏览" { Button(tr("去登录")) { showLogin = true } }
        Button(tr("重试")) { attempt += 1 }
      } else if loading {
        ProgressView()
      } else if awaitingSearch {
        Text(tr(site.search == true ? "站点页不自动加载作品，输入关键词后搜索" : "此站点不支持搜索"))
      } else if next {
        ParkAutoLoadFooter(hasNext: true, loading: loading, paused: paused, error: nil, totalLoaded: count, tr: tr) {
          loading = true
          paused = false
          emptyPages = 0
          page += 1
          attempt += 1
        }
      } else if isEmpty {
        Text(tr("暂无内容")).foregroundStyle(.secondary)
      }
  }

  var body: some View {
    Group {
      if let target = selected?.id ?? randomTarget {
        if referenceDomain != nil {
          ReferenceDetailPage(session: session, library: library, site: site, id: target, locale:locale, incognito:incognito, domain:referenceDomain, tr: tr) {
            selected = nil; randomTarget = nil
          }.id(target)
        } else { SiteDetails(
          session: session, library: library, site: site, workId: target,
          preview: selected?.listingPreview(for: site.key), locale: locale, incognito: incognito, tr: tr
        ) { selected = nil; randomTarget = nil }.id(target) }
      } else {
        VStack(alignment: .leading, spacing: 0) {
          headerBar
          if showsSearch {
            searchBar.task(id: suggestionWord) { await loadSuggestions(suggestionWord) }
            if !suggestionWord.isEmpty, suggestionsFor == suggestionWord { suggestionRows }
          }
          controlsBar
          if let randomError { Text(tr(randomError)).font(.caption).padding(.horizontal) }
          resultsList
        }.foregroundColor(ParkPalette.onSurface(scheme))
         .background(ParkPalette.surface(scheme).ignoresSafeArea())
      }
    }
    .onChange(of:scope){_ in voiceForm="all";voiceLanguage="all"}
    .task(id: attempt) { [attempt] in
      if delivered == attempt { return }
      loading = true
      problem = nil
      do {
        var requestKeyword = keyword
        var requestFilterSearch = filterSearch
        var requestValues = filters[scope] ?? SiteBrowseOptions.defaults(definitions)
        if catalog == nil {
          let options = try await session.browseOptions(library, site: site.key, locale: locale)
          try Task.checkCancellation()
          catalog = options
          if let startingTag {
            requestKeyword = startingTag.keyword
            requestFilterSearch = !startingTag.filters.isEmpty
            requestValues = SiteBrowseOptions.defaults(options.searchFilters).merging(startingTag.filters) { _, value in value }
            replaceSearchInput(requestKeyword)
            keyword = requestKeyword
            filterSearch = requestFilterSearch
            filters["search"] = requestValues
          }
        }
        // A stored dynamic preset may itself need a site request. Wait for explicit search first.
        if searchOnly && site.search != true ||
            !preparingFilters && requestKeyword.isEmpty && !requestFilterSearch && startingLink == nil && (searchOnly || feed == nil) {
          loading = false
          delivered = attempt
          return
        }
        let requestedScope = scope
        if startingLink == nil, filters[requestedScope] == nil, searching || feed != nil {
          let savedFeed = searching ? nil : feed
          let preset = incognito ? nil : try await session.filterPreset(source: site.key, feed: savedFeed)
          try Task.checkCancellation()
          guard self.attempt == attempt, scope == requestedScope else { return }
          if let preset {
            requestValues = try await preset.restored(source: site.key, feed: savedFeed, keyword: requestKeyword,
                                                      definitions: definitions) { query in
              try await prompt.perform { ticket in
                try await session.filterChoices(library, query: query, confirmation: ticket)
              }
            }
            try Task.checkCancellation()
            guard self.attempt == attempt, scope == requestedScope else { return }
            limits[requestedScope] = preset.boundaries(commonRules)
            dateRanges[requestedScope] = preset.dates
            remembered.insert(requestedScope)
          } else {
            requestValues = SiteBrowseOptions.defaults(definitions)
          }
          filters[requestedScope] = requestValues
        }
        if preparingFilters {
          preparingFilters = false
          showFilters = true
          loading = false
          delivered = attempt
          return
        }
        let result = try await prompt.perform { ticket in
          try await session.sitePage(
            library, site: site, keyword: requestKeyword, page: page, cursor: cursor, feedKey: feed,
            values: requestValues, filterSearch: requestFilterSearch, link: startingLink, referenceDomain: referenceDomain,
            common: try SiteCommonRule.validated(limits[scope] ?? [:], rules: commonRules), confirmation: ticket)
        }
        try Task.checkCancellation()
        guard self.attempt == attempt, scope == requestedScope else { return }
        let matching = SiteWork.withinDays(result.items, dateRanges[requestedScope])
        let before = works.count
        // Keep the previous successful page visible when a manual refresh returns
        // an empty page. A later non-empty response replaces it atomically.
        if !(replacingResults && matching.isEmpty) {
          works = SourceResultsMerge.page(works, matching, replace: replacingResults, id: \.id)
        }
        if works.count == before {
          emptyPages = replacingResults ? 1 : emptyPages + 1
        } else {
          emptyPages = 0
          paused = false
        }
        if !incognito {
          statuses = (try? await session.workCardStatuses(source: site.key, works: works.map(\.id), includeHistory: true)) ?? [:]
        }
        replacingResults = false
        cursor = result.cursor
        next = result.hasNext
        if next && emptyPages >= 4 { paused = true }
        delivered = attempt
      } catch { if !Task.isCancelled && self.attempt == attempt { problem = siteMessage(error) } }
      if !Task.isCancelled && self.attempt == attempt { loading = false }
    }.siteConfirmation(prompt, tr: tr)
    .parkSheet(isPresented: $showShorts) {
      ShortVideoSequence(session: session, library: library, site: site, initialID: shortStart,
        incognito: incognito, tr: tr, close: { showShorts = false }) { page, cursor, reveal, ticket in
          try await session.sitePage(library, site: site, keyword: keyword, page: page, cursor: cursor, feedKey: feed,
            values: filters[scope] ?? SiteBrowseOptions.defaults(definitions), filterSearch: filterSearch,
            link: startingLink, referenceDomain: referenceDomain,
            common: try SiteCommonRule.validated(limits[scope] ?? [:], rules: commonRules),
            confirmation: ticket, revealBlocked: reveal)
        }
    }
    .parkSheet(isPresented: $showFilters) {
      if let catalog {
        let target = scope
        let targetFeed = searching ? nil : feed
        PluginFilterForm(localize: catalog.localized, definitions: definitions,
                         values: filters[scope] ?? SiteBrowseOptions.defaults(definitions), tr: tr,
                         query: { option, values in
                           SiteFilterQuery(source: site.key, feed: !searching ? feed : nil,
                                           keyword: keyword, option: option, values: values, definitions: definitions)
                         }, load: { query in
                           try await filterPrompt.perform { ticket in
                             try await session.filterChoices(library, query: query, confirmation: ticket)
                           }
                         }, commonRules: commonRules, sharedDimensions: sharedDimensions,
                         limits: limits[target] ?? [:], allowsDates: true, dates: dateRanges[target],
                         remember: incognito ? nil : remembered.contains(target)) { values, boundaries, dates, remember in
          guard target == scope else { throw CancellationError() }
          if let remember, !incognito {
            let safe = Set(definitions.filter { $0.secret != true && $0.type != "password" }.map(\.key))
            let selected = values.filter { safe.contains($0.key) }
            let common = try SiteCommonRule.validated(boundaries, rules: commonRules)
            let usePreset = remember && (selected != SiteBrowseOptions.defaults(definitions).filter { safe.contains($0.key) }
                                         || !common.isEmpty || dates != nil)
            if usePreset || remembered.contains(target) {
              let preset = SiteFilterPreset(filters: selected, common: common, dates: dates)
              try await session.saveFilterPreset(source: site.key, feed: targetFeed, value: usePreset ? preset : nil)
            }
            if usePreset { remembered.insert(target) } else { remembered.remove(target) }
          }
          guard target == scope else { throw CancellationError() }
          filters[target] = values
          limits[target] = boundaries
          dateRanges[target] = dates
          if searchOnly { filterSearch = true }
          restartResults()
        }.siteConfirmation(filterPrompt, tr: tr)
      }
    }
    .parkSheet(isPresented: $showLogin, onDismiss: {
      if settingsChanged {
        settingsChanged = false
        filters = [:]
        limits = [:]
        dateRanges = [:]
        remembered = []
        restartResults()
      }
    }) {
      SiteSettingsPage(session: session, library: library, site: site, locale: locale, tr: tr,
                       changed: { settingsChanged = true }, signedIn: { showLogin = false })
    }
    .parkSheet(isPresented: Binding(get: { albumScope != nil }, set: { if !$0 { albumScope = nil } })) {
      if let albumScope {
        SiteAlbumPage(session: session, library: library, site: site, scope: albumScope, locale: locale,
                      incognito: incognito, tr: tr, close: { self.albumScope = nil })
      }
    }
  }

  private func openAlbum() {
    let values = filters[scope] ?? SiteBrowseOptions.defaults(definitions)
    do {
      let options = try JSONSerialization.jsonObject(with: JSONEncoder().encode(values))
      let input: [String:Any]
      if searching { input = ["search":["keyword":keyword,"filters":options] as [String:Any]] }
      else if let feed { input = ["feed":feed,"options":options] }
      else { return }
      albumScope = try JSONSerialization.data(withJSONObject: input)
    } catch { problem = siteMessage(error) }
  }

  private func replaceSearchInput(_ text: String, fromSuggestion: Bool = false) {
    searchInput.replaceText?(text)
    searchComposing = false
    input = text
    suggestedInput = fromSuggestion ? text : nil
  }

  private func submit() {
    guard !searchComposing else { return }
    searchFocused = false
    let next = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if searchOnly && next.isEmpty { return }
    if suggestedInput != input, next != keyword, let catalog, var values = filters["search"] {
      let dependent = Set(catalog.searchFilters.filter { $0.keywordDependent == true }.map(\.key))
      SiteBrowseOptions.reset(dependent, in: catalog.searchFilters, values: &values)
      filters["search"] = values
    }
    suggestedInput = nil
    filterSearch = false
    keyword = next
    restartResults()
  }

  private func restartResults() {
    works = []
    replacingResults = false
    requestFirstPage()
  }

  private func refreshResults() {
    // Keep the last successful page visible until the replacement succeeds.
    replacingResults = true
    requestFirstPage()
  }

  private func requestFirstPage() {
    preparingFilters = false
    cursor = nil
    next = false
    emptyPages = 0
    paused = false
    page = 1
    loading = true
    attempt += 1
  }
}

@MainActor struct StoredSiteDetails: View {
  let session: ProgressSession
  let source: String
  let workId: String
  let title: String
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  let back: () -> Void
  @State private var site: InstalledSite?
  @State private var failed = false
  @State private var retry = 0

  var body: some View {
    Group {
      if let site, let library = InstalledSources.library {
        SiteDetails(
          session: session, library: library, site: site, workId: workId, preview: nil,
          locale: locale, incognito: incognito, tr: tr, close: back)
      } else {
        VStack {
          ParkBackButton(tr: tr, action: back)
          Text(title).font(.headline)
          if failed { Button(tr("站点加载失败，请重试")) { retry += 1 } } else { ProgressView() }
        }
      }
    }.task(id: retry) {
      if site != nil { return }
      failed = false
      do {
        guard let library = InstalledSources.library,
          let found = try await session.sites(library).first(where: {
            $0.key == source && $0.detail
          })
        else { throw SiteReadError.malformed }
        site = found
      } catch { if !Task.isCancelled { failed = true } }
    }
  }
}

private struct DetailSection<Content: View>: View {
  let title: String
  @Binding var expanded: Bool
  @ViewBuilder let content: () -> Content
  var body: some View {
    #if os(macOS)
    VStack(alignment: .leading, spacing: 8) {
      Button {
        expanded.toggle()
      } label: {
        HStack(spacing: 6) {
          Image(systemName: expanded ? "chevron.down" : "chevron.right")
            .font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
          Text(title)
        }.frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(expanded ? .isSelected : [])
      if expanded { content() }
    }
    #else
    DisclosureGroup(title, isExpanded: $expanded, content: content)
    #endif
  }
}

private struct FavoriteFolder: Identifiable, Hashable {
  let id: Int64
  let name: String
}

private struct FavoriteFolderSelection: View {
  let folders: [FavoriteFolder]
  let saving: Bool
  let failed: Bool
  let tr: (String) -> String
  let cancel: () -> Void
  let save: ([Int64]) -> Void
  @State private var selected = Set<Int64>()

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ParkPageHeader(title: tr("收藏到"), tr: tr, back: { cancel() })
      ParkList(folders) { folder in
        Toggle(folder.name, isOn: Binding(get: { selected.contains(folder.id) }, set: { enabled in
          if enabled { selected.insert(folder.id) } else { selected.remove(folder.id) }
        }))
      }
      #if os(macOS)
      .frame(minHeight: 96, idealHeight: CGFloat(min(max(folders.count, 1), 8) * 32 + 16))
      #endif
      if failed { Text(tr("保存失败，请重试")) }
      Button(tr("确定")) { save(selected.sorted()) }.buttonStyle(ParkPrimaryButtonStyle())
    }.padding().disabled(saving).interactiveDismissDisabled(saving)
  }
}

private enum DetailDestination: Hashable, Identifiable {
  case author(String, String)
  case search(DetailSearchTag)
  case editions(String)
  case similar(source: String, id: String, title: String)
  case existing(source: String, id: String, title: String)
  case category([FavoriteFolder])
  var id: Self { self }
}

private struct CombinedTagSelection {
  private(set) var tags: [DetailSearchTag] = []
  var keyword: String { tags.compactMap(\.searchTerm).joined(separator: " ") }
  var query: DetailSearchTag? {
    guard tags.count >= 2, let first = tags.first else { return nil }
    return DetailSearchTag(name: keyword, keyword: keyword, filters: first.filters)
  }

  func contains(_ tag: DetailSearchTag) -> Bool {
    tags.contains { $0.searchTerm == tag.searchTerm }
  }

  func allows(_ tag: DetailSearchTag, maxTerms: Int?, maxLength: Int?) -> Bool {
    guard let term = tag.searchTerm else { return false }
    if contains(tag) { return true }
    if let first = tags.first, first.filters != tag.filters { return false }
    let length = keyword.utf16.count + (tags.isEmpty ? 0 : 1) + term.utf16.count
    return tags.count < (maxTerms ?? Int.max) && length <= (maxLength ?? Int.max)
  }

  mutating func toggle(_ tag: DetailSearchTag, maxTerms: Int?, maxLength: Int?) {
    guard allows(tag, maxTerms: maxTerms, maxLength: maxLength) else { return }
    if contains(tag) { tags.removeAll { $0.searchTerm == tag.searchTerm } }
    else { tags.append(tag) }
  }
}

@MainActor private struct WorkTagList<Row: View>: View {
  let detail: SiteWork
  let searchable: Bool
  let tr: (String) -> String
  let search: (DetailSearchTag) -> Void
  @ViewBuilder let row: (DetailSearchTag) -> Row
  @State private var selecting = false
  @State private var selection = CombinedTagSelection()

  var body: some View {
    let tags = detail.searchTags
    if searchable && Set(tags.compactMap(\.searchTerm)).count >= 2 {
      Button(tr(selecting ? "取消" : "多选标签")) {
        selection = CombinedTagSelection()
        selecting.toggle()
      }
    }
    if selecting {
      Button(tr("搜索（{count}）").replacingOccurrences(of: "{count}", with: String(selection.tags.count))) {
        if let query = selection.query { search(query) }
      }.disabled(selection.query == nil)
    }
    ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
      if !selecting { row(tag) }
      else if tag.searchTerm != nil {
        Button {
          selection.toggle(tag, maxTerms: detail.tagSearchMaxTerms, maxLength: detail.tagSearchMaxLength)
        } label: {
          Label(tag.name, systemImage: selection.contains(tag) ? "checkmark.circle.fill" : "circle")
            .frame(minHeight: 44)
        }
        .disabled(!selection.allows(tag, maxTerms: detail.tagSearchMaxTerms, maxLength: detail.tagSearchMaxLength))
        .accessibilityAddTraits(selection.contains(tag) ? .isSelected : [])
      }
    }
  }
}

@MainActor struct SiteDetails: View {
  @EnvironmentObject private var recorder: BroadcastRecorder
  @Environment(\.blurCovers) private var blurCovers
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let workId: String
  let preview: SiteWork?
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  var startChapter: String? = nil
  var openedDetail: SiteWork? = nil
  var openedEvent: String? = nil
  let close: () -> Void
  @State private var detail: SiteWork?
  @State private var work: LibraryWork?
  @State private var chapter: ChapterKey?
  @State private var novelAnchor: NovelReaderAnchor?
  @State private var previewPage: Int?
  @State private var previewsExpanded = false
  @State private var previewPager = PreviewPager()
  @State private var previewAttempt = 0
  @State private var lastPreviewAttempt = 0
  @StateObject private var translationPage = TranslationPage()
  @Environment(\.autoTranslateContent) private var automaticTranslation
  @Environment(\.privacyObscured) private var translationObscured
  @State private var previewBusy = false
  @State private var previewError: String?
  @State private var resumedChapter: String?
  @State private var progressReady = false
  @State private var progressFailed = false
  @State private var progressAttempt = 0
  @State private var article: [SiteArticleBlock] = []
  @State private var selectedBlock: Int?
  @State private var relatedWork: SiteWork?
  @State private var destination: DetailDestination?
  @State private var dictionary: SearchDictionary?
  @State private var dictionaryRevision = 0
  @State private var tagsExpanded = false
  @State private var playingGame = false
  @State private var browsingGameResources = false
  @State private var browsingVoice = false
  @State private var downloadSheet = false
  @State private var saving = false
  @State private var saveFailed = false
  @State private var favoriteRevision = 0
  @State private var showInteractions = false
  @State private var favoriteReadFailed = false
  @State private var cover: CGImage?
  @State private var imageFailed = false
  @State private var showLogin = false
  @State private var problem: String?
  @State private var attempt = 0
  @State private var imageAttempt = 0
  @StateObject private var prompt = SitePrompt()
  var body: some View {
    content.onReceive(NotificationCenter.default.publisher(for: .parkFavoritesChanged)) { event in
      guard let ids = event.object as? Set<LibraryWorkID>, !ids.isEmpty else { return }
      if work.map({ ids.contains($0.libraryID) }) ?? true { favoriteRevision += 1 }
    }
  }

  @ViewBuilder private var content: some View {
    if let index = selectedBlock, let detail {
      ArticleGallery(session: session, library: library, site: site.key, work: detail,
        blocks: article, selection: index, tr: tr, select: { selectedBlock = $0 })
    } else if browsingVoice, let detail {
      VoiceDirectoryPage(session: session, library: library, site: site.key, work: detail,
        folder: detail.voiceRoot, incognito: incognito, tr: tr, back: { browsingVoice = false })
    } else if browsingGameResources, let work {
      GameResourcePage(session: session, library: library, work: work, tr: tr) { browsingGameResources = false }
    } else if playingGame {
      SiteGame(session: session, library: library, site: site.key, work: workId, tr: tr) {
        playingGame = false
      }
    } else if let chapter, let work {
      if work.media == "novel" {
        NovelReader(
          session: session, key: chapter, work: work, incognito: incognito, locale: locale,
          showBack: true, tr: tr,
          back: { self.chapter = nil }, library: library, changeChapter: { self.chapter = $0 }, navigationAnchor: $novelAnchor
        ).id(chapter)
      } else if work.media == "video" {
        MovieReader(
          key: chapter,
          title: work.chapters.first { $0.id == chapter.chapterId }?.title ?? work.title,
          incognito: incognito,
          showBack: true, tr: tr, back: { self.chapter = nil }, library: library
        ).id(chapter)
      } else {
        PageReader(
          incognito: incognito, tr: tr, session: session, key: chapter, work: work, showBack: true,
          back: { self.chapter = nil; previewPage = nil }, library: library, initialPage: previewPage,
          changeChapter: { next in previewPage = nil; self.chapter = next }
        ).id(chapter)
      }
    } else {
      details
    }
  }

  private func changeFavorite(to favorite: Bool, checkSimilar: Bool, categories: [Int64]? = nil) {
    guard let detail, !saving else { return }
    saving = true
    saveFailed = false
    Task { @MainActor in
      defer { saving = false }
      do {
        if favorite, checkSimilar,
          let match = try await session.similarFavorite(source: site.key, id: detail.id, title: detail.title) {
          destination = .similar(source: match.source, id: match.id, title: match.title)
          return
        }
        if favorite, categories == nil, try await session.favoritePreferences().askCategoryOnFavorite == true {
          let folders = try await session.shelfCategories().map { FavoriteFolder(id: $0.id, name: $0.name) }
          if !folders.isEmpty { destination = .category(folders); return }
        }
        self.work = try await session.openSiteWork(library, site: site, item: detail, incognito: incognito,
          favorite: favorite, categories: categories)
        destination = nil
      } catch { if !Task.isCancelled { saveFailed = true } }
    }
  }

  private func searchDetail(_ tag: DetailSearchTag) {
    destination = .search(tag)
  }

  private func tagRow(_ tag: DetailSearchTag, link: String? = nil, isAuthor: Bool = false) -> some View {
    DetailTagRow(session: session, library: library, site: site, tag: tag, locale: locale,
      localText: dictionary?.translation(name: tag.name, namespace: tag.namespace), tr: tr, translationPage: translationPage,
      isAuthor: isAuthor, canOpen: link != nil || site.search == true) {
        if let link { destination = .author(link, tag.name) } else { searchDetail(tag) }
      }
  }

  @ViewBuilder private func workActions(_ work: LibraryWork, _ detail: SiteWork) -> some View {
    if let first = work.chapters.first {
      let resume = work.chapters.first { $0.id == resumedChapter }
      Button {
        chapter = ChapterKey(source: site.key, workId: work.workId, chapterId: (resume ?? first).id)
      } label: {
        Label(tr(work.media == "video" ? "播放" : resume == nil ? "开始阅读" : "继续阅读"),
              systemImage: work.media == "video" ? "play.fill" : "book.fill")
          .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
          .foregroundColor(ParkPalette.surface(detailScheme))
          .background(ParkPalette.onSurface(detailScheme), in: Capsule())
      }.buttonStyle(.plain).disabled(!progressReady).opacity(progressReady ? 1 : 0.55)
      .accessibilityIdentifier("work-primary-action")
      .task(id: progressAttempt) {
        progressReady = false
        progressFailed = false
        do {
          let saved = try await session.lastReadChapter(source: site.key, work: work.workId)
          try Task.checkCancellation()
          resumedChapter = saved
          progressReady = true
        } catch { if !Task.isCancelled { progressFailed = true } }
      }
      if progressFailed { Button(tr("重试")) { progressAttempt += 1 } }
    }
    ParkFlowLayout(spacing: 8, lineSpacing: 4) {
      ParkFilterPill(label: tr(work.favorite ? "取消应用内收藏" : "应用内收藏"),
                     selected: work.favorite, icon: work.favorite ? "heart.fill" : "heart") {
        changeFavorite(to: !work.favorite, checkSimilar: true)
      }.disabled(saving || favoriteReadFailed)
      if !work.chapters.isEmpty && (work.media == "comic" || work.media == "novel" || work.media == "video" && site.nativeVideo) {
        ParkFilterPill(label: tr("下载"), selected: false, icon: "arrow.down.circle") { downloadSheet = true }
          .parkSheet(isPresented: $downloadSheet) {
            SiteDownload(session: session, library: library, detail: detail, work: work, tr: tr)
          }
      }
    }
    .task(id: favoriteRevision) {
      guard favoriteRevision > 0 else { return }
      do {
        let saved = try await session.isFavorite(source: work.source, work: work.workId)
        try Task.checkCancellation()
        self.work?.favorite = saved
        favoriteReadFailed = false
      } catch { if !Task.isCancelled { favoriteReadFailed = true } }
    }
    if favoriteReadFailed { Button(tr("重试")) { favoriteRevision += 1 } }
    if saveFailed { Text(tr("保存失败，请重试")) }
  }

  @Environment(\.colorScheme) private var detailScheme
  private var details: some View {
    VStack(alignment: .leading, spacing: 0) {
      ParkSiteBar(site: site, tr: tr, back: close) {
        TranslationControls(page: translationPage, tr: tr).frame(width: 44, height: 44)
      }
      if let detail {
        ScrollView {
          VStack(alignment: .leading, spacing: 12) {
            if let cover {
              Image(decorative: cover, scale: 1).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 360)
                .blur(radius: blurCovers || detail.coverBlurred == true || preview?.coverBlurred == true ? 18 : 0)
                .clipShape(RoundedRectangle(cornerRadius: ParkRadii.medium))
            } else if imageFailed {
              Button(tr("重试")) { imageAttempt += 1 }
            }
            remote(detail.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if let subtitle = detail.subtitle { remote(subtitle).font(.subheadline).foregroundStyle(.secondary) }
            if let work { workActions(work, detail) }
            if let description = detail.description, !description.isEmpty {
              remote(description).font(.subheadline).lineSpacing(3)
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(ParkPalette.surfaceHigh(detailScheme), in: RoundedRectangle(cornerRadius: ParkRadii.medium))
            }
            if !detail.variants.isEmpty || detail.workCode?.isEmpty == false {
              Text(tr("其他版本")).font(.headline)
              ForEach(detail.variants) { variant in
                Button(variant.editions?.isEmpty == false ? variant.editions!.joined(separator: " · ") : variant.title) {
                  relatedWork = variant
                }
              }
              if let code = detail.workCode, !code.isEmpty {
                if site.search == true {
                  Button(tr("站内查找版本")) { searchDetail(DetailSearchTag(name: code)) }
                }
                if site.category != nil {
                  Button(tr("跨站查找版本")) { destination = .editions(code) }
                }
              }
            }
            if let authors = detail.authors, !authors.isEmpty, !detail.searchTags.contains(where: { authors.contains($0.name) }) {
              Text(tr("作者")).font(.headline)
              ForEach(Array(authors.enumerated()), id: \.offset) { _, name in
                let tag = DetailSearchTag(name: name, keyword: detail.authorSearch?.keyword,
                  filters: detail.authorSearch?.filters ?? [:])
                tagRow(tag, link: detail.authorSearch?.url, isAuthor: true)
              }
            }
            if !detail.searchTags.isEmpty {
              DetailSection(title: tr("标签"), expanded: $tagsExpanded) {
                if (translationPage.override ?? automaticTranslation) && !translationObscured {
                  TagPackGuide(session: session, library: library, key: TagPackKey(source: site.key, locale: locale),
                               name: site.name ?? site.key, tr: tr)
                }
                WorkTagList(detail: detail, searchable: site.search == true, tr: tr, search: searchDetail) { tag in
                  tagRow(tag)
                }.id(detail.id)
              }
            }
            if !article.isEmpty {
              ArticleBody(session: session, library: library, site: site.key, title: detail.title,
                blocks: article, tr: tr, select: { selectedBlock = $0 })
            }
            if let work {
              if work.media == "tavern" {
                TavernResourceActions(session: session, library: library, site: site.key, item: detail, tr: tr)
                  .id(work.libraryID)
              }
              if work.contentDomain == "live", work.media == "video", site.nativeVideo {
                if recorder.contains(work.libraryID) {
                  Button(tr("停止录制")) { recorder.stop(work.libraryID) }
                    .disabled(recorder.isStopping(work.libraryID))
                } else {
                  Button(tr("开始录制")) { recorder.start(library, work: work) }
                }
                if recorder.failures.contains(work.libraryID) {
                  Text(tr("录制失败，已保存已有内容"))
                }
              }
              if site.interaction {
                Button(tr("原站互动")) { showInteractions = true }
                  .parkSheet(isPresented: $showInteractions) {
                    HistorySiteInteractions(work: work, session: session, library: library, tr: tr)
                  }
              }
              if work.media == "voice" {
                Button(tr(detail.voiceRoot?.type == "directory" ? "打开目录" : "播放")) {
                  browsingVoice = true
                }
              }
              if work.contentDomain == "onlineGame" && work.media == "game" {
                Button(tr("开始游戏")) { playingGame = true }
              }
              if site.gameResources {
                Button(tr("查看游戏资源")) { browsingGameResources = true }
              }
              SiteChapterDirectory(session: session, library: library, detail: detail, work: work, tr: tr,
                                   canDownload: work.media == "comic" || work.media == "novel" || work.media == "video" && site.nativeVideo) { row in
                  chapter = ChapterKey(source: site.key, workId: work.workId, chapterId: row.id)
              }
              if work.media == "comic", let first = work.chapters.first, !previewPager.items.isEmpty || previewPager.hasNext {
                DetailSection(title: tr("预览"), expanded: $previewsExpanded) {
                  let tiles = ForEach(Array(previewPager.items.enumerated()), id: \.offset) { ordinal, item in
                    let page = item.index.flatMap { $0 >= 0 ? $0 : nil } ?? ordinal
                    Button {
                      let target = work.chapters.first { $0.id == resumedChapter } ?? first
                      previewPage = page
                      chapter = ChapterKey(source: site.key, workId: work.workId, chapterId: target.id)
                    } label: {
                      VStack {
                        DetailThumbnail(session: session, library: library, source: site.key, item: item)
                        Text(String(UInt(page) + 1))
                      }
                    }.disabled(!progressReady)
                    .accessibilityLabel(tr("第 {value0} 页").replacingOccurrences(of: "{value0}", with: String(UInt(page) + 1)))
                    .onAppear {
                      if ordinal == previewPager.items.count - 1 && previewPager.automatic && previewPager.hasNext && !previewBusy && previewError == nil {
                        previewAttempt += 1
                      }
                    }
                  }
                  #if os(macOS)
                  ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 8) { tiles }
                  }.frame(height: 124)
                  #else
                  LazyVGrid(columns: [GridItem(.adaptive(minimum: 82, maximum: 140))]) { tiles }
                  #endif
                  if previewPager.hasNext {
                    if let previewError { Text(tr(previewError)) }
                    else if previewPager.nextRemotePage > 1 && !previewPager.automatic {
                      Text(tr("本页没有新增预览，可继续加载")).font(.caption).foregroundColor(.secondary)
                    }
                    Button(tr(previewError == nil ? "加载更多预览" : "重试")) {
                      previewPager.startManually()
                      previewAttempt += 1
                    }.disabled(previewBusy)
                  }
                }.task(id: previewAttempt) {
                  guard previewAttempt != lastPreviewAttempt && previewsExpanded else { return }
                  lastPreviewAttempt = previewAttempt
                  await morePreviews()
                }
              }
            }
            if site.comments && detail.allowsComments {
              DetailEntriesPanel(session: session, library: library, site: site, work: detail, kind: .comments,
                locale: locale, incognito: incognito, tr: tr, select: { relatedWork = $0 })
            }
            if site.related || !detail.recommendations.isEmpty {
              DetailEntriesPanel(session: session, library: library, site: site, work: detail, kind: .related,
                locale: locale, incognito: incognito, tr: tr, select: { relatedWork = $0 })
            }
          }.frame(maxWidth: .infinity, alignment: .leading).padding()
        }
        .task(id: "\(site.key)/\(locale)/\(dictionaryRevision)") {
          let result = try? await session.tagDictionary(source: site.key, locale: locale)
          if !Task.isCancelled { dictionary = result }
        }
        .onReceive(NotificationCenter.default.publisher(for: .tagPackChanged)) { notification in
          if notification.object as? TagPackKey == TagPackKey(source: site.key, locale: locale) { dictionaryRevision += 1 }
        }
        .task(id: imageAttempt) {
          guard let url = detail.cover ?? preview?.cover, !url.isEmpty else { return }
          imageFailed = false
          do {
            let asset = try await session.siteImage(library, site: site.key, address: url)
            let pixels = try await decodedPage(asset, maxSize: 1200)
            try Task.checkCancellation()
            cover = pixels
          } catch { if !Task.isCancelled { imageFailed = true } }
        }
      } else if let problem {
        VStack(spacing: ParkGap.s) {
          ParkEmptyState(icon: "exclamationmark.circle", title: tr(problem), actionTitle: tr("重试")) { attempt += 1 }
          if problem == "这个站点需要登录后才能浏览" { Button(tr("去登录")) { showLogin = true } }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding()
      } else {
        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .foregroundColor(ParkPalette.onSurface(detailScheme))
    .background(ParkPalette.surface(detailScheme).ignoresSafeArea())
    .parkSheet(item: $destination) { target in
      switch target {
      case .similar(let source, let id, let title):
        VStack(alignment: .leading, spacing: 12) {
          Text(tr("书库中已有相似作品")).font(.headline)
          Text("「\(title)」（\(source)）")
          Button(tr("打开已有")) { destination = .existing(source: source, id: id, title: title) }
          Button(tr("仍然收藏")) { changeFavorite(to: true, checkSimilar: false) }
          Button(tr("取消")) { destination = nil }
          if saveFailed { Text(tr("保存失败，请重试")) }
        }.padding().disabled(saving)
      case .existing(let source, let id, let title):
        AnyView(StoredSiteDetails(session: session, source: source, workId: id, title: title, locale: locale,
          incognito: incognito, tr: tr, back: { destination = nil }))
      case .category(let folders):
        FavoriteFolderSelection(folders: folders, saving: saving, failed: saveFailed, tr: tr,
          cancel: { destination = nil }, save: { changeFavorite(to: true, checkSimilar: false, categories: $0) })
      case .author(let link, let label):
        AnyView(ContentLinkDestination(session: session, library: library, site: site, address: link, locale: locale,
          incognito: incognito, tr: tr, authorLabel: label, close: { destination = nil }))
      case .search(let tag):
        AnyView(SourceResults(session: session, library: library, site: site, locale: locale, incognito: incognito,
          tr: tr, startingTag: tag, close: { destination = nil }))
      case .editions(let code):
        AnyView(AggregateSearchPage(session: session, locale: locale, incognito: incognito, tr: tr,
          back: { destination = nil }, initialKeyword: code, category: site.category))
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 560, minHeight: 320, idealHeight: 440)
        #endif
      }
    }.parkSheet(item: $relatedWork) { selected in
      AnyView(SiteDetails(session: session, library: library, site: site, workId: selected.id, preview: selected,
        locale: locale, incognito: incognito, tr: tr, close: { relatedWork = nil }).id(selected.id))
    }.task(id: attempt) {
      guard detail == nil else { return }
      problem = nil
      do {
        let found: SiteWork
        if let openedDetail { found = openedDetail }
        else {
          found = try await prompt.perform {
            try await session.siteDetail(library, site: site.key, id: workId, preview: preview, confirmation: $0)
          }
        }
        let opened = try await session.openSiteWork(
          library, site: site, item: found, incognito: incognito)
        if opened.media == "article" { article = try found.articleBlocks() }
        try Task.checkCancellation()
        if let openedEvent, startChapter == nil || opened.chapters.contains(where: { $0.id == startChapter }) {
          try await session.readSubscriptionEvent(openedEvent)
        }
        work = opened
        previewPager = PreviewPager(local: found.thumbnails ?? [], remote: site.thumbnails, total: found.thumbnailsTotal)
        previewError = nil
        detail = found
        if let startChapter, work?.chapters.contains(where: { $0.id == startChapter }) == true {
          chapter = ChapterKey(source: site.key, workId: workId, chapterId: startChapter)
        }
      } catch { if !Task.isCancelled { problem = siteMessage(error) } }
    }.siteConfirmation(prompt, tr: tr)
    .parkSheet(isPresented: $showLogin) {
      SiteSettingsPage(session: session, library: library, site: site, locale: locale, tr: tr, signedIn: {
        showLogin = false; attempt += 1
      })
    }
  }

  private func remote(_ text: String) -> some View {
    RemoteText(original: text, dictionary: nil, session: session, library: library, locale: locale, page: translationPage)
  }

  private func morePreviews() async {
    previewBusy = true
    defer { previewBusy = false }
    previewError = nil
    if previewPager.appendLocal() { return }
    do {
      let batch = try await prompt.perform {
        try await session.siteThumbnails(library, site: site.key, work: workId, page: previewPager.nextRemotePage, confirmation: $0)
      }
      try Task.checkCancellation()
      previewPager.append(batch)
    } catch {
      if !Task.isCancelled { previewPager.stopAutomatic(); previewError = siteMessage(error) }
    }
  }
}

@MainActor private struct DetailTagRow: View {
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let tag: DetailSearchTag
  let locale: String
  let localText: String?
  let tr: (String) -> String
  @ObservedObject var translationPage: TranslationPage
  let isAuthor: Bool
  let canOpen: Bool
  let open: () -> Void
  @State private var translating = false
  @State private var checkingSubscription = false
  @State private var checkFailed = false
  @State private var result: String?
  @State private var failed = false
  @State private var attempt = 0
  @State private var saving = false
  @State private var status: String?

  var body: some View {
    VStack(alignment: .leading) {
      HStack {
        let label = Group {
          if isAuthor { Text(tag.name) }
          else { RemoteText(original: tag.name, dictionary: localText, session: session, library: library, locale: locale, page: translationPage) }
        }
        if canOpen { Button(action: open) { label } }
        else { label }
        Menu { actions } label: {
          Image(systemName: "ellipsis.circle")
            .accessibilityLabel(tr("更多") + " · " + tag.name)
        }.fixedSize()
      }.contextMenu { actions }.disabled(saving)
      if saving { ProgressView() }
      if let status { Text(status).font(.caption) }
      if checkFailed {
        Text(tr("部分订阅检查失败，请查看订阅状态")).font(.caption)
        Button(tr("重试")) { checkSubscription(automatic: false) }
      }
    }.parkSheet(isPresented: $translating) {
      VStack(alignment: .leading, spacing: 12) {
        ParkPageHeader(title: tr("划词翻译"), tr: tr, back: { translating = false })
          .keyboardShortcut(.cancelAction)
        Text(tag.name).textSelection(.enabled)
        if localText != nil { Text(tr("词库译文")).font(.caption) }
        if let text = localText ?? result {
          Text(text).textSelection(.enabled)
          Button(tr("复制译文")) { copy(text) }
        } else if failed {
          Text(tr("翻译失败，请重试"))
          Button(tr("重试")) { attempt += 1 }
        } else { ProgressView() }
      }.padding().task(id: attempt) {
        guard localText == nil else { return }
        failed = false
        do {
          let text = try await session.translateTag(tag.name, locale: locale, library: library)
          try Task.checkCancellation()
          result = text
        } catch { if !Task.isCancelled { failed = true } }
      }
    }
  }

  @ViewBuilder private var actions: some View {
    Button(tr("复制")) {
      copy(tag.name)
      status = tr("已复制「{label}」").replacingOccurrences(of: "{label}", with: tag.name)
    }
    Button(tr("翻译")) { result = nil; failed = false; translating = true }
    if site.subscriptionUpdates {
      Button(tr("订阅此标签更新")) {
        save {
          try await session.subscribeToTag(tag, source: site.key, library: library)
          status = tr("已添加更新订阅")
          checkSubscription(automatic: true)
        }
      }
    }
    blockButton(tag.name, prompt: "屏蔽「{label}」")
    if !tag.namespace.isEmpty {
      blockButton(tag.namespace + ":" + tag.name, prompt: "仅屏蔽「{label}」")
    }
  }

  private func blockButton(_ entry: String, prompt: String) -> some View {
    Button(tr(prompt).replacingOccurrences(of: "{label}", with: entry)) {
      save {
        try await session.blockTag(entry)
        status = tr("已屏蔽「{label}」，列表中将隐藏带有该标签的作品").replacingOccurrences(of: "{label}", with: entry)
      }
    }
  }

  private func checkSubscription(automatic: Bool) {
    guard !checkingSubscription else { return }
    checkingSubscription = true
    checkFailed = false
    Task {
      defer { checkingSubscription = false }
      do {
        // 订阅已保存，仅跳过自动基线检查，手动重试不受限制。
        if automatic, try await session.privacySettings().incognito == true { return }
        checkFailed = try await !session.checkSubscriptions(library, force: true)
      }
      catch { if !Task.isCancelled { checkFailed = true } }
    }
  }

  private func save(_ operation: @escaping @MainActor () async throws -> Void) {
    saving = true
    status = nil
    Task {
      defer { saving = false }
      do { try await operation() }
      catch { if !Task.isCancelled { status = tr("保存失败，请重试") } }
    }
  }

  private func copy(_ value: String) {
    #if os(macOS)
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(value, forType: .string)
    #else
    UIPasteboard.general.string = value
    #endif
  }
}

@MainActor private struct DetailThumbnail: View {
  let session: ProgressSession
  let library: SourceLibrary
  let source: String
  let item: SiteThumbnail
  @State private var image: CGImage?

  var body: some View {
    Group {
      if let image { Image(decorative: image, scale: 1).resizable().scaledToFit() }
      else { Image(systemName: "photo").foregroundStyle(.secondary) }
    }.frame(height: 90).accessibilityHidden(true)
    .task(id: item) {
      guard image == nil else { return }
      do {
        let asset = try await session.siteImage(library, site: source, address: item.url)
        let result: CGImage
        if let width = item.width, let height = item.height, width > 0, height > 0,
          item.offsetX != nil || item.offsetY != nil {
          result = try await Task.detached {
            try withExtendedLifetime(asset) {
              let url = URL(fileURLWithPath: try asset.path())
              let box = CGRect(x: item.offsetX ?? 0, y: item.offsetY ?? 0, width: width, height: height)
              guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                    let sprite = CGImageSourceCreateImageAtIndex(source, 0, nil),
                    let tile = sprite.cropping(to: box) else { throw CocoaError(.fileReadCorruptFile) }
              return tile
            }
          }.value
        } else { result = try await decodedPage(asset, maxSize: 320) }
        try Task.checkCancellation()
        image = result
      } catch { }
    }
  }
}

@MainActor private struct ContentLinkDestination: View {
  @Environment(\.openURL) private var openURL
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let address: String
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  var authorLabel: String? = nil
  let close: () -> Void
  @State private var target: SiteLinkTarget?
  @State private var problem: String?
  @State private var attempt = 0
  @StateObject private var prompt = SitePrompt()

  var body: some View {
    Group {
      switch target {
      case .work(let source, let id):
        SiteDetails(session: session, library: library, site: source, workId: id, preview: nil,
          locale: locale, incognito: incognito, tr: tr, close: close)
      case .search(let source, let url):
        SourceResults(session: session, library: library, site: source, locale: locale,
          incognito: incognito, tr: tr, startingLink: url, close: close)
      case .authorPlaylist(let source, let url):
        AuthorVideoDestination(session: session, library: library, site: source, url: url,
          author: authorLabel ?? url.lastPathComponent, locale: locale, incognito: incognito, tr: tr, close: close)
      default:
        VStack {
          ParkBackButton(tr: tr, action: close)
          if let problem {
            Text(tr(problem))
            Button(tr("重试")) { attempt += 1 }
          } else { ProgressView() }
        }
      }
    }.task(id: attempt) {
      problem = nil
      do {
        let result = try await prompt.perform {
          try await session.contentLink(library, source: site, address: address, confirmation: $0)
        }
        try Task.checkCancellation()
        if case .external(let url) = result {
          openURL(url) { opened in if opened { close() } else { problem = "无法打开原站" } }
        } else { target = result }
      } catch { if !Task.isCancelled { problem = siteMessage(error) } }
    }.siteConfirmation(prompt, tr: tr)
  }
}

// Queue display and native playback use distinct identities: a saved cursor is never a media timestamp.
private struct AuthorPlayRequest: Identifiable {
  let id = UUID()
  let list: AuthorVideoList
  let permission: AuthorPlaylistPermission
}

@MainActor private struct AuthorCurrentItem: View {
  let session: ProgressSession
  let list: AuthorVideoList
  @State private var seconds: Int64?
  var body: some View {
    VStack(alignment: .leading) {
      Text(list.author).font(.headline)
      if list.items.indices.contains(list.index) {
        Text(list.items[list.index].title)
        HStack {
          Text("\(list.index + 1) / \(list.items.count)")
          if let seconds { Text(verbatim: String(format: "%lld:%02lld", seconds / 60, seconds % 60)) }
        }.font(.caption.monospacedDigit())
      }
    }.task(id: list.current) {
      seconds = nil
      let progress = try? await session.authorVideoResume(source: list.source, id: list.current)
      if !Task.isCancelled { seconds = progress?.position }
    }
  }
}

@MainActor struct SavedAuthorVideoLists: View {
  let session: ProgressSession
  let library: SourceLibrary
  let incognito: Bool
  let tr: (String) -> String
  let back: () -> Void
  @State private var lists: [AuthorVideoList]?
  @State private var play: AuthorPlayRequest?
  @State private var attempt = 0
  @State private var problem = false
  @State private var opening: Task<Void, Never>?

  var body: some View {
    Group {
      if let play {
        AuthorVideoPlayback(session: session, library: library, request: play, incognito: incognito, tr: tr) {
          self.play = nil; attempt += 1
        }.id(play.id)
      } else {
        VStack(alignment: .leading) {
          ParkPageHeader(title: tr("播放列表"), tr: tr, back: back)
          if problem { Button(tr("重试")) { attempt += 1 } }
          if let lists {
            if lists.isEmpty { ParkEmptyState(icon: "play.rectangle.on.rectangle", title: tr("没有播放列表")) }
            ParkList(Array(lists.enumerated()), id: \.offset) { _, row in
              Button { open(row) } label: { AuthorCurrentItem(session: session, list: row) }
                .disabled(opening != nil)
            }
          } else if !problem { ProgressView() }
        }
      }
    }.task(id: attempt) {
      do { let rows = try await session.authorPlaylists(); try Task.checkCancellation(); lists = rows; problem = false }
      catch { if !Task.isCancelled { problem = true } }
    }.onDisappear { opening?.cancel(); opening = nil }
  }
  private func open(_ list: AuthorVideoList) {
    guard opening == nil else { return }
    opening = Task {
      defer { opening = nil }
      do {
        let permission = try await session.authorPlaylistPermission()
        try Task.checkCancellation()
        play = .init(list: list, permission: permission)
      } catch { if !Task.isCancelled { problem = true } }
    }
  }
}

@MainActor private struct AuthorVideoDestination: View {
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let url: URL
  let author, locale: String
  let incognito: Bool
  let tr: (String) -> String
  let close: () -> Void
  @State private var play: AuthorPlayRequest?
  @State private var previous: AuthorVideoList?
  @State private var loaded = false
  @State private var attempt = 0
  @State private var readFailed = false
  @State private var task: Task<Void, Never>?
  @State private var collector = AuthorPlaylistCollector()
  @State private var permission: AuthorPlaylistPermission?
  @State private var shouldPlay = true
  @State private var failure: String?
  @State private var empty = false
  @StateObject private var prompt = SitePrompt()
  var body: some View {
    Group {
      if let play {
        AuthorVideoPlayback(session: session, library: library, request: play, incognito: incognito, tr: tr) {
          self.play = nil; attempt += 1
        }.id(play.id)
      } else {
        VStack(alignment: .leading) {
          Text(author).font(.headline)
          if let previous { AuthorCurrentItem(session: session, list: previous) }
          if task != nil {
            HStack { ProgressView(); Text(verbatim: String(collector.count)); Button(tr("取消")) { task?.cancel() } }
          } else if readFailed {
            Button(tr("重试")) { attempt += 1 }
          } else if loaded {
            HStack {
              if let previous {
                Button(tr("继续播放")) { resume(previous) }
                Button(tr("更新列表")) { collect(playWhenReady: false) }.disabled(incognito)
              } else { Button(tr("播放全部")) { collect(playWhenReady: true) } }
            }
          }
          if let failure {
            Text(tr(failure))
            if task == nil { Button(tr("重试")) { collect(playWhenReady: shouldPlay, retry: true) } }
          }
          if empty { Text(tr("暂无内容")) }
          SourceResults(session: session, library: library, site: site, locale: locale, incognito: incognito,
                        tr: tr, startingLink: url, close: close)
        }
      }
    }.siteConfirmation(prompt, tr: tr)
    .task(id: attempt) {
      do {
        let list = try await session.authorPlaylists().first { $0.source == site.key && $0.url == url.absoluteString }
        try Task.checkCancellation(); previous = list; loaded = true; readFailed = false
      } catch { if !Task.isCancelled { readFailed = true; loaded = false } }
    }.onDisappear { task?.cancel() }
  }
  private func resume(_ list: AuthorVideoList) {
    guard task == nil else { return }
    task = Task {
      defer { task = nil }
      do {
        let p = try await session.authorPlaylistPermission()
        try Task.checkCancellation(); play = .init(list: list, permission: p)
      } catch { if !Task.isCancelled { readFailed = true } }
    }
  }
  private func collect(playWhenReady: Bool, retry: Bool = false) {
    guard task == nil else { return }
    if !retry { collector = .init(); permission = nil; shouldPlay = playWhenReady }
    failure = nil; empty = false
    task = Task {
      defer { task = nil }
      do {
        if permission == nil { permission = try await session.authorPlaylistPermission() }
        guard let permission else { throw CancellationError() }
        while !collector.complete {
          try Task.checkCancellation()
          let page = collector.page, cursor = collector.cursor
          let part = try await prompt.perform { ticket in
            try await session.authorPlaylistPage(library, site: site, url: url, page: page, cursor: cursor, confirmation: ticket)
          }
          try Task.checkCancellation()
          try collector.append(part)
        }
        let finished = try await session.finishAuthorPlaylist(collector, source: site.key, url: url, author: author, permission: permission)
        try Task.checkCancellation()
        if let finished {
          if shouldPlay { play = .init(list: finished, permission: permission) }
          else { attempt += 1 }
        } else { empty = true }
      } catch { if !Task.isCancelled { failure = siteMessage(error) } }
    }
  }
}

@MainActor private struct AuthorVideoPlayback: View {
  let session: ProgressSession
  let library: SourceLibrary
  let request: AuthorPlayRequest
  let incognito: Bool
  let tr: (String) -> String
  let close: () -> Void
  @State private var choice: String?
  @State private var list: AuthorVideoList?
  @State private var key: ChapterKey?
  @State private var retry = 0
  @State private var error: String?
  @StateObject private var prompt = SitePrompt()

  var body: some View {
    Group {
      if let key, let list, list.items.indices.contains(list.index) {
        let i = list.index
        MovieReader(key: key, title: list.items[i].title, incognito: incognito, showBack: true, tr: tr, back: close,
                    library: library, playlistPermission: request.permission,
                    playlistPrevious: i > 0 ? { choose(list.items[i-1].id) } : nil,
                    playlistNext: i+1 < list.items.count ? { choose(list.items[i+1].id) } : nil,
                    playlistItems: list.items, choosePlaylistItem: choose).id(key)
      } else {
        VStack {
          ParkBackButton(tr: tr, action: close)
          if let error { Text(tr(error)); Button(tr("重试")) { retry += 1 } }
          else { ProgressView() }
        }
      }
    }.siteConfirmation(prompt, tr: tr)
    .task(id: retry) {
      error = nil
      let wanted = choice ?? request.list.current
      do {
        let resolved = try await prompt.perform { ticket in
          try await session.siteDetail(library, site: request.list.source, id: wanted, confirmation: ticket)
        }
        try Task.checkCancellation()
        guard resolved.id == wanted else { throw SiteReadError.malformed }
        let resume = try await session.authorVideoResume(source: request.list.source, id: wanted)
        let chapters = (resolved.chapters ?? []).map(\.id).filter { !$0.isEmpty }
        let fallback = resolved.singleChapterId.flatMap { $0.isEmpty ? nil : $0 } ?? "_"
        let chapter = resume?.chapterId.flatMap { (chapters.isEmpty ? [fallback] : chapters).contains($0) ? $0 : nil }
          ?? chapters.first ?? fallback
        let updated = try await session.selectAuthorVideo(request.list, id: wanted, permission: request.permission)
        try Task.checkCancellation()
        list = updated; key = ChapterKey(source: updated.source, workId: wanted, chapterId: chapter)
      } catch { if !Task.isCancelled { self.error = siteMessage(error) } }
    }
  }
  private func choose(_ id: String) { key = nil; choice = id; retry += 1 }
}

@MainActor private struct SiteCommentBody: View {
  let row: SiteComment
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  @State private var revealed = false
  @State private var expanded = false
  @State private var link: String?

  private var long: Bool { row.body.reduce(0) { $0 + ($1.text?.count ?? 0) } > 800 }
  private var parts: [(index: Int, text: String)] {
    var remaining = 800
    return row.body.enumerated().compactMap { index, part in
      let text = part.text ?? ""
      if expanded { return (index,text) }
      guard remaining > 0 else { return nil }
      let preview = String(text.prefix(remaining))
      remaining -= preview.count
      return (index,preview)
    }
  }
  var body: some View {
    VStack(alignment: .leading) {
      if row.spoiler == true && !revealed {
        Button(tr("显示剧透评论")) { revealed = true }
      } else {
        ForEach(parts, id: \.index) { element in
          let part = row.body[element.index]
          if part.type == "image", let address = part.url {
            ArticlePicture(session: session, library: library, site: site.key, address: address,
              title: element.text, maximum: 1000, tr: tr, openFailedImage: { link = address })
          } else if part.type == "link", let address = part.url {
            Button(element.text.isEmpty ? address : element.text) { link = address }
          } else if !element.text.isEmpty { Text(element.text) }
        }
        if long { Button(tr(expanded ? "收起" : "展开全文")) { expanded.toggle() } }
      }
    }.parkSheet(isPresented: Binding(get: { link != nil },set: { if !$0 { link = nil } })) {
      if let address = link {
        ContentLinkDestination(session: session, library: library, site: site, address: address, locale: locale,
          incognito: incognito, tr: tr, close: { link = nil })
      }
    }
  }
}

@MainActor private struct DetailEntriesPanel: View {
  let session: ProgressSession
  let library: SourceLibrary
  let site: InstalledSite
  let work: SiteWork
  let kind: DetailSectionKind
  let locale: String
  let incognito: Bool
  let tr: (String) -> String
  let select: (SiteWork) -> Void
  var parent: SiteComment? = nil
  @State private var selectedReply: SiteComment?
  @State private var sort = "default"
  @State private var orders: [SiteCommentOrder] = []
  @State private var open = false
  @State private var entries: [DetailEntry] = []
  @State private var nextPage: Int? = 1
  @State private var cursor: PluginOptionValue?
  @State private var attempt = 0
  @State private var delivered: Int?
  @State private var loading = false
  @State private var refreshing = false
  @State private var problem: String?
  @StateObject private var prompt = SitePrompt()

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if parent == nil {
        Button(tr(kind == .comments ? "评论" : "相关作品")) { open.toggle() }
      }
      if open || parent != nil {
        VStack(alignment: .leading, spacing: 8) {
          if parent == nil && !orders.isEmpty {
            Picker(tr("排序"), selection: Binding(get: {
              sort == "default" ? orders[0].value : sort
            }, set: { value in
              sort = value
              entries.removeAll()
              nextPage = 1
              cursor = nil
              refreshing = false
              delivered = nil
              attempt += 1
            })) {
              ForEach(orders) { order in Text(tr(order.label)).tag(order.value) }
            }
          }
          ForEach(entries) { entry in
            switch entry {
            case .work(let row): Button(row.title) { select(row) }
            case .comment(let row):
              if let name = row.author?.name, !name.isEmpty { Text(name).font(.headline) }
              SiteCommentBody(row: row, session: session, library: library, site: site, locale: locale, incognito: incognito, tr: tr)
              if row.repliesAvailable == true || row.replies?.isEmpty == false {
                Button(tr("查看回复")) { selectedReply = row }
                  .accessibilityHint(row.author?.name ?? "")
              }
            }
          }
          if loading { ProgressView() }
          else if let problem {
            Text(tr(problem))
            Button(tr("重试")) { attempt += 1 }
          } else if delivered != nil {
            if entries.isEmpty { Text(tr(kind == .comments ? "暂无评论" : "暂无内容")) }
            if nextPage != nil { Button(tr("加载更多")) { attempt += 1 } }
            if kind == .comments && (parent == nil || parent?.repliesAvailable == true) {
              Button(tr("刷新")) { refreshing = true; attempt += 1 }
            }
          }
        }.task(id: attempt) { await load() }
      }
    }.siteConfirmation(prompt, tr: tr)
    .parkSheet(item: $selectedReply) { row in
      VStack(alignment: .leading) {
        ParkBackButton(tr: tr) { selectedReply = nil }
        ScrollView {
          DetailEntriesPanel(session: session, library: library, site: site, work: work, kind: .comments,
            locale: locale, incognito: incognito, tr: tr, select: select, parent: row)
        }
      }.padding()
    }
  }

  private func load() async {
    guard delivered != attempt, let page = (refreshing ? 1 : nextPage) else { return }
    if let parent, delivered == nil && entries.isEmpty {
      entries = (parent.replies ?? []).map(DetailEntry.comment)
      if parent.repliesAvailable != true { nextPage = nil; delivered = attempt; return }
    }
    if kind == .related && delivered == nil {
      var seen = Set<String>()
      entries = work.recommendations.filter { seen.insert($0.id).inserted }.map(DetailEntry.work)
      if !site.related { nextPage = nil; delivered = attempt; return }
    }
    loading = true
    problem = nil
    do {
      let result = try await prompt.perform { consent in
        try await session.detailEntries(library, site: site, work: work, section: kind, page: page,
          cursor: refreshing ? nil : cursor, confirmation: consent, sort: sort, parent: parent?.id)
      }
      try Task.checkCancellation()
      if result.reset || refreshing { entries.removeAll() }
      if !result.orders.isEmpty { orders = result.orders }
      var seen = Set(entries.map(\.id))
      let fresh = result.entries.filter { seen.insert($0.id).inserted }
      entries.append(contentsOf: fresh)
      nextPage = page > 1 && fresh.isEmpty && !result.entries.isEmpty ? nil : result.nextPage
      cursor = result.cursor
      delivered = attempt
      refreshing = false
    } catch { if !Task.isCancelled { problem = siteMessage(error) } }
    if !Task.isCancelled { loading = false }
  }
}

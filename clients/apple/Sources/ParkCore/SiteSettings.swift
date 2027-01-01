import Foundation

public extension Notification.Name {
  static let parkSiteAccountChanged = Notification.Name("ParkSiteAccountChanged")
}

/// 保留插件选项的 JSON 类型。数字、开关及多选值按原类型传回站点。
public enum PluginOptionValue: Hashable, Sendable, Codable {
  case text(String), number(Decimal), flag(Bool), list([PluginOptionValue]), none

  public init(from decoder: Decoder) throws {
    let value = try decoder.singleValueContainer()
    if value.decodeNil() { self = .none }
    else if let flag = try? value.decode(Bool.self) { self = .flag(flag) }
    else if let text = try? value.decode(String.self) { self = .text(text) }
    else if let number = try? value.decode(Decimal.self) { self = .number(number) }
    else { self = .list(try value.decode([PluginOptionValue].self)) }
  }

  public func encode(to encoder: Encoder) throws {
    var box = encoder.singleValueContainer()
    switch self {
    case .text(let x): try box.encode(x)
    case .number(let x): try box.encode(x)
    case .flag(let x): try box.encode(x)
    case .list(let x): try box.encode(x)
    case .none: try box.encodeNil()
    }
  }
}

public struct PluginOption: Decodable, Sendable, Identifiable {
  public struct Choice: Decodable, Sendable {
    public let label: String
    public let value: PluginOptionValue
    public let albumAvailable: Bool?
  }
  public let key: String
  public let label: String?
  public let type: String?
  public let dependsOn: [String]?
  public let keywordDependent: Bool?
  public let min, max, step: Decimal?
  public let dynamic: Bool?
  public let secret: Bool?
  public let values: [Choice]?
  public let defaultValue: PluginOptionValue?
  public var id: String { key }
  private enum CodingKeys: String, CodingKey { case key, label, type, dynamic, dependsOn, keywordDependent, min, max, step, secret, values, defaultValue = "default" }

  func selection(_ previous: PluginOptionValue?) -> PluginOptionValue? {
    guard let previous, previous != .none else { return defaultValue }
    let allowed = Set((values ?? []).map(\.value))
    if type == "multi" {
      if case .list(let chosen) = previous, allowed.isEmpty || chosen.allSatisfy(allowed.contains) { return previous }
    } else if allowed.isEmpty || allowed.contains(previous) { return previous }
    return defaultValue
  }
}


public struct SiteLoginForm: Decodable, Sendable {
  public struct Field: Decodable, Identifiable, Sendable {
    public let key: String
    public let label: String?
    public let optional, secret: Bool?
    public var id: String { key }
  }
  public let title, hint, type, loginUrl: String?
  public let fields: [Field]?
  public let managedAccount: Bool?

  public func accepts(_ values: [String: String]) -> Bool {
    guard let fields, !fields.isEmpty else { return false }
    let used = Set(values.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.keys)
    return !used.isEmpty && Set(values.keys).isSubset(of: Set(fields.map(\.key)))
      && fields.allSatisfy { $0.optional == true || used.contains($0.key) }
  }
}

public struct SiteOptionState: Decodable, Sendable {
  public let values: [String: PluginOptionValue]
  public let configured: [String]
}

public struct SiteSettings: Sendable {
  public let name: String
  public let login: SiteLoginForm?
  public let options: [PluginOption]
  public let homepage: URL?
  public let supportsDomainChange: Bool
  public let canReadAccount: Bool
  public let plugin: SitePluginInfo
  public let state: SiteOptionState
  private let copy: CopyCatalog
  public func localized(_ key: String) -> String { copy.text(key: key, params: [:]) }

  fileprivate init(manifest raw: String, locale: String, state: SiteOptionState, plugin: SitePluginInfo, management: Bool) throws {
    struct Manifest: Decodable {
      struct Capabilities: Decodable { let status: Bool? }
      let name: String
      let homepage: String?
      let domains: [String]?
      let capabilities: Capabilities?
      let account: SiteLoginForm?
      let settings: [PluginOption]?
    }
    let data = Data(raw.utf8)
    let manifest = try JSONDecoder().decode(Manifest.self, from: data)
    guard let fields = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw SiteReadError.malformed }
    let words = try fields["i18n"].map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }
    copy = try CopyCatalog(locale: locale, pluginJson: words)
    name = manifest.name; login = management ? nil : manifest.account; options = manifest.settings ?? []
    self.state = state
    self.plugin = plugin
    canReadAccount = !management && manifest.capabilities?.status == true
    let url = manifest.homepage.flatMap { URL(string: $0) }
    if let url, url.scheme?.lowercased() == "https", url.port == nil || url.port == 443,
       url.user == nil, url.password == nil, let host = url.host?.lowercased() {
      homepage = url
      supportsDomainChange = manifest.domains?.contains(where: { $0.lowercased() == host }) == true
    } else {
      homepage = nil; supportsDomainChange = false
    }
  }
}

extension ProgressSession {
  public func hasSiteSettings(_ library: SourceLibrary, source: String) async throws -> Bool {
    let root = directory
    return try await run { _, request in
      let service = try library.service(directory: root, request: request)
      let raw = try service.sourceManifest(source: source, request: request)
      guard let spec = try JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any] else { throw SiteReadError.malformed }
      return spec["account"] is [String: Any] || !(spec["settings"] as? [Any] ?? []).isEmpty
    }
  }

  public func siteSettings(_ library: SourceLibrary, source: String, locale: String, management: Bool = false) async throws -> SiteSettings {
    let root = directory
    return try await run { _, request in
      let service = try library.service(directory: root, request: request)
      let manifest = try management ? service.pluginManifest(key: source, request: request) : service.sourceManifest(source: source, request: request)
      let options = try management ? service.pluginOptions(source: source, request: request) : service.sourceOptions(source: source, request: request)
      let state = try JSONDecoder().decode(SiteOptionState.self, from: Data(options.utf8))
      let registry = try service.pluginRegistry(request: request)
      let plugin = try SitePluginInfo(registry: registry, key: source, library: library)
      return try SiteSettings(manifest: manifest, locale: locale, state: state, plugin: plugin, management: management)
    }
  }

  // A broken domain must never prevent the user from opening its repair controls.
  public func readSiteAccount(_ library: SourceLibrary, source: String) async throws -> SiteAccount {
    let root = directory
    return try await run { _, request in
      try library.service(directory: root, request: request).siteAccount(source: source, request: request)
    }
  }

  public func openSiteWindow(_ library: SourceLibrary, source: String, loginAddress: String?) async throws -> PlaybackConfirmation {
    let root = directory
    return try await run { _, request in
      let service = try library.service(directory: root, request: request)
      if let address = loginAddress {
        let session = try service.siteDocument(source: source, address: address, login: true, request: request)
        return PlaybackConfirmation(url: address, session: session)
      }
      return try service.siteConfirmation(source: source, request: request)
    }
  }

  public func changeSiteOption(_ library: SourceLibrary, source: String, key: String, value: PluginOptionValue, management: Bool = false) async throws -> SiteOptionState {
    let root = directory
    let encoded = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    return try await run { _, request in
      let service = try library.service(directory: root, request: request)
      let response = try management ? service.setPluginOption(source: source, name: key, jsonValue: encoded, request: request) : service.setSourceOption(source: source, name: key, jsonValue: encoded, request: request)
      return try JSONDecoder().decode(SiteOptionState.self, from: Data(response.utf8))
    }
  }

  public func signIn(_ library: SourceLibrary, source: String, values: [String: String]) async throws -> SiteAccount {
    let root = directory
    let account = try await run { _, request in
      try library.service(directory: root, request: request).signIn(source: source, values: values, request: request)
    }
    await MainActor.run { NotificationCenter.default.post(name: .parkSiteAccountChanged, object: source) }
    return account
  }

  public func signOut(_ library: SourceLibrary, source: String) async throws {
    let root = directory
    try await run { _, request in
      try library.service(directory: root, request: request).signOut(source: source, request: request)
    }
    await MainActor.run { NotificationCenter.default.post(name: .parkSiteAccountChanged, object: source) }
  }
}

public struct SitePluginInfo: Sendable {
  public let key, version, origin: String
  public let defaultHost, customHost: String?
  public let canCheck, canRestore: Bool
  let record: String

  init(registry: String, key: String, library: SourceLibrary) throws {
    guard let root = try JSONSerialization.jsonObject(with: Data(registry.utf8)) as? [String: Any],
          let entries = root["sources"] as? [[String: Any]],
          let row = entries.first(where: { $0["key"] as? String == key }),
          let version = row["version"] as? String else { throw SiteReadError.malformed }
    self.key = key
    self.version = version
    origin = row["origin"] as? String ?? "builtin"
    let managed = origin == "official" || origin == "builtin"
    let bundled = try library.bundledSites()
    canRestore = managed && bundled.contains { $0.0 == key }
    canCheck = managed || (row["url"] as? String)?.isEmpty == false
    let override = row["domainOverride"] as? [String: String]
    defaultHost = override?["base"]
    customHost = override?["host"]
    record = String(decoding: try JSONSerialization.data(withJSONObject: row), as: UTF8.self)
  }
}

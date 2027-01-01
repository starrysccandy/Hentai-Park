import Foundation
import CryptoKit
import ParkCore

private struct HomePreviewCacheEntry: Encodable, Sendable {
    let id: String
    let title: String
    let cover: String?
    let coverBlurred: Bool
    let coverAspect: Double?
    let duration: String?
    let authors: [String]?
    let mediaKind: String?
    let badge: String?
    let badgeColor: String?
    let uploaded: String?
    let subtitle: String?
    let tags: [String]?
    let singleChapterId: String?
    let chaptersComplete: Bool?
    let chapters: [CachedChapter]?
}

private struct CachedChapter: Encodable, Sendable {
    let id: String
    let title: String?
}

private struct HomePreviewRecord<Item: Sendable>: Sendable {
    let savedAt: Date
    let identity: String
    let items: [Item]
}

extension HomePreviewRecord: Decodable where Item: Decodable {}
extension HomePreviewRecord: Encodable where Item: Encodable {}

// Keep the existing on-disk projection. Decode the entire batch once, away from
// the main actor. A cached preview never supplies a detail or a paging cursor.
actor HomePreviewCache {
    static let shared = HomePreviewCache()
    private let files = FileManager.default
    private let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        .first?.appendingPathComponent("ParkHomePreviews", isDirectory: true)
    private let perSite = 1_048_576
    private var nextSweep = Date.distantPast

    private init() {
        let defaults = UserDefaults.standard
        for name in defaults.dictionaryRepresentation().keys where name.hasPrefix("hentai-park.home-preview.") {
            defaults.removeObject(forKey: name)
        }
    }

    private func file(_ site: String, latest: Bool) -> URL? {
        let key = SHA256.hash(data: Data((latest ? "latest:" + site : site).utf8)).map { String(format: "%02x", $0) }.joined()
        return directory?.appendingPathComponent(key + ".json")
    }

    func clearAll() {
        if let directory { try? files.removeItem(at: directory) }
    }

    func clear(site: String, latest: Bool = false) {
        if let url = file(site, latest: latest) { try? files.removeItem(at: url) }
    }

    private func sweep() {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        guard let directory,
              let urls = try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys)) else { return }
        let now = Date()
        var rows: [(URL, Date, Int)] = []
        for url in urls where url.pathExtension == "json" {
            guard let info = try? url.resourceValues(forKeys: keys), info.isRegularFile == true,
                  let size = info.fileSize, size <= perSite, let date = info.contentModificationDate,
                  (0...900).contains(now.timeIntervalSince(date)) else {
                try? files.removeItem(at: url)
                continue
            }
            rows.append((url, date, size))
        }
        var remaining = 8 * perSite
        for (url, _, size) in rows.sorted(by: { $0.1 > $1.1 }) {
            if size > remaining { try? files.removeItem(at: url) }
            else { remaining -= size }
        }
        nextSweep = now.addingTimeInterval(60)
    }

    func load(site: String, identity: String, latest: Bool = false) -> [SiteWork] {
        guard !Task.isCancelled, let url = file(site, latest: latest) else { return [] }
        if Date() >= nextSweep { sweep() }
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= perSite,
              let data = try? Data(contentsOf: url), data.count <= perSite,
              let record = try? JSONDecoder().decode(HomePreviewRecord<SiteWork>.self, from: data),
              (0...900).contains(Date().timeIntervalSince(record.savedAt)),
              record.items.count <= 40,
              record.items.allSatisfy({ !$0.id.isEmpty }),
              Set(record.items.map { $0.id }).count == record.items.count else {
            clear(site: site, latest: latest)
            return []
        }
        return record.identity == identity ? record.items : []
    }

    func save(works: [SiteWork], site: String, identity: String, latest: Bool = false) {
        guard !Task.isCancelled else { return }
        let items = works.prefix(40).map {
            HomePreviewCacheEntry(id: $0.id, title: $0.title, cover: $0.cover,
                coverBlurred: $0.coverBlurred == true, coverAspect: $0.coverAspect, duration: $0.duration, authors: $0.authors,
                mediaKind: $0.mediaKind, badge: $0.badge,
                badgeColor: $0.badgeColor, uploaded: latest ? ($0.publicationLabel ?? (site == "ydc" ? $0.subtitle?.components(separatedBy: " · ").last : nil)) : $0.uploaded,
                subtitle: $0.subtitle, tags: $0.tags, singleChapterId: $0.singleChapterId,
                chaptersComplete: $0.chaptersComplete,
                chapters: $0.chapters?.map { CachedChapter(id: $0.id, title: $0.title) })
        }
        guard let data = try? JSONEncoder().encode(HomePreviewRecord(savedAt: Date(), identity: identity, items: items)),
              data.count <= perSite else { clear(site: site, latest: latest); return }
        guard !Task.isCancelled, let directory, let url = file(site, latest: latest) else { return }
        do {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            sweep()
        } catch { clear(site: site, latest: latest) }
    }
}

import Foundation

public struct CachedUsageArchive: Codable, Sendable, Equatable {
    public var snapshots: [UUID: UsageSnapshot]
    public var history: [UUID: [UsageHistoryPoint]]

    public init(snapshots: [UUID: UsageSnapshot] = [:], history: [UUID: [UsageHistoryPoint]] = [:]) {
        self.snapshots = snapshots
        self.history = history
    }
}

public final class ConfigStore: Sendable {
    public let baseDirectory: URL
    private let configURL: URL
    private let cacheURL: URL

    public init(baseDirectory: URL? = nil) {
        let dir: URL
        if let baseDirectory {
            dir = baseDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            dir = appSupport.appendingPathComponent("Cadence", isDirectory: true)
            let legacyDir = appSupport.appendingPathComponent("AIBar", isDirectory: true)
            // Seamless one-time migration from AIBar to Cadence
            if !FileManager.default.fileExists(atPath: dir.appendingPathComponent("config.json").path),
               FileManager.default.fileExists(atPath: legacyDir.appendingPathComponent("config.json").path) {
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try? FileManager.default.copyItem(
                    at: legacyDir.appendingPathComponent("config.json"),
                    to: dir.appendingPathComponent("config.json")
                )
                if FileManager.default.fileExists(atPath: legacyDir.appendingPathComponent("snapshots_cache.json").path) {
                    try? FileManager.default.copyItem(
                        at: legacyDir.appendingPathComponent("snapshots_cache.json"),
                        to: dir.appendingPathComponent("snapshots_cache.json")
                    )
                }
            }
        }
        self.baseDirectory = dir
        self.configURL = dir.appendingPathComponent("config.json")
        self.cacheURL = dir.appendingPathComponent("snapshots_cache.json")
    }

    public func loadConfig() -> PersistedAppConfig {
        guard let data = try? Data(contentsOf: configURL) else {
            return PersistedAppConfig()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(PersistedAppConfig.self, from: data)) ?? PersistedAppConfig()
    }

    public func saveConfig(_ config: PersistedAppConfig) {
        ensureDirectory()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(config) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    public func loadCache() -> CachedUsageArchive {
        guard let data = try? Data(contentsOf: cacheURL) else {
            return CachedUsageArchive()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(CachedUsageArchive.self, from: data)) ?? CachedUsageArchive()
    }

    public func saveCache(_ cache: CachedUsageArchive) {
        ensureDirectory()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    private func ensureDirectory() {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }
}

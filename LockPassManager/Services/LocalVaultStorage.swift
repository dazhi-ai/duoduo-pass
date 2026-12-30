import Foundation

public protocol VaultPersisting: Sendable {
    func loadSnapshot() throws -> VaultSnapshot
    func saveSnapshot(_ snapshot: VaultSnapshot) throws
}

/// Persists non-secret metadata JSON locally in Application Support with `.completeFileProtection`.
public final class LocalVaultStorage: VaultPersisting, @unchecked Sendable {
    private let fileURL: URL

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let baseDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.fileURL = baseDir
                .appendingPathComponent("LockPassManager", isDirectory: true)
                .appendingPathComponent("vault_metadata.json")
        }
    }

    public func loadSnapshot() throws -> VaultSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return VaultSnapshot()
        }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(VaultSnapshot.self, from: data)
    }

    public func saveSnapshot(_ snapshot: VaultSnapshot) throws {
        let directory = fileURL.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

public final class InMemoryVaultStorage: VaultPersisting, @unchecked Sendable {
    private let lock = NSLock()
    private var snapshot: VaultSnapshot

    public init(snapshot: VaultSnapshot = VaultSnapshot()) {
        self.snapshot = snapshot
    }

    public func loadSnapshot() throws -> VaultSnapshot {
        lock.lock()
        defer { lock.unlock() }
        return snapshot
    }

    public func saveSnapshot(_ snapshot: VaultSnapshot) throws {
        lock.lock()
        defer { lock.unlock() }
        self.snapshot = snapshot
    }
}

import Foundation

// MARK: - TunnelStore (持久化)

class TunnelStore {
    static let shared = TunnelStore()

    private let fileURL: URL = {
        let support = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!
            .appendingPathComponent("OpenTunnel", isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return support.appendingPathComponent("tunnels.json")
    }()

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()

    private let decoder = JSONDecoder()

    // MARK: - Load / Save

    func load() -> [TunnelConfig] {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let configs = try? decoder.decode([TunnelConfig].self, from: data) else {
            return []
        }
        return configs
    }

    func save(_ tunnels: [TunnelConfig]) {
        guard let data = try? encoder.encode(tunnels) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    // MARK: - Export / Import

    func exportURL() throws -> URL {
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpenTunnel-export-\(Date().timeIntervalSince1970).json")
        let configs = load()
        let data = try encoder.encode(configs)
        try data.write(to: tmpURL)
        return tmpURL
    }

    func importFrom(url: URL) throws -> [TunnelConfig] {
        let data = try Data(contentsOf: url)
        return try decoder.decode([TunnelConfig].self, from: data)
    }
}

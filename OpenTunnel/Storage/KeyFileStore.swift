import Foundation

/// Manages persistent copies of SSH private keys inside App Support.
/// Keys are copied here at file-selection time (while the user grant is active).
enum KeyFileStore {
    private static var keysDir: URL {
        let support = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!
            .appendingPathComponent("OpenTunnel/keys", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: support, withIntermediateDirectories: true
        )
        return support
    }

    /// Copies the key file from `sourceURL` into App Support with chmod 600.
    /// Returns the stored path on success, nil on failure.
    @discardableResult
    static func copyKey(from sourceURL: URL) -> String? {
        let destURL = keysDir.appendingPathComponent(
            "key_\(UUID().uuidString)_\(sourceURL.lastPathComponent)"
        )
        do {
            try? FileManager.default.removeItem(at: destURL)
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o600],
                ofItemAtPath: destURL.path
            )
            return destURL.path
        } catch {
            print("[KeyFileStore] copy failed: \(error)")
            return nil
        }
    }

    /// Ensures an already-stored key has correct 600 permissions before use.
    static func ensurePermissions(at path: String) {
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: path
        )
    }

    /// Deletes a stored key copy.
    static func delete(at path: String) {
        try? FileManager.default.removeItem(atPath: path)
    }
}

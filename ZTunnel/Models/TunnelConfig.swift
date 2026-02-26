import Foundation
import Combine

// MARK: - Tunnel Status

enum TunnelStatus: Equatable {
    case disconnected
    case connecting
    case connected
    case error(String)

    var displayText: String {
        switch self {
        case .disconnected: return "已断开"
        case .connecting:   return "连接中…"
        case .connected:    return "已连接"
        case .error(let msg): return "错误: \(msg)"
        }
    }

    var isActive: Bool {
        self == .connected || self == .connecting
    }

    static func == (lhs: TunnelStatus, rhs: TunnelStatus) -> Bool {
        switch (lhs, rhs) {
        case (.disconnected, .disconnected): return true
        case (.connecting, .connecting):     return true
        case (.connected, .connected):       return true
        case (.error(let a), .error(let b)): return a == b
        default: return false
        }
    }
}

// MARK: - Auth Method

enum AuthMethod: String, Codable, CaseIterable, Identifiable {
    case password     = "密码"
    case privateKey   = "私钥文件"
    case keychain     = "钥匙串"

    var id: String { rawValue }
}

// MARK: - Tunnel Configuration

struct TunnelConfig: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String = ""

    // SSH 跳板机参数
    var host: String = ""
    var port: Int = 22
    var username: String = ""
    var authMethod: AuthMethod = .password
    var privateKeyPath: String = ""          // 私钥路径（authMethod == .privateKey）
    var useKeychain: Bool = false             // 从钥匙串读取密码

    // 动态端口转发（SOCKS5 代理）
    var localPort: Int = 1080                // -D 本地监听端口
    var bindAddress: String = "127.0.0.1"   // 默认只绑定回环

    // 可选：多跳代理链（ProxyJump）
    var proxyJump: String = ""              // SSH ProxyJump 参数

    // 选项
    var connectOnLaunch: Bool = false        // 启动时自动连接
    var autoReconnect: Bool = true
    var reconnectDelay: Int = 5             // 秒
    var serverAliveInterval: Int = 30
    var serverAliveCountMax: Int = 3
    var compression: Bool = false
    var strictHostKeyChecking: Bool = false  // 跳过主机密钥验证（不推荐生产环境）
    var extraArgs: String = ""              // 附加 SSH 参数

    // 运行时状态（不持久化）
    var status: TunnelStatus = .disconnected

    // --- Codable 排除 status ---
    enum CodingKeys: String, CodingKey {
        case id, name, host, port, username, authMethod,
             privateKeyPath, useKeychain,
             localPort, bindAddress, proxyJump,
             connectOnLaunch,
             autoReconnect, reconnectDelay,
             serverAliveInterval, serverAliveCountMax,
             compression, strictHostKeyChecking, extraArgs
    }

    // MARK: - Computed

    /// 生成完整 SSH 命令参数数组
    /// - Parameter privateKeyOverride: 若提供，用此路径替代 privateKeyPath（临时副本）
    func buildSSHArguments(privateKeyOverride: String? = nil) -> [String] {
        var args: [String] = []

        // 不分配伪终端
        args += ["-N"]

        // 动态端口转发
        args += ["-D", "\(bindAddress):\(localPort)"]

        // KeepAlive
        args += ["-o", "ServerAliveInterval=\(serverAliveInterval)"]
        args += ["-o", "ServerAliveCountMax=\(serverAliveCountMax)"]

        // 严格主机密钥
        if strictHostKeyChecking {
            args += ["-o", "StrictHostKeyChecking=yes"]
        } else {
            args += ["-o", "StrictHostKeyChecking=no"]
        }

        // 压缩
        if compression {
            args += ["-C"]
        }

        // 私钥路径（优先使用 override，即临时副本）
        let keyPath = privateKeyOverride ?? (privateKeyPath.isEmpty ? nil : (privateKeyPath as NSString).expandingTildeInPath)
        if authMethod == .privateKey, let kp = keyPath {
            args += ["-i", kp]
            args += ["-o", "IdentitiesOnly=yes"]
        }

        // ProxyJump
        if !proxyJump.isEmpty {
            args += ["-J", proxyJump]
        }

        // 自定义端口
        args += ["-p", "\(port)"]

        // 附加参数（按空格拆分）
        if !extraArgs.isEmpty {
            args += extraArgs.split(separator: " ").map(String.init)
        }

        // 目标主机
        args += ["\(username)@\(host)"]

        return args
    }

    var connectionString: String {
        "\(username)@\(host):\(port)"
    }

    var socksAddress: String {
        "socks5://\(bindAddress):\(localPort)"
    }
}

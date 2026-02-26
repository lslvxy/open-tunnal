# OpenTunnel

一款运行在 macOS 菜单栏的 SSH 隧道管理工具，支持多个 SSH 跳板机的动态端口转发（SOCKS5），灵感来源于 Core Tunnel。

---

## 功能特性

- **菜单栏常驻**：不占用 Dock 栏，点击图标快速查看隧道状态
- **多隧道并发**：每条隧道独立进程管理，互不影响
- **动态端口转发**：通过 `ssh -N -D` 建立 SOCKS5 代理
- **多跳跳板机**：支持配置多个 SSH 跳板机（Jump Hosts）
- **多种认证方式**：密码、SSH 私钥、Keychain 存储密码
- **启动自动连接**：为每条隧道单独设置"启动时自动连接"
- **自动重连**：进程异常退出后按配置间隔自动重试
- **日志面板**：实时查看每条隧道的 SSH 输出
- **配置导入/导出**：JSON 格式，方便备份与迁移
- **开机自启动**：通过 `SMAppService` 注册 Launch Agent（macOS 13+）

---

## 系统要求

| 项目 | 要求 |
|---|---|
| macOS | 13.0 Ventura 及以上 |
| Xcode | 15.0 及以上（编译用） |
| 架构 | Apple Silicon / Intel 均支持 |

---

## 编译与运行

```bash
# 克隆项目
git clone <repo-url>
cd OpenTunnel

# 用 Xcode 打开
open OpenTunnel.xcodeproj
```

在 Xcode 中：
1. 选择 **OpenTunnel** scheme
2. **⇧⌘K** 清理构建
3. **⌘R** 运行

> **注意**：App Sandbox 已禁用，以允许 SSH 子进程正常运行。首次运行时 macOS 可能提示网络权限，请允许。

---

## 打包 DMG（无开发者证书）

### 第一步：在 Xcode 中构建 Release 产物

1. 在 Xcode 顶部菜单选择目标设备为 **"My Mac"**
2. 菜单栏 **Product → Archive**（会自动切换为 Release 配置编译）
3. 归档完成后 Organizer 窗口自动打开，右键归档记录 → **Show in Finder**，找到 `.xcarchive` 文件
4. 右键 `.xcarchive → 显示包内容`，进入 `Products/Applications/`，将 **OpenTunnel.app** 复制出来备用

也可以直接用命令行编译：

```bash
cd ~/PersonalSpace/OpenTunnel

xcodebuild \
  -project OpenTunnel.xcodeproj \
  -scheme OpenTunnel \
  -configuration Release \
  -archivePath build/OpenTunnel.xcarchive \
  archive \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO

# 取出 .app
cp -R build/OpenTunnel.xcarchive/Products/Applications/OpenTunnel.app build/
```

---

### 第二步：制作 DMG

#### 方法 A — 使用系统自带 `hdiutil`（无需额外依赖）

```bash
# 创建一个临时文件夹作为 DMG 内容
mkdir -p build/dmg
cp -R build/OpenTunnel.app build/dmg/

# 创建"Applications 快捷方式"方便用户拖拽安装
ln -s /Applications build/dmg/Applications

# 打包成 DMG
hdiutil create \
  -volname "OpenTunnel" \
  -srcfolder build/dmg \
  -ov \
  -format UDZO \
  build/OpenTunnel.dmg

echo "✅ DMG 生成：build/OpenTunnel.dmg"
```

#### 方法 B — 使用 `create-dmg`（生成带背景图的精美 DMG）

```bash
# 安装（需要 Homebrew）
brew install create-dmg

create-dmg \
  --volname "OpenTunnel" \
  --window-size 540 380 \
  --icon-size 128 \
  --icon "OpenTunnel.app" 130 160 \
  --hide-extension "OpenTunnel.app" \
  --app-drop-link 400 160 \
  "build/OpenTunnel.dmg" \
  "build/OpenTunnel.app"
```

---

### 第三步：移除隔离属性（可选，分发给他人前处理）

未经苹果公证的应用在分发时，macOS 会在 DMG 上打上 `com.apple.quarantine` 标记。可在打包前对 .app 执行：

```bash
xattr -cr build/OpenTunnel.app
```

这样用户收到 DMG 后首次打开时被拦截的概率更低。

---

### 用户安装说明（无开发者证书版本）

分发 `OpenTunnel.dmg` 给用户后，用户需要按以下步骤操作：

#### 安装步骤

1. 打开 `OpenTunnel.dmg`
2. 将 **OpenTunnel.app** 拖入 **Applications** 文件夹

#### 首次运行 — 绕过 Gatekeeper

由于应用未经苹果签名，macOS 默认会阻止运行。有以下两种方式：

**方式一：右键打开（推荐普通用户）**

1. 在 Finder 中找到 `OpenTunnel.app`
2. **按住 Control 键**，单击应用图标
3. 在弹出菜单中选择 **"打开"**
4. 弹出警告对话框后，再次点击 **"打开"**

> 仅需第一次这样操作，之后双击即可正常启动。

**方式二：终端命令（适合技术用户）**

```bash
# 移除系统对该应用的隔离标记
xattr -cr /Applications/OpenTunnel.app

# 之后直接双击即可运行
```

**方式三：系统设置中临时允许**

1. 尝试双击运行，收到"无法打开"提示后
2. 打开 **系统设置 → 隐私与安全性**
3. 在页面底部找到被拦截的应用提示，点击 **"仍然打开"**

---

### 版本分发建议

| 场景 | 建议 |
|---|---|
| 个人使用 | 直接从 Xcode 运行或拖入 Applications，无需 DMG |
| 小范围分发 | 用 `hdiutil` 打 DMG，附上上述安装说明 |
| 公开发布 | 注册苹果开发者账号（$99/年），进行代码签名 + 公证（`notarytool`），用户可直接双击运行 |

---

## 使用手册

### 1. 主界面

点击菜单栏的 **⚡️盾牌**图标可展开快捷面板，点击"打开主窗口"进入完整管理界面。

主界面分为左右两栏：
- **左栏**：隧道列表，显示名称、状态指示灯（绿色已连接 / 灰色已断开 / 红色错误）
- **右栏**：选中隧道的详情与控制

---

### 2. 添加隧道

点击左栏底部 **＋** 按钮，填写以下信息：

#### 基本信息

| 字段 | 说明 |
|---|---|
| 名称 | 隧道的显示名称，任意填写 |
| 服务器地址 | 最终目标 SSH 服务器的主机名或 IP |
| 端口 | SSH 端口，默认 22 |
| 用户名 | SSH 登录用户名 |
| 本地端口 | SOCKS5 代理监听的本地端口（如 1080） |

#### 认证方式

| 方式 | 说明 |
|---|---|
| 密码 | 直接填写 SSH 密码（通过 `SSH_ASKPASS` 传递给 ssh） |
| 私钥 | 点击"浏览…"选择本机的私钥文件，文件会在选择时自动复制到应用沙盒目录 |
| Keychain | 首次填写密码后保存至系统 Keychain，之后无需再次输入 |

#### 跳板机（Jump Hosts）

在"跳板机"区域点击 **＋** 添加一或多个中间跳板机，每个跳板机可配置：

- 主机地址 / 端口 / 用户名
- 独立的认证方式（私钥 / 密码）

SSH 连接链路：`本机 → 跳板机1 → 跳板机2 → … → 目标服务器`

#### 高级选项

| 选项 | 说明 |
|---|---|
| 启动时自动连接 | App 启动后自动建立此隧道 |
| 自动重连 | 断线后是否自动重试 |
| 重连间隔（秒） | 自动重连的等待时间，默认 5 秒 |
| 绑定地址 | SOCKS5 监听地址，默认 `127.0.0.1` |
| 额外 SSH 参数 | 追加到 ssh 命令行的自定义参数 |

---

### 3. 连接 / 断开隧道

- **详情面板**：点击"连接" / "断开"按钮
- **菜单栏快捷面板**：直接点击对应隧道的开关

连接后，在系统网络代理设置中将 SOCKS5 代理指向 `127.0.0.1:<本地端口>` 即可使用。

---

### 4. 日志查看

在详情面板点击"查看日志"，可实时查看该隧道 SSH 进程的 stderr 输出，便于排查连接问题。

---

### 5. 导入 / 导出配置

在主界面工具栏选择 **导出** / **导入**，配置以 JSON 格式保存，包含所有隧道信息（密码除外，密码存储在 Keychain 中）。

---

### 6. 设置

打开 **设置（⌘,）** 可配置：

- **开机自启动**：使用 `SMAppService` 注册为 Launch Agent

---

## 项目架构

```
OpenTunnel.xcodeproj
└── OpenTunnel/
    ├── OpenTunnelApp.swift        # @main 入口，定义 WindowGroup 与 Settings 场景
    ├── AppDelegate.swift          # NSStatusItem 菜单栏图标、NSPopover、窗口管理
    │
    ├── Models/
    │   └── TunnelConfig.swift     # 数据模型，包含 buildSSHArguments() 命令构造
    │
    ├── Managers/
    │   ├── TunnelManager.swift    # 多隧道调度器（ObservableObject），管理所有 SSHTunnelProcess
    │   ├── SSHTunnelProcess.swift # 单条隧道生命周期：启动 / 停止 / 自动重连 / 日志捕获
    │   ├── KeychainManager.swift  # Security.framework 封装，读写 kSecClassGenericPassword
    │   └── WindowBridge.swift     # SwiftUI openWindow ↔ AppKit 的单例桥接
    │
    ├── Storage/
    │   ├── TunnelStore.swift      # JSON 持久化（~/Library/Application Support/OpenTunnel/tunnels.json）
    │   └── KeyFileStore.swift     # 私钥文件管理（选择时立即复制到沙盒，规避权限问题）
    │
    ├── Views/
    │   ├── ContentView.swift      # 主窗口 NavigationSplitView
    │   ├── TunnelRowView.swift    # 隧道列表行（状态指示灯 + 名称）
    │   ├── TunnelDetailView.swift # 隧道详情面板（连接/断开控制）
    │   ├── TunnelEditView.swift   # 添加 / 编辑隧道表单
    │   ├── MenuBarView.swift      # 菜单栏弹出面板内容
    │   ├── LogPanelView.swift     # 实时日志面板
    │   └── SettingsView.swift     # 应用设置（开机自启）
    │
    └── Resources/
        ├── Assets.xcassets        # 图标资源
        ├── Info.plist             # LSUIElement=true（隐藏 Dock 图标）
        └── OpenTunnel.entitlements # App Sandbox 禁用，网络客户端权限开启
```

### 核心数据流

```
TunnelStore (持久化)
    ↕ load / save
TunnelManager (ObservableObject)
    ├── 管理 [TunnelConfig]
    └── 为每条 config 持有一个 SSHTunnelProcess
            ├── 调用 /usr/bin/ssh 以 Process() 启动子进程
            ├── 通过 Pipe 捕获 stderr → 发布至日志流
            └── terminationHandler → 触发自动重连逻辑

Views (SwiftUI) 通过 @EnvironmentObject 订阅 TunnelManager
AppDelegate (AppKit) 通过 WindowBridge 打开 SwiftUI 主窗口
```

### 私钥安全策略

macOS 沙盒限制了跨会话的文件访问权限。OpenTunnel 采用**选择时立即复制**的策略：

1. 用户在 `NSOpenPanel` 中选择私钥文件
2. `KeyFileStore.copyKey(from:)` 在 `NSOpenPanel` 授权窗口仍活跃时立即将文件复制到 `~/Library/Application Support/OpenTunnel/keys/`
3. 后续每次连接直接读取沙盒内的副本，不再依赖原始路径

---

## 数据存储位置

| 内容 | 路径 |
|---|---|
| 隧道配置 | `~/Library/Application Support/OpenTunnel/tunnels.json` |
| 私钥副本 | `~/Library/Application Support/OpenTunnel/keys/` |
| SSH 密码 | 系统 Keychain（服务名：`com.opentunnel.ssh`） |

---

## 常见问题

**Q: 连接后没有流量走代理？**  
A: 需要手动在系统"网络"设置中启用 SOCKS5 代理（`127.0.0.1:<本地端口>`），或在浏览器/应用中单独配置代理。

**Q: 提示"Operation not permitted"？**  
A: 通常是私钥文件的权限问题。请在编辑界面重新选择私钥文件，OpenTunnel 会复制一份并设置正确权限（600）。

**Q: 应用重启后隧道没有自动连接？**  
A: 请在编辑界面的"高级"区域开启"启动时自动连接"开关。

**Q: 日志显示 `Host key verification failed`？**  
A: 需要先在终端手动 SSH 一次该服务器以信任其 Host Key，写入 `~/.ssh/known_hosts`。

---

## License

MIT

# Cocos Player —— Cocos Creator 真机调试壳（iOS IPA）

一个类似 LayaAir Native 真机调试的 iOS 工具：在手机上输入电脑里 Cocos Creator 的**预览地址**，即可全屏运行你的 Cocos 项目（Web 预览模式），并内置控制台日志，方便真机调试。

> Cocos Creator 官方支持手机扫码 / 手机浏览器访问预览地址，本项目是这套流程的「常驻 App 壳」版本：自动补全端口、记住地址、内置控制台，不用每次开浏览器。

## 工作原理

1. Cocos Creator 点击「预览」后，编辑器会在电脑上启动一个本地 HTTP 服务，**默认端口 7456**（编辑器工具栏左侧显示的就是 `http://<电脑局域网IP>:7456`，鼠标悬停可见二维码）。
2. 手机与电脑连入同一 Wi-Fi。
3. 本 App 用 WKWebView 加载该地址，等价于手机浏览器打开游戏页面，并额外采集 console 日志。

## 功能

- **地址智能补全**：输入 `192.168.1.100` 自动补 `http://` 与默认端口 `7456`
- **历史记录**：保存最近 8 条地址，一键重连上次地址
- **屏幕方向**：主页可设「自动 / 竖屏 / 横屏」作为默认方向，进入游戏**自动生效**；游戏内工具条也能临时切换，且会**按地址记住**，下次打开同一项目直接沿用，无需重复操作（横屏下左右握持均可）
- **屏幕常亮**：进入游戏即关闭自动锁屏与熄屏，退出时恢复；工具条太阳图标可随时开关
- **工具条自由拖动**：顶部工具条（含收起后的圆钮）可拖到屏幕任意位置，位置自动记忆，双击复位到顶部中间
- **全屏运行** + 加载进度条 + 连接失败提示/重试
- **内置控制台**：采集页面 `console.log / info / warn / error` 与未捕获异常（真机上的「开发者工具」）
- iOS 16.4+ 可用 Mac Safari「网页检查器」直接调试 WebView

## 目录结构

```
CocosPlayer/
├── project.yml                       # XcodeGen 工程定义（应用名/BundleID 在这里改）
├── scripts/build.sh                  # 一键构建脚本（macOS / GitHub Actions 通用）
├── .github/workflows/build-ipa.yml   # 云端构建 IPA（无需 Mac）
├── design/icon-source.jpeg           # 图标原始素材
├── Sources/                          # Swift 源码
│   ├── CocosPlayerApp.swift
│   ├── HomeView.swift                # 地址输入页
│   ├── GameView.swift                # 全屏游戏页 + 顶栏/控制台入口
│   ├── GameWebView.swift             # WKWebView 封装
│   ├── ConsoleView.swift             # 控制台日志页
│   ├── Models.swift                  # 地址解析/历史/日志模型/JS 注入
│   └── Assets.xcassets               # 应用图标
└── README.md
```

## 使用步骤（拿到地址）

1. Cocos Creator 打开项目，点击工具栏「预览」按钮（浏览器平台）。
2. 记下编辑器工具栏左侧显示的 `IP:7456` 地址；或鼠标悬停扫二维码，二维码内容就是该地址。
3. 手机与电脑连接**同一 Wi-Fi**；Windows 防火墙放行端口（管理员 PowerShell）：

   ```powershell
   netsh advfirewall firewall add rule name="Cocos7456" dir=in action=allow protocol=TCP localport=7456
   ```

4. 先用手机 Safari 打开 `http://<电脑IP>:7456` 验证游戏能出来，再在本 App 里输入该地址（不要输 `localhost`，手机上指代的是手机自己）。
5. 首次连接时 iOS 会弹「本地网络」权限，必须点**允许**。
6. 地址 IP 不对？Creator 菜单 → 偏好设置 → 通用设置 → 选择本机预览 IP。

## 三条构建 / 安装路线

> IPA 只能在 macOS/Xcode 环境编译。没 Mac 就走路线 A（GitHub 云端免费 macOS 构建机）。

### 路线 A：没有 Mac —— GitHub Actions 云端构建 + Sideloadly 安装（推荐）

1. 把本目录上传到 GitHub 仓库（公开仓库免费无限构建时长；私有仓库注意免费额度）。
2. 仓库页 → **Actions** → 「构建 iOS 调试工具 IPA」→ **Run workflow**。
3. 等 2~3 分钟构建完成，下载产物 `CocosPlayer-unsigned-ipa`（未签名 IPA）。
4. 电脑装 **Sideloadly**（sideloadly.io，Windows 需另装**官网网页版** iTunes 与 iCloud，不要用 Microsoft Store 版），连接 iPhone。
5. 把 IPA 拖入 Sideloadly，填入**你自己的 Apple ID**（免费即可）→ Start，签名并安装到手机。
6. 免费 Apple ID 签名 **7 天过期**（同时最多装 3 个侧载 App），到期用 Sideloadly 重新签名安装即可；付费开发者账号（$99/年）有效期一年。
7. 首次打开若提示不受信任：设置 → 通用 → VPN 与设备管理 → 信任你的开发者证书。

**想要手机 Safari 直接下载的链接？** 构建完成后：仓库右侧 **Releases** → **Create a new release** → Tag 填 `v1.0.0` → 把下载的 IPA 拖进附件区 → **Publish release**，即可得到形如
`https://github.com/你的用户名/仓库名/releases/download/v1.0.0/CocosPlayer-unsigned.ipa`
的直链，iPhone 用 Safari 打开即可下载。需要全自动（含建仓/构建/发布）时，可用 GitHub Token 走 API 完成。

备选：**AltStore + AltServer**（同一 Wi-Fi 下可自动续签）；爱思助手等第三方企业证书签名有随时被吊销的风险，谨慎使用。

### 路线 B：有 Mac + Xcode

```bash
# 1. 进入项目目录，一键构建（脚本会自动 brew install xcodegen）
bash scripts/build.sh                     # 产出未签名 dist/CocosPlayer-unsigned.ipa
# 2. 有开发者账号则自动签名（TeamID 在 Xcode → Signing 里看）
DEVELOPMENT_TEAM=你的TeamID bash scripts/build.sh   # 产出 dist/CocosPlayer-signed.ipa
```

- 免费 Apple ID：Xcode 登录后直接用 Xcode 把工程跑到真机（7 天）。
- 付费账号：签名有效期一年，可改 Release 配置走 TestFlight / 上架。

### 路线 C：设备支持 TrollStore 时

若你的 iPhone/iOS 版本在 TrollStore 支持范围内（以官方支持列表为准），下载未签名 IPA 直接永久安装，无需 Apple ID。

## 修改应用名 / Bundle ID

编辑 `project.yml`：

- 应用名：`CFBundleDisplayName`
- Bundle ID：`PRODUCT_BUNDLE_IDENTIFIER`（不同 Apple ID 侧载时改成唯一值，如 `com.你的名字.cocosplayer`，避免 App ID 冲突）

改完重新跑构建即可。

## 常见问题

| 现象 | 处理 |
| --- | --- |
| 连不上 / 超时 | 确认同一 Wi-Fi、防火墙放行 7456、IP 正确；先用手机 Safari 打开同一地址验证 |
| 白屏 | 预览服务是否还在运行；Creator 3.x Web 预览需要 WebGL2（iOS 15+ 默认支持） |
| iOS 弹「本地网络」权限 | 必须允许，否则无法访问局域网 |
| 提示 App 无法验证 | 免费签名 7 天过期，用 Sideloadly 重新签名安装 |
| 控制台没日志 | 控制台只采集页面加载后新产生的日志，重载页面再试 |

## 适用范围与合规

- 本工具适用于 **Web（浏览器）预览**调试；若项目发布平台是原生 iOS/Android，请用 Creator 构建原生工程调试（原生 JSB 调试走 Creator 官方 DevTools 通道，与本壳无关）。
- 仅限开发者本人真机调试使用；免费 Apple ID 侧载遵循 Apple 开发者条款（7 天有效期）。

## v1.2.0 网络状态监听

原生实现（`Sources/NetworkMonitor.swift`），能监听：

| 情况 | 检测方式 |
| --- | --- |
| 关闭网络 / 断网 | `NWPathMonitor` 路径状态 |
| WiFi ↔ 蜂窝切换 | `NWPathMonitor` 接口类型 |
| 4G ↔ 5G 切换 | `CTTelephonyNetworkInfo` 制式变化 |
| 有信号但上不了网 | 路径显示已连接，但公网探测失败 |

> iOS 沙盒不允许第三方 App 开关 WiFi/蜂窝或切换 4G/5G，App 只能**监听**，系统设置里手动改。

### 游戏侧接入（Cocos 项目里）

网络变化会注入到页面，游戏里可以直接监听：

```js
window.addEventListener('cocosplayer:network', function (e) {
    var n = e.detail;   // { kind, kindLabel, radio, quality, fakeOnline, expensive, publicReachable, editorReachable, timestamp }
    console.log('[net]', n.kindLabel, n.quality);
    if (n.fakeOnline) {
        // 有信号但上不了网
    }
    if (n.kind === 'offline') {
        // 断网
    }
});

// 也可以随时主动查询当前快照
var snapshot = window.__cocosPlayerNetwork;
```

`quality` 三种取值：`可上网` / `仅局域网` / `连上但上不了网`。

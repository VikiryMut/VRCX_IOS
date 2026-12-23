# VRCX-iOS

VRCX 的 iOS 原生移植（M0 骨架）：保留「好友与社交」+「世界与实例」。

> 工作名，不要用这个名字上架。VRCX 代码是 MIT，但 VRCX/VRChat 的品牌与图标不属于 MIT。

---

## 先说清楚：只有 iPhone 怎么开发原生 iOS

原生 iOS 不能在 iPhone 上单独编译。你需要一台能跑 Xcode 的 macOS，或者用云端 macOS。你现在的 Windows 电脑 + GitHub 就够：

```
Windows：写代码 / push GitHub
GitHub Actions：macOS runner 跑 xcodebuild
产物：VRCXApp.ipa
iPhone：Sideloadly / AltStore 签名安装，或 TestFlight
```

### 方案 A：免费自用（7 天签名）

需要：Windows 电脑、iPhone、免费 Apple ID、GitHub 账号。

0. 装 Git（当前这台机器没有 `git`）：

   ```powershell
   winget install --id Git.Git -e
   ```

   或者用 GitHub Desktop 图形界面。

1. 把本目录推到 GitHub 仓库：

   ```powershell
   cd VRCX-iOS
   git init -b main
   git add -A
   git commit -m "M0: VRCX iOS client"
   git remote add origin https://github.com/<你的用户名>/<仓库名>.git
   git push -u origin main
   ```

2. 打开仓库的 **Actions → iOS Build → Run workflow**。
3. 构建完成后下载 artifact `VRCXApp-ipa`。
4. Windows 安装 [Sideloadly](https://sideloadly.io/) 或 [AltStore](https://altstore.io/)。
5. iPhone 用数据线连 Windows，把 `VRCXApp.ipa` 拖进 Sideloadly，输入 Apple ID 签名安装。
6. iPhone 设置 → 通用 → VPN 与设备管理 → 信任你的开发者证书。
7. 免费签名 **7 天过期**，到期用 Sideloadly 重新签一次；最多同时装 3 个自签 App。

### 方案 B：TestFlight（需要付费开发者账号）

需要：Apple Developer Program（$99/年）、App Store Connect 权限。

1. 在 Apple Developer 后台创建 App ID（Bundle ID 改成你自己的，例如 `com.yourname.vrcxios`）。
2. App Store Connect 创建 App。
3. 创建 App Store Connect API Key、iOS Distribution 证书和 Provisioning Profile。
4. 把这些存进 GitHub Secrets，用 `xcodebuild -exportArchive` 或 fastlane 上传。
5. 在 App Store Connect 里把 build 加到 TestFlight，邀请自己/朋友测试。

> TestFlight 版本 90 天有效，不需要 App Store 审核（外部测试需要 Beta App Review）。

### 如果你没有 GitHub / Apple ID

那就只能换路线：

- **PWA / Web App**：用 Safari 打开、添加到主屏幕，不需要 Mac；但 VRChat API 的 CORS 和 Cookie 需要后端代理，安全性和体验都要打折。
- **借一台 Mac**：只用来做首次签名/真机调试，之后仍可用 Xcode Cloud。
- **找人代构建**：把仓库给对方，让对方出 IPA。

---

## 当前代码包含什么（M0）

- 登录：账号密码 + 两步验证（验证器 App / 邮箱验证码 / 恢复码）
- 会话：Cookie 存 Keychain，启动自动恢复
- 离线：最后一次的好友/世界/通知缓存到本地，断网时先显示缓存
- 好友：列表（在线/离线，自动翻页超过 100 人）、搜索、详情、共同好友、邀请到我所在实例、**本地备注**、删除好友
- 世界：搜索、详情、**本地收藏**、复制 ID、跳转 VRChat 网站
- 实例：从好友当前位置查看实例详情、跳转 VRChat 启动页
- 通知：列表、标记已读、接受好友请求、忽略/隐藏
- 状态：更改 VRChat 状态与状态描述
- 动态：好友上线/下线/换世界的前台 Pipeline 事件
- 设置：当前账号、退出登录、关于
- 构建：XcodeGen 工程 + GitHub Actions macOS 构建

## 手机兼容性

- 当前是 **iPhone-only**（`TARGETED_DEVICE_FAMILY = 1`），最低 iOS 16.0；支持 iPhone 8 / 8 Plus / X 及之后的机型（含 iPhone SE 第 2 代、iPhone XR）。
- 竖屏/横屏都支持；使用系统 `List` / `NavigationStack`，自动适配安全区、灵动岛和不同屏幕尺寸。
- 使用系统字体与 Dynamic Type；深色模式跟随系统。
- 不包含 iPad 专用分栏；iPad 上以 iPhone 兼容模式运行。
- VRChat 官方 API 需要网络；登录失败、限流、会话过期会在 App 内弹窗提示。

## 真机验收清单

装到 iPhone 后按这个顺序验证：

1. 登录：错误密码有明确提示；TOTP / 邮箱验证码 / 恢复码都能进入。
2. 好友：超过 100 人时能翻页加载；在线/离线分组正确；下拉刷新、搜索、详情可用。
3. 社交：好友详情能加载共同好友、保存备注；能邀请到当前实例；通知能接受好友请求/忽略。
4. 世界：搜索、详情、收藏后能在“收藏”分栏看到、复制 ID、跳转 VRChat 可用。
5. 实例：从好友详情打开实例详情，启动页链接可点。
6. 离线：断网重启，先显示上次缓存，并弹出网络错误。
7. 兼容：iPhone SE 小屏、横屏、深色模式、系统大字体下不遮挡、不崩溃。
8. 退出登录后缓存和 Cookie 都清空，重新登录正常。

## 还没做（后续里程碑）

- GRDB 数据库、FTS 搜索（当前是 UserDefaults 轻量缓存）
- 好友本地收藏分组、通知过滤
- 实例内玩家列表（受 Photon 限制）
- 图片缓存（Nuke）、头像占位、下拉刷新优化
- 后台 BGTask + 本地通知
- 中英文本地化、VoiceOver、iPad 分栏
- 单元测试 / UI 测试
- TestFlight 上传 workflow

---

## 目录

```
VRCX-iOS/
├─ VRCXCore/                 # Swift Package：API / 认证 / Pipeline / 模型
│  ├─ Package.swift
│  └─ Sources/VRCXCore/
│     ├─ Models.swift
│     ├─ KeychainStore.swift
│     ├─ CookieStore.swift
│     ├─ VRChatAPI.swift
│     └─ PipelineClient.swift
├─ VRCXApp/                  # SwiftUI App
│  ├─ Assets.xcassets
│  ├─ Info.plist
│  ├─ PrivacyInfo.xcprivacy
│  ├─ VRCXApp.swift
│  ├─ AppSession.swift
│  ├─ CacheStore.swift
│  ├─ EmptyStateView.swift
│  ├─ RootView.swift
│  ├─ AuthViews.swift
│  ├─ MainTabView.swift
│  ├─ FriendsViews.swift
│  ├─ WorldViews.swift
│  ├─ InstanceView.swift
│  ├─ NotificationsView.swift
│  ├─ StatusEditorView.swift
│  ├─ FeedView.swift
│  └─ SettingsView.swift
├─ project.yml               # XcodeGen 工程描述
└─ .github/workflows/
   ├─ ios.yml                # macOS 构建 + 未签名 IPA
   └─ core-tests.yml         # VRCXCore 的 swift test
```

## 本地构建（如果你以后有 Mac）

```bash
brew install xcodegen
cd VRCX-iOS
xcodegen generate
open VRCXApp.xcodeproj
```

选择自己的 Team，连真机运行。

## 云端构建（当前推荐）

推送到 GitHub 后，Actions 会自动跑；也可以手动 `Run workflow`。产物是**未签名 IPA**，用 Sideloadly/AltStore 签名后安装。

仓库里有两个 workflow：

- **iOS Build**：生成 `VRCXApp.ipa`。
- **Core Tests**：在 macOS runner 上执行 `swift test --package-path VRCXCore`，至少能先验证 API/模型层能通过类型检查与单元测试。

如果 GitHub Actions 的 macOS runner 排队很久，可以换 `macos-26` / `macos-15-intel` 等标签；当前 workflow 默认用 `macos-26`。

## 备选：Codemagic 构建（GitHub macOS runner 排队时）

GitHub Actions 的 Linux runner 可以正常跑，但如果 macOS runner 一直 `queued`，可以用 Codemagic 的免费 macOS 机器构建：

1. 打开 <https://codemagic.io>，用 GitHub 账号登录
2. **Add application** → 选择 `VikiryMut/VRCX_IOS`
3. 构建配置选 **codemagic.yaml**，workflow 选 `ios-unsigned`
4. 点 **Start new build**
5. 构建完成后在 Artifacts 下载 `VRCXApp.ipa`
6. 用 Sideloadly 签名安装

`codemagic.yaml` 里的流程和 GitHub Actions 一样：`xcodegen generate` → `xcodebuild`（关闭签名）→ 打包 `Payload/VRCXApp.app` → `VRCXApp.ipa`。Codemagic 免费额度有限，但足够跑一次 M0 构建。

## 常见构建问题

| 报错 | 处理 |
|---|---|
| `xcodegen: command not found` | `brew install xcodegen`（CI 里已经装了） |
| `No such module 'VRCXCore'` | 先 `xcodegen generate`；确认 `project.yml` 里 `packages.VRCXCore.path` 指向 `VRCXCore` |
| `Info.plist` 找不到 | 确认 `VRCXApp/Info.plist` 存在；`project.yml` 已用 `INFOPLIST_FILE` 指向它 |
| `Signing for "VRCXApp" requires a development team` | 本地 Xcode 里选自己的 Team；CI 用 `CODE_SIGNING_ALLOWED=NO`，不需要 |
| `Actor-isolated ...` / `Sendable` 错误 | 把第一条完整 `error:` 发我，按 Swift 6 并发规则改 |
| 登录 401 | 检查账号是否开了 2FA、Cookie 是否过期；重启 App 重新登录 |
| Actions 里 Xcode 版本不对 | 把 `runs-on` 改成 `macos-26`，并 `sudo xcode-select -s /Applications/Xcode_26.app` |

## 合规提醒

- VRCX 是 MIT：保留版权声明和 LICENSE；本仓库的 `About` 里要写。
- 不要用 VRCX 的图标/名称上架；用你自己的品牌，并在描述里写 “Unofficial client for VRChat, not affiliated with VRChat Inc. or the VRCX team.”
- 只调用 VRChat 官方 API，不做自动化刷取、批量邀请、绕过限流。
- 自用/TestFlight 风险较低；上 App Store 需要额外处理 4.2、5.2.1、1.2、5.1.1(v) 等条款。

## 下一步

1. 用 Sideloadly 把 `VRCXApp-unsigned.ipa` 签名并装到 iPhone（免费 Apple ID 即可，7 天有效）。
2. 登录成功后，确认好友列表、通知、世界搜索能刷新。
3. 再逐步加：好友分组、GRDB 数据库、后台刷新。

## 当前构建状态

2026-12-23，**Codemagic 的 macOS M2 机器已成功编译并产出未签名 IPA**：

- 构建耗时约 1 分 15 秒
- 产物：`VRCXApp.ipa`，约 462 KB
- 架构：arm64
- 最低系统：iOS 16.0
- 设备族：iPhone-only
- Bundle ID：`com.example.vrcxios`
- 已包含 `PrivacyInfo.xcprivacy` 和 App 图标

IPA 文件保存在本地 `dist/VRCXApp-unsigned.ipa`。

**还没有做真机安装和功能验证**。Sideloadly 签名需要你的 Apple ID 和一台连接的 iPhone；免费账号签名 7 天有效。

GitHub Actions 的 Ubuntu 诊断 job 正常，但 macOS runner 多次排队 15–18 分钟后被 GitHub 取消（runner 为空、0 steps），所以目前实际出包走的是 Codemagic。`ios.yml` / `core-tests.yml` 仍然保留，但已取消定时重试，只保留手动触发和 push 触发。

静态校验仍然有效：

- 21 个 Swift 文件用 tree-sitter 解析，0 个语法错误。
- `project.yml`、`ios.yml`、`Info.plist`、`PrivacyInfo.xcprivacy`、Asset Catalog 的 JSON 都能被对应解析器读取。
- App 图标已生成 1024×1024 的 iPhone 图标。

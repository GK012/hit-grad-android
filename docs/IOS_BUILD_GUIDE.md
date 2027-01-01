# 工大研助手 iOS v1.5.0 构建与安装指南

本仓库已完整包含可直接在 macOS / GitHub Actions 编译的 iOS 原生工程（`ios/`）：

- **Bundle ID**：`com.gongz.hitgrad`，应用显示名 `工大研助手`，最低系统 `iOS 15.0`
- **原生桥接**（`ios/Runner/AppDelegate.swift`）：
  - `getCookies` / `setCookie` / `clearAllCookies`：通过 `WKWebsiteDataStore.default().httpCookieStore` 与内置 `WKWebView` 实时同步教务 / 雨课堂 Cookie
  - `syncCalendar`：通过 `EventKit`（兼容 iOS 17+ `requestFullAccessToEvents` 与 iOS 15–16）将课表、考试、硕博 DDL 写入 iPhone 系统日历并防重
- **权限与安全配置**（`ios/Runner/Info.plist`）：已配置 `hit.edu.cn` ATS 例外、系统日历中文权限描述、`tel`/`mailto`/`iosamap`/`maps` URL Scheme 与 15 套无透明通道 AppIcon
- **iOS 专属适配**：高德 iOS / Apple Maps 导航、1×1 非挂起 `WKWebView` 校园卡后台流水轮询、iOS 原生右滑返回（`CardPageRoute`）、`PingFang SC` 字体回退、符合 Apple HIG 的隐私协议交互

## 一键在 GitHub Actions 云端打包 `.ipa`（无需 Mac）

由于本机 `gh` 登录凭据当前仅含 `repo` 权限（不含 `workflow` 权限），未能直接推送 `.github/workflows/`。醒来后任选以下一种方式即可在 4 分钟内产出 `HIT_Grad-1.5.0-ios-unsigned.ipa`：

### 方式 A：PowerShell 一行授权并触发（推荐）

```powershell
gh auth refresh -s workflow
cd D:\ANTIGRAVITY\HIT_Grad_Android
New-Item -ItemType Directory -Force .github\workflows | Out-Null
Copy-Item docs\ci\build-ios-ipa.yml .github\workflows\build-ios-ipa.yml
git add .github\workflows\build-ios-ipa.yml
git commit -m "ci: enable macOS iOS unsigned IPA workflow"
git push origin main
gh workflow run build-ios-ipa.yml -R GK012/hit-grad-android
```

### 方式 B：GitHub 网页端直接创建

1. 打开 `https://github.com/GK012/hit-grad-android` → **Actions** → **set up a workflow yourself**
2. 文件名改为 `build-ios-ipa.yml`，将 `docs/ci/build-ios-ipa.yml` 全文粘贴进去并 Commit
3. 点击 **Run workflow**，构建完成后下载 Artifact `HIT_Grad-ios-unsigned-ipa`

## iPhone 安装方式

- **无开发者账号（免费自签）**：使用 [SideStore](https://sidestore.io/) / [AltStore](https://altstore.io/) / 爱思助手导入 `HIT_Grad-1.5.0-ios-unsigned.ipa`
- **正式上架 App Store**：待工信部 App 备案号下发并开通 Apple Developer（$99/年）后，在 Xcode / GitHub Actions 配置 Distribution 证书与 Provisioning Profile 即可直接归档上传 TestFlight / App Store

# 多多密码管理器（LockPassManager）

一款面向家长的 **100% 纯本地离线 iOS / iPadOS 工具类 App**（SwiftUI，iOS 17+，零自建服务器、零第三方依赖、不索要任何邮箱账号或密码）。

## 解决什么场景？

手机和 iPad 日常通过面容 ID 解锁，孩子在生活学习中偶尔需要用到设备，不得不告知锁屏密码；为避免孩子事后偷偷长时间玩手机，家长需要经常更换锁屏密码。频繁改密容易记混或遗忘，本 App 帮助家长形成极简闭环：

1. **任务 1 · 设定提醒策略**：按设备设置周期提醒（每 7 / 14 / 30 天或自定义），并支持一键点击「刚给孩子用过 → 预约今晚提醒换密」。
2. **任务 2 · 一键生成密码**：加密随机生成密码，自动避开连续数字、重复数字、年份样式及最近 10 次历史密码；生成后先锁定为「待设置」状态，超大分组字体（如 `849 207`）同屏对照展示旧密码与新密码。
3. **任务 3 · 改完回到 App 确认再发邮件**：在系统「设置 → 面容 ID 与密码」改完后回到 App 点击确认生效，自动拉起 iOS 系统自带「邮件」App（已预填 1～2 个收件邮箱、可检索标题和**仅含最新密码**的正文），点一下「发送」留档；未配置系统邮件时自动提供系统分享与安全复制兜底。

## 隐私与防孩子偷看设计

- **严禁回退系统锁屏密码**：使用 `LAPolicy.deviceOwnerAuthenticationWithBiometrics`（仅限家长 Face ID / Touch ID）+ 独立 6 位 App 主密码（随机 32 字节盐 + 100,000 轮 SHA-256 哈希），即使孩子知道设备锁屏密码也打不开本 App。
- **切后台自动隐私模糊并立即上锁**，连续输错主密码 5 次触发递增冷却。
- **敏感数据全部存系统 Keychain**（`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`），本地元数据 JSON 启用 `.completeFileProtection`，不落盘明文密码。
- **防跨设备剪贴板泄漏**：复制密码使用 `UIPasteboard.Option.localOnly = true`（阻止通用剪贴板同步到孩子的 iPad）且默认 90 秒自动清空。

## 如何在 Xcode 运行并安装到自己的 iPhone / iPad

1. 双击打开根目录下的 `LockPassManager.xcodeproj`。
2. 选中左侧工程 `LockPassManager` → `TARGETS` → `LockPassManager` → `Signing & Capabilities`：
   - 勾选 **Automatically manage signing**；
   - 在 **Team** 下拉中选择您的 Apple ID（免费个人开发者账号即可安装到自己的 iPhone / iPad）；
   - 将 **Bundle Identifier** 修改为您专属的唯一标识（例如 `com.yourname.LockPassManager`）。
3. 用数据线连接 iPhone 或 iPad，顶部选择您的真机设备，按 `⌘ + R` 编译安装。
4. 首次在手机上打开前，按提示在「设置 → 通用 → VPN 与设备管理」中信任开发者证书即可。

## 通过 TestFlight 分发与真机测试（推荐）

工程已预置 **1024×1024 无透明通道 AppIcon**、`ITSAppUsesNonExemptEncryption = NO`（出口合规豁免）与苹果标准 **`PrivacyInfo.xcprivacy`**，可直接打包上传 TestFlight：

1. 双击打开 `LockPassManager.xcodeproj`。
2. 选中左侧工程 `LockPassManager` → `TARGETS` → `LockPassManager` → `Signing & Capabilities`：
   - 勾选 **Automatically manage signing**；
   - **Team** 选择已加入 Apple Developer Program 的开发者团队；
   - 将 **Bundle Identifier** 改为您名下的唯一标识（例如 `com.yourname.LockPassManager`）。
3. 在 [App Store Connect](https://appstoreconnect.apple.com) 中「我的 App → + 新建 App」，选择刚刚填写的 Bundle ID，填写 App 名称（如「锁屏密码管理器」）。
4. 回到 Xcode：
   - 顶部目标设备选 **Any iOS Device (arm64)**；
   - 菜单栏点击 **Product → Archive**；
   - 归档完成后点击 **Distribute App → TestFlight & App Store → Upload**。
5. 等待几分钟处理完成后，在 App Store Connect 的 **TestFlight → 内部测试** 添加自己（及家人）的 Apple ID 邮箱，在手机/iPad 的「TestFlight」App 中即可安装测试！

> 每次重新上传新包时，记得在 `General → Identity → Build` 中将版本号递增（如 `1` → `2`）。

## 命令行编译与测试

```bash
# 编译 iOS Simulator 版本
xcodebuild -project LockPassManager.xcodeproj \
  -scheme LockPassManager \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  build
```

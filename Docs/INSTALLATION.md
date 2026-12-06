# 把 Arete｜日臻装进 iPhone

两条安装路径都需要 iOS 17 或以上的 iPhone。只有 Windows 时，可以让 GitHub 的云端 Mac 编译，再用自己的 Apple Account 在 Windows 上签名安装。如果手边有 Mac，也可以按后面的 Xcode 步骤直接安装。

## 只有 Windows 和 iPhone

1. **找到安装包。** Windows 工程目录中已有 `Arete.ipa` 时直接使用。也可以登录 GitHub，在构建记录底部的 **Artifacts** 下载 **Arete-iPhone**，解压一次得到同一文件。[本次编译的压缩包](https://github.com/demijade0813-maker/Arete/actions/runs/47596317840/artifacts/15964923011)
2. **首次配置电脑和手机。** 按官方指南在 Windows 配好 iTunes、iCloud 和 AltServer，用数据线连接并解锁 iPhone，在手机上点「信任」。点击电脑右下角的 AltServer 图标，选择 **Install AltStore → 你的 iPhone**，用自己的 Apple Account 签名。按手机提示信任该开发者，并在「设置 → 隐私与安全性 → 开发者模式」中开启开发者模式。[AltStore Windows 官方图文指南](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows)
3. **安装日臻。** 将 `Arete.ipa` 保存到 iPhone 的「文件」App，例如通过 iCloud 云盘传送。保持 AltServer 运行，在手机打开 **AltStore Classic → My Apps → ＋**，选择 `Arete.ipa`，安装成功后从主屏幕打开日臻。

免费个人签名的有效期为七天。手机和运行 AltServer 的电脑连在同一网络时，可在到期前点 **My Apps → Refresh All** 续签。[AltStore 刷新说明](https://faq.altstore.io/altstore-classic/your-altstore)

此流程保留手动睡眠记录、本地 Ari 等基础功能。系统健康数据读取需要额外配置 HealthKit 签名能力。云端编译阶段无需 Apple 密码、证书或手机里的个人记录。

### 下载链接过期后重新编译

登录仓库所有者的 GitHub 账户，打开 **Actions → Build Arete for iPhone → Run workflow**，选择 **main** 并运行。看到绿色对勾后，点进运行记录，从 **Artifacts** 下载 **Arete-iPhone**。公开仓库使用标准 macOS 运行器时构建分钟免费。[Arete 构建入口](https://github.com/demijade0813-maker/Arete/actions/workflows/arete-iphone.yml) · [GitHub 计费说明](https://docs.github.com/en/billing/concepts/product-billing/github-actions)

## 使用自己的或借来的 Mac

准备可以传数据的连接线和自己的 Apple Account。账户密码直接输入 Apple 或 Xcode 的登录界面。

## 第一步　在 Mac 上打开日臻

1. 从 Mac App Store 安装 Xcode，至少使用 Xcode 16，并确认它支持手机当前的 iOS。第一次启动时，按提示安装 iOS 平台组件。
2. 将整个 `Arete-iOS-Source.zip` 传到 Mac，双击解压。看到 `Arete.xcodeproj`、`Arete`、`Tests` 和 `Configuration` 在一起就对了。
3. 双击蓝色的 `Arete.xcodeproj`。窗口顶部的运行方案应为 **Arete**。
4. 想先在 Mac 试用，可在顶部设备菜单选一部 iPhone 模拟器，然后点左上角 **▶**。首次构建可能需要一些时间。没有模拟器时，在 Xcode Settings 的 Components 或 Platforms 中添加 iOS Simulator。

## 第二步　让 Xcode 识别你的 iPhone

1. 在 Xcode → Settings → Accounts 或 Apple Accounts 中登录自己的 Apple Account。
2. 用线连接手机，解锁，在手机上点「信任这台电脑」。在 Xcode 的设备菜单选中你的 iPhone，等待配对和准备完成。
3. 如果提示打开 Developer Mode，在 iPhone 的「设置 → 隐私与安全性 → 开发者模式」打开，按系统提示重启并确认。初次配对后这个入口才可能出现。[Apple 开发者模式说明](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)

## 第三步　设置个人签名

1. 在左侧点蓝色 **Arete** 工程，选择中间 **TARGETS → Arete → Signing & Capabilities**。
2. 勾选 **Automatically manage signing**，在 **Team** 选择自己的团队，例如名字后面带有 **Personal Team** 的那一项。
3. 工程带一个以 `org.example` 开头的占位标识符。将 **Bundle Identifier** 改成自己独一无二的英文反向域名式字符串。可用个人代号和随机字母数字，例如将 `org.example.你的英文代号.arete.随机字母数字` 中两处中文替换掉。保持以后安装时使用同一标识符和团队。
4. 需要同时运行测试时，在项目文件夹的 `Configuration` 下创建纯文本 `Local.xcconfig`，写入下方设置，将等号右侧换成刚才选择的标识符。三个 target 都会读取它。要在真机运行测试，可在两个测试 target 中也选择同一团队。

```xcconfig
ARETE_BUNDLE_ID = org.example.youralias.arete.youruniquesuffix
```

## 第四步　安装并打开

顶部选你的 iPhone，点 **▶**，保持手机解锁。Xcode 显示运行成功后，手机会打开日臻。以后可以从主屏幕启动。如果系统提示所选签名尚未受信任，按手机提示在「设置 → 通用 → VPN 与设备管理」中核对并信任自己的开发者身份。

免费 Personal Team 的描述文件有效期为七天。到期可连接同一台配置好的 Mac，用同一团队和标识符再次运行。首次安装前无需购买会员。云端 Mac 已通过真机目标 Release 构建，个人签名和手机安装仍需在你的设备上完成。[Apple 个人账户与签名有效期](https://developer.apple.com/help/account/basics/about-your-developer-account/)；[Apple 运行 App 指南](https://developer.apple.com/documentation/Xcode/running-your-app-on-simulated-or-physical-devices)

## 可选　从 Apple 健康读取睡眠

基础安装可以直接手动记录。若团队具备 HealthKit 能力，在 App target 的 Signing & Capabilities 添加 **HealthKit**，使用 Xcode 生成的 entitlement 或指向 `Configuration/AreteHealth.entitlements`。在该 target 的 Build Settings → Active Compilation Conditions 的 Debug 和 Release 都添加 `ARETE_HEALTHKIT`，保留原有配置。重新签名安装后，点「今日 → 昨晚睡眠 → 读取近七天的睡眠」申请读取权限。工程含中文用途说明。未授权、来源未写入样本或系统无法读取时，可以继续手动记录。健康数据读取授权的拒绝状态由系统保护。[Apple 健康数据授权说明](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)

## 可选　用睡眠专注模式留下参考时间

安装后打开系统「快捷指令 → 自动化」，选择睡眠专注模式变为开启，添加「日臻 · 记录准备睡觉」。再为关闭添加「日臻 · 记录起床参考」。也可单独运行「日臻 · 打开晨间规划」。当前实现会打开日臻，锁定时可能要求解锁。个人自动化的触发和是否询问由系统设置决定。到日臻睡眠页点参考记录，再确认实际入睡和起床时间。

## 开发者复验

选一部已安装的 iPhone 模拟器，然后按 **⌘U** 执行两个测试 target。命令行也可先列出目的地，再把可用的模拟器 UUID 代入下方命令。真机验收步骤见 [测试报告](TEST_REPORT.md)。

```sh
xcodebuild -version
xcodebuild -list -project Arete.xcodeproj
xcodebuild -project Arete.xcodeproj -scheme Arete -showdestinations
xcodebuild -project Arete.xcodeproj -scheme Arete -destination 'generic/platform=iOS Simulator' build
xcodebuild -project Arete.xcodeproj -scheme Arete -destination 'platform=iOS Simulator,id=SIMULATOR_UUID' -resultBundlePath Arete-tests.xcresult test
```

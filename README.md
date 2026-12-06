# Arete｜日臻

**以行动塑造自我。**

Become through action.

Arete 是为一个人设计的 iPhone 生活手账。可以在早上确认计划，卡住时和 Ari 商量，晚上回看行动、休息和感受。第一次打开时，档案为空。

## 我想装到自己的 iPhone

**只有 Windows 和 iPhone 时**，可使用随工程提供的手动云端编译流程生成待签名 IPA，再从 Windows 用 AltStore Classic 安装。[Windows 分步安装指南](Docs/INSTALLATION.md#只有-windows-和-iphone)

先把源码压缩包传到一台可以使用 Xcode 的 Mac，解压后双击 `Arete.xcodeproj`。保留整个解压目录。手机上的「文件」App 可以保存压缩包；要在主屏幕点开日臻，还需要 Mac 为你的 iPhone 构建和签名。目前交付的是离线 V0.1 源码，尚待 Apple 平台构建和真机验收。

**第一次安装请看 [中文分步安装指南](Docs/INSTALLATION.md)。** 普通个人 Apple Account 可以先尝试基础功能。工程默认关闭可选的 HealthKit 能力，无需购买 AI 服务或填写 API 密钥。

## 第一天怎么用

1. 打开日臻，可填写目标和偏好，也可以直接点右上角「跳过」。
2. 在晨间规划中添加时间块，填写起止时间，点「确认今天的安排」。也可以稍后规划。已确认的原始安排会留在档案里。
3. 在「今日」点「开始专注」。结束时确认实际情况。需要调整时可点「我不想开始」等入口。Ari 仅在当前授权范围内给出建议。
4. 在「习惯」设一个够小的最低标准。在「今日 → 昨晚睡眠」确认或补录睡眠。在「晚间复盘」记录今天的感受。
5. 到「档案」查看记录或用「备份所有数据」保存可恢复文件。卸载、换手机或更换签名标识符之前请先备份。

## 开发环境

部署目标为 iPhone / iOS 17.0 及以上。工程使用 Xcode 16 起支持的同步文件夹、Swift 5 语言模式、SwiftUI、SwiftData、Observation、Charts、App Intents 和 UserNotifications。安装到新版 iOS 时需选择支持该设备系统的 Xcode 版本。工程内有共享 Arete scheme、App、单元测试和 UI 测试三个 target，无第三方 App 依赖。

本次开发主机为 Windows NT 10.0.26200。无可用 Xcode、iOS SDK 或 Swift 编译器。签名身份和配对设备系统版本无法核验。Swift 源码通过 Windows 上的独立语法解析，Apple 构建、模拟器及真机结果见测试报告。

## 工程入口

| 内容 | 位置 |
|---|---|
| 完整产品需求与版本边界 | [PRD](Docs/PRD.md) |
| 事务存储、数据口径、依赖注入和系统服务 | [架构](Docs/ARCHITECTURE.md) |
| 八个 Sprint 记录 | [开发进度](Docs/TASKS.md) |
| 自动化用例和真机验收表 | [测试报告](Docs/TEST_REPORT.md) |
| 已知约束与待验证事项 | [当前限制](Docs/KNOWN_LIMITATIONS.md) |
| Ari 授权与伦理原则 | [伦理设计](Docs/ETHICAL_DESIGN.md) |
| 编译、签名、健康读取与快捷指令 | [安装指南](Docs/INSTALLATION.md) |

Swift 源文件在 `Arete/`，测试位于 `Tests/`，工程配置位于 `Configuration/`。仓库忽略本机配置、证书和签名材料。

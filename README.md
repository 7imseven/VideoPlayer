# 多算

一个 SwiftUI 本地计算与换算工具。当前版本提供可用的标准计算器、历史记录和实用工具首页。

## 本地运行

用 Xcode 打开 `CalculatorVault.xcodeproj`，选择自己的开发团队后运行到 iPhone。

## GitHub Actions 构建 IPA

工作流 `.github/workflows/build-ipa.yml` 在 macOS Runner 上打包**未签名 IPA**，不需要配置任何 GitHub Secrets。每次提交到 `main` 后，可在 Actions 运行详情的 Artifacts 下载 `videoplayer-1.0.<构建序号>`；IPA 文件也使用相同的名称。

下载后用 Sideloadly 选择该 IPA，以自己的 Apple ID 签名并安装到 iPhone。免费 Apple ID 签名通常有 7 天有效期；到期后重新用 Sideloadly 签名安装即可。不要将 Apple ID 密码、证书或描述文件提交到仓库。

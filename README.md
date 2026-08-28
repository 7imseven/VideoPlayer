# 多算

一个 SwiftUI 本地计算与换算工具。当前版本提供可用的标准计算器、历史记录和实用工具首页。

## 本地运行

用 Xcode 打开 `CalculatorVault.xcodeproj`，选择自己的开发团队后运行到 iPhone。

## GitHub Actions 构建 IPA

工作流 `.github/workflows/build-ipa.yml` 在 macOS Runner 上打包开发签名 IPA。请在仓库的 **Settings → Secrets and variables → Actions** 中配置：

- `BUILD_CERTIFICATE_BASE64`：开发证书 `.p12` 的 Base64（单行）
- `P12_PASSWORD`：导出 `.p12` 时设置的密码
- `BUILD_PROVISION_PROFILE_BASE64`：与 Bundle ID 对应的 `.mobileprovision` 的 Base64（单行）
- `DEVELOPMENT_TEAM`：Apple Developer Team ID
- `PROVISIONING_PROFILE_NAME`：描述文件名称

免费 Apple ID 签名的安装有效期由 Apple 决定，通常为 7 天；到期后重新构建、重新安装即可。不要把证书或描述文件提交到仓库。

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · 简体中文 · <a href="README.tr.md">Türkçe</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/images/cover.png" alt="AuthBar：双重认证验证码，一次点按即可取用，就在 Mac 的菜单栏里" width="100%">
</p>

<h1 align="center">AuthBar</h1>

<p align="center">
  Mac 菜单栏里的双重认证验证码（TOTP）。用触控 ID 解锁，点按即可拷贝。<br>
  有意保持离线：没有账户，没有云端，没有网络访问。
</p>

<p align="center">
  <a href="https://apps.apple.com/app/authbar/id6840666276?mt=12"><img src="https://img.shields.io/badge/Mac_App_Store-0A84FF?style=for-the-badge&logo=appstore&logoColor=white" alt="在 Mac App Store 获取 AuthBar"></a>
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/badge/下载_.dmg-3A3A3C?style=for-the-badge&logo=apple&logoColor=white" alt="下载 .dmg"></a>
</p>

<p align="center">
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/github/v/release/tberk/authbar?label=release" alt="最新版本"></a>
  <a href="https://github.com/tberk/authbar/actions/workflows/ci.yml"><img src="https://github.com/tberk/authbar/actions/workflows/ci.yml/badge.svg" alt="CI 状态"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/tberk/authbar" alt="MIT 许可证"></a>
</p>

<p align="center">
  <a href="https://authbar.tberk.com/zh-hans/">网站</a> ·
  <a href="docs/SECURITY.md">安全</a> ·
  <a href="docs/PRIVACY.md">隐私</a> ·
  <a href="CONTRIBUTING.md">参与贡献</a>
</p>

App 和网站提供简体中文版。链接的安全、隐私和贡献文档为英文，下方的截图也是英文界面。

## 安装

需要 macOS 27 或更高版本。

**Mac App Store**：[获取 AuthBar](https://apps.apple.com/app/authbar/id6840666276?mt=12)。
更新由 App Store 自动安装。由于 Apple 会审核每个版本，新版本在那里的发布时间可能比 GitHub 稍晚。

**下载**：从[最新版本](https://github.com/tberk/authbar/releases/latest)下载
`.dmg`，将 AuthBar 拖入“应用程序”文件夹，然后打开它。所有构建版本均已签名并经过公证，每个版本都附有
SHA-256 校验和。

**Homebrew**：

```sh
brew install --cask tberk/tap/authbar
```

如果 Homebrew 先要求你信任第三方 cask，请运行 `brew trust --cask tberk/tap/authbar`，然后重新安装。之后的版本通过
`brew upgrade` 获取。

## 功能

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" alt="AuthBar 面板：指针下的账户显示验证码和倒计时，搜索时选中首个匹配项，以及一个已拷贝的验证码">
</picture>

- **只在菜单栏中**。没有程序坞图标，没有主窗口。点按图标即可打开一个小巧的面板。
- **用触控 ID 或 Mac 密码**打开。短时间后自动锁定，并在睡眠、屏幕锁定或切换用户时立即锁定。
- **保持打开 24 小时**：在你信任的 Mac 上需要全天使用验证码时，可从面板开始或延长。默认关闭。
- **悬停显示，点按拷贝**。键入即可搜索，按下 Return 键拷贝首个匹配项。
- **添加账户**：从 Google Authenticator 导出、设置二维码或设置密钥添加。
- **整理**：置顶、重新命名、删除和拖移。
- **备份**到加密的 `.authbar` 文件，或用 Google Authenticator 转移二维码把账户转移到手机。
- **谨慎对待剪贴板**。拷贝的验证码会对剪贴板管理器隐藏，不进入通用剪贴板，并在 30 秒后清除。
- **主题**：系统、浅色、深色、OLED、Matrix、Amber Terminal 和 Synthwave。

<details>
<summary>更多截图</summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/windows-dark.png">
  <img src="docs/images/windows-light.png" alt="检查 Google Authenticator 导出中的账户，以及设置窗口">
</picture>

<img src="docs/images/oled.png" alt="OLED 主题：纯黑背景上以各自颜色描边的账户，以及锁定屏幕">

<img src="docs/images/matrix.png" alt="Matrix 主题：下落的数字雨上方的绿色等宽验证码，以及锁定屏幕">

<img src="docs/images/amber.png" alt="Amber Terminal 主题：扫描线上方发光的琥珀色等宽验证码，以及锁定屏幕">

<img src="docs/images/synthwave.png" alt="Synthwave 主题：霓虹网格上方由粉色渐变到青色的验证码，以及锁定屏幕">

</details>

## 备份你的账户

> [!IMPORTANT]
> AuthBar 不会同步。你的密钥只保存在这台 Mac 的钥匙串中，并标记为“仅限本设备”。因此它们不在
> iCloud 钥匙串中，也不会通过时间机器或迁移在另一台 Mac 上恢复。如果你在没有备份的情况下丢失或抹掉这台
> Mac，这些账户就没有了。

请创建一份加密的 `.authbar` 备份，或把账户转移到手机上的 Google
Authenticator，并把各项服务的恢复代码保存在安全的地方。[docs/SECURITY.md](docs/SECURITY.md)
说明了完整的安全模型（英文）。

## 参与贡献

[CONTRIBUTING.md](CONTRIBUTING.md)（英文）说明了如何从源代码构建、运行测试，以及项目的结构。如需报告安全漏洞，请按照
[docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability)
操作，不要创建公开的 issue。

## 许可证

[MIT](LICENSE)

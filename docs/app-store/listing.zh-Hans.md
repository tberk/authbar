# App Store listing: Simplified Chinese

Text for App Store Connect, locale `zh-Hans`. Translated from
[listing.md](listing.md): change both together. Character limits are in
parentheses. Everything not listed here (URLs, categories, review notes) is the
same for every language. The name stays AuthBar.

### Subtitle (30)

```
菜单栏里的 2FA 验证码
```

### Promotional text (170)

```
双重认证验证码就在菜单栏里，点按即得。用触控 ID 打开，密钥只保存在这台 Mac 的钥匙串中。无网络访问，无需账户，无跟踪。
```

### Keywords (100, comma-separated, no spaces after commas)

```
双重认证,两步验证,二次验证,验证器,身份验证器,动态口令,动态密码,一次性密码,authenticator,totp,otp,mfa,安全,触控 ID,钥匙串
```

### Description (4000)

```
AuthBar 把你的双重认证验证码放在 Mac 的菜单栏里。点按图标，用触控 ID 解锁，再点按一下即可拷贝验证码。不用找手机，也不用翻找窗口。

一次点按，即可拷贝
• 将指针悬停在账户上，即可查看当前验证码和 30 秒倒计时。
• 点按即可拷贝。也可以直接键入进行搜索，按下 Return 键拷贝首个匹配项。
• 置顶常用账户，重新命名，并通过拖移来排序。

带上你的账户
• 从 Google Authenticator 导入账户。扫描导出的二维码，检查找到的账户，然后添加。
• 用 Mac 的摄像头扫描设置二维码，或手动输入设置密钥。
• 支持 SHA-1、SHA-256 和 SHA-512，6 位或 8 位数字，以及自定义周期。

为隐私而设计
• 用触控 ID 或 Mac 密码打开。AuthBar 会在你设定的时间（30 秒到 5 分钟）后自动锁定，并在 Mac 进入睡眠、屏幕锁定或切换用户时立即锁定。
• 在你信任的 Mac 上需要全天使用验证码？可让 AuthBar 保持打开 24 小时，并在需要时延长。默认关闭。
• 密钥只保存在这台 Mac 的钥匙串中，并标记为“仅限本设备”，绝不会同步到 iCloud。
• 完全没有网络访问。没有账户，没有分析，没有跟踪。
• 拷贝的验证码会对剪贴板管理器隐藏，不进入通用剪贴板，并在 30 秒后清除。
• 在 macOS 支持的范围内，验证码受到保护，不会出现在截屏和屏幕共享中。

备份由你掌控
由于不进行任何同步，AuthBar 让备份变得简单：
• 存储加密的备份文件（使用你的密码短语进行 AES-256 加密），并在这台 Mac 或新 Mac 上恢复。
• 或使用 Google Authenticator 转移二维码，把账户转移到手机。
每次导出都会再次要求使用触控 ID。

打造你的风格
跟随系统外观，或选择一个主题：浅色、深色、纯黑背景配彩色描边的 OLED、绿色验证码配数字雨的 Matrix、荧光屏般发光的 Amber Terminal，或在发光网格上呈现霓虹验证码的 Synthwave。

语言
简体中文、英文、德文、土耳其文和日文。

AuthBar 只存在于菜单栏中：没有程序坞图标，没有主窗口。它可以在登录时打开，让验证码始终触手可及。

AuthBar 是开源软件：github.com/tberk/authbar
```

## Version 1.4.0

### What's New (4000)

```
自 1.0 以来的首次更新：全新外观、新主题，还可以让 AuthBar 全天保持打开。

保持打开 24 小时
• 在你信任的 Mac 上工作？可让 AuthBar 保持解锁 24 小时。从面板底部或“设置”›“安全性”中开启。默认关闭。
• 面板会显示剩余时间。剩余一天或更短时，可再延长 24 小时。
• “立即锁定”、切换用户和退出 AuthBar 始终会结束这 24 小时。

全新设计
• 账户现在以卡片显示，面板中可以容纳更多账户。更喜欢列表？可在“设置”›“通用”中切换回来。
• 两个新主题：Amber Terminal 和 Synthwave。Matrix 的数字雨更有层次，验证码也会发光。
• 可选择强调色和菜单栏图标。
• “设置”现已分为清晰的几个面板。

语言
• 现已支持简体中文、德文、土耳其文和日文。

安全性与可靠性
• 验证码和转移二维码获得了更多防屏幕捕捉保护。
• “设置”打开时，自动锁定仍会继续运行。
• 如果 Mac 在请求触控 ID 时锁定或进入睡眠，AuthBar 会保持锁定。
• 导入时如果存储中断，可以安全地继续；损坏的二维码会被拒绝。
• 导出不完整的账户列表前，AuthBar 会发出警告。
• 扫描和导出窗口不再会在其他 App 后面打开。
```

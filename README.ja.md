<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.zh-Hans.md">简体中文</a> · <a href="README.tr.md">Türkçe</a> · 日本語
</p>

<p align="center">
  <img src="docs/images/cover.png" alt="AuthBar：2要素認証コードをワンクリックで、Macのメニューバーに" width="100%">
</p>

<h1 align="center">AuthBar</h1>

<p align="center">
  2要素認証（TOTP）コードをMacのメニューバーに。Touch IDでロックを解除し、クリックでコピー。<br>
  意図的にオフライン：アカウントも、クラウドも、ネットワークアクセスもありません。
</p>

<p align="center">
  <a href="https://apps.apple.com/app/authbar/id6840666276?mt=12"><img src="https://img.shields.io/badge/Mac_App_Store-0A84FF?style=for-the-badge&logo=appstore&logoColor=white" alt="Mac App StoreでAuthBarを入手"></a>
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/badge/.dmgをダウンロード-3A3A3C?style=for-the-badge&logo=apple&logoColor=white" alt=".dmgをダウンロード"></a>
</p>

<p align="center">
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/github/v/release/tberk/authbar?label=release" alt="最新リリース"></a>
  <a href="https://github.com/tberk/authbar/actions/workflows/ci.yml"><img src="https://github.com/tberk/authbar/actions/workflows/ci.yml/badge.svg" alt="CIの状況"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/tberk/authbar" alt="MITライセンス"></a>
</p>

<p align="center">
  <a href="https://authbar.tberk.com/ja/">Webサイト</a> ·
  <a href="docs/SECURITY.md">セキュリティ</a> ·
  <a href="docs/PRIVACY.md">プライバシー</a> ·
  <a href="CONTRIBUTING.md">コントリビュート</a>
</p>

アプリとWebサイトは日本語で利用できます。リンク先のセキュリティ、プライバシー、コントリビュートに関する文書と、以下のスクリーンショットは英語です。

## インストール

macOS 27以降が必要です。

**Mac App Store：**[AuthBarを入手](https://apps.apple.com/app/authbar/id6840666276?mt=12)できます。
アップデートはApp Storeがインストールします。Appleが各バージョンを審査するため、新しいバージョンの公開はGitHubより少し遅れることがあります。

**ダウンロード：**[最新リリース](https://github.com/tberk/authbar/releases/latest)から
`.dmg`を入手し、AuthBarを「アプリケーション」フォルダにドラッグして開きます。ビルドは署名と公証を受けており、各リリースにはSHA-256チェックサムが記載されています。

**Homebrew：**

```sh
brew install --cask tberk/tap/authbar
```

Homebrewから先にサードパーティのcaskを信頼するよう求められた場合は、`brew trust --cask tberk/tap/authbar`
を実行してから、もう一度インストールしてください。以降のリリースは`brew upgrade`で届きます。

## 機能

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" alt="AuthBarのパネル：ポインタを合わせたアカウントに表示されるコードとカウントダウン、最初の一致が選択された検索、コピー済みのコード">
</picture>

- **メニューバーだけ。** Dockアイコンもメインウインドウもありません。アイコンをクリックすると、コンパクトなパネルが開きます。
- **Touch IDまたはMacのパスワード**で開きます。短い時間が経つとロックされ、スリープ、画面ロック、ユーザ切り替えのときはすぐにロックされます。
- **24時間開いたままにする**ことも可能。信頼できるMacで一日中コードが必要なときに、パネルから開始、延長できます。デフォルトではオフです。
- **ポインタを合わせて表示、クリックでコピー。** 入力して検索し、Returnキーで最初の一致をコピーできます。
- **アカウントの追加**は、Google Authenticatorの書き出し、セットアップ用QRコード、セットアップキーから。
- **整理**は、ピン固定、名称変更、削除、ドラッグでの並べ替えで。
- **バックアップ**は暗号化された`.authbar`ファイルに。Google Authenticatorの移行用QRコードで、アカウントをスマートフォンに移すこともできます。
- **クリップボードにも配慮。** コピーしたコードはクリップボードマネージャから隠され、ユニバーサルクリップボードには送られず、30秒後に消去されます。
- **テーマ：** システム、ライト、ダーク、OLED、Matrix、Amber Terminal、Synthwave。

<details>
<summary>その他のスクリーンショット</summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/windows-dark.png">
  <img src="docs/images/windows-light.png" alt="Google Authenticatorの書き出しから見つかったアカウントの確認と、設定ウインドウ">
</picture>

<img src="docs/images/oled.png" alt="OLEDテーマ：真っ黒な背景にそれぞれの色の枠線で表示されるアカウントと、ロック画面">

<img src="docs/images/matrix.png" alt="Matrixテーマ：降り注ぐデジタルレインの上に表示される緑色の等幅コードと、ロック画面">

<img src="docs/images/amber.png" alt="Amber Terminalテーマ：走査線の上で光るアンバー色の等幅コードと、ロック画面">

<img src="docs/images/synthwave.png" alt="Synthwaveテーマ：ネオングリッドの上に表示されるピンクからシアンへのグラデーションのコードと、ロック画面">

</details>

## アカウントをバックアップする

> [!IMPORTANT]
> AuthBarは同期を行いません。シークレットはこのMacのキーチェーンにだけ、「このデバイスのみ」として保存されます。そのため
> iCloudキーチェーンには含まれず、Time Machineや移行によって別のMacに復元されることもありません。バックアップがないままこの
> Macを紛失したりリセットしたりすると、アカウントは失われます。

暗号化された`.authbar`バックアップを作成するか、アカウントをスマートフォンのGoogle
Authenticatorに移し、各サービスの復旧コードを安全な場所に保管してください。セキュリティモデルの全体は
[docs/SECURITY.md](docs/SECURITY.md)（英語）で説明しています。

## コントリビュート

[CONTRIBUTING.md](CONTRIBUTING.md)（英語）では、ソースからのビルド、テストの実行、プロジェクトの構成を説明しています。脆弱性を報告する場合は、公開のissueを作成せず、
[docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability)
の手順に従ってください。

## ライセンス

[MIT](LICENSE)

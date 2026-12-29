<p align="center">
  <a href="README.md">English</a> · Deutsch · <a href="README.zh-Hans.md">简体中文</a> · <a href="README.tr.md">Türkçe</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <img src="docs/images/cover.png" alt="AuthBar: Zwei-Faktor-Codes, einen Klick entfernt, in der Menüleiste deines Mac" width="100%">
</p>

<h1 align="center">AuthBar</h1>

<p align="center">
  Zwei-Faktor-Codes (TOTP) in der Menüleiste deines Mac. Mit Touch ID entsperren, zum Kopieren klicken.<br>
  Bewusst offline: kein Account, keine Cloud, kein Netzwerkzugriff.
</p>

<p align="center">
  <a href="https://apps.apple.com/app/authbar/id6840666276?mt=12"><img src="https://img.shields.io/badge/Mac_App_Store-0A84FF?style=for-the-badge&logo=appstore&logoColor=white" alt="AuthBar im Mac App Store laden"></a>
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/badge/.dmg_laden-3A3A3C?style=for-the-badge&logo=apple&logoColor=white" alt=".dmg laden"></a>
</p>

<p align="center">
  <a href="https://github.com/tberk/authbar/releases/latest"><img src="https://img.shields.io/github/v/release/tberk/authbar?label=release" alt="Neueste Version"></a>
  <a href="https://github.com/tberk/authbar/actions/workflows/ci.yml"><img src="https://github.com/tberk/authbar/actions/workflows/ci.yml/badge.svg" alt="CI-Status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/tberk/authbar" alt="MIT-Lizenz"></a>
</p>

<p align="center">
  <a href="https://authbar.tberk.com/de/">Website</a> ·
  <a href="docs/SECURITY.md">Sicherheit</a> ·
  <a href="docs/PRIVACY.md">Datenschutz</a> ·
  <a href="CONTRIBUTING.md">Mitwirken</a>
</p>

Die App und die Website gibt es auf Deutsch. Die verlinkten Dokumente zu
Sicherheit, Datenschutz und zum Mitwirken sind auf Englisch, ebenso die
Bildschirmfotos unten.

## Installieren

Erfordert macOS 27 oder neuer.

**Mac App Store:** [AuthBar laden](https://apps.apple.com/app/authbar/id6840666276?mt=12).
Updates installiert der App Store für dich. Neue Versionen können dort etwas
später erscheinen als auf GitHub, weil Apple jede einzelne prüft.

**Download:** Lade die `.dmg` aus der
[neuesten Version](https://github.com/tberk/authbar/releases/latest), ziehe
AuthBar in den Ordner „Programme“ und öffne die App. Die Builds sind signiert
und notarisiert, und zu jeder Version sind SHA-256-Prüfsummen aufgeführt.

**Homebrew:**

```sh
brew install --cask tberk/tap/authbar
```

Falls Homebrew dich zuerst bittet, dem Cask eines Drittanbieters zu vertrauen,
führe `brew trust --cask tberk/tap/authbar` aus und installiere erneut. Spätere
Versionen kommen mit `brew upgrade`.

## Funktionen

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark.png">
  <img src="docs/images/panel-light.png" alt="Das AuthBar-Panel: ein Konto unter dem Mauszeiger mit Code und Countdown, eine Suche mit ausgewähltem ersten Treffer und ein kopierter Code">
</picture>

- **Nur in der Menüleiste.** Kein Symbol im Dock, kein Hauptfenster. Ein Klick
  auf das Symbol öffnet ein kompaktes Panel.
- **Touch ID oder dein Mac-Passwort** zum Öffnen. Sperrt nach kurzer Zeit und
  sofort bei Ruhezustand, Bildschirmsperre oder Benutzerwechsel.
- **24 Stunden geöffnet lassen,** wenn du an einem Mac, dem du vertraust, den
  ganzen Tag Codes brauchst. Im Panel starten oder verlängern. Standardmäßig
  ausgeschaltet.
- **Zeigen zum Einblenden, klicken zum Kopieren.** Tippe, um zu suchen, und
  drücke den Zeilenschalter, um den ersten Treffer zu kopieren.
- **Konten hinzufügen** aus einem Google Authenticator-Export, per
  Einrichtungs-QR-Code oder Einrichtungsschlüssel.
- **Ordnen** durch Anheften, Umbenennen, Löschen und Ziehen.
- **Sichern** in einer verschlüsselten `.authbar`-Datei, oder Konten mit
  Übertragungs-QR-Codes von Google Authenticator auf dein Smartphone bringen.
- **Sorgsam mit der Zwischenablage.** Kopierte Codes werden vor
  Zwischenablage-Managern verborgen, aus der allgemeinen Zwischenablage
  herausgehalten und nach 30 Sekunden gelöscht.
- **Designs:** System, Hell, Dunkel, OLED, Matrix, Amber Terminal und Synthwave.

<details>
<summary>Weitere Bildschirmfotos</summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/windows-dark.png">
  <img src="docs/images/windows-light.png" alt="Prüfen der Konten aus einem Google Authenticator-Export und das Einstellungsfenster">
</picture>

<img src="docs/images/oled.png" alt="Das Design OLED: Konten mit Umrissen in eigenen Farben auf reinem Schwarz und der Sperrbildschirm">

<img src="docs/images/matrix.png" alt="Das Design Matrix: grüne Codes in Festbreitenschrift über fallendem digitalem Regen und der Sperrbildschirm">

<img src="docs/images/amber.png" alt="Das Design Amber Terminal: leuchtend bernsteinfarbene Codes in Festbreitenschrift über Scanlinien und der Sperrbildschirm">

<img src="docs/images/synthwave.png" alt="Das Design Synthwave: Codes mit Verlauf von Pink zu Cyan über einem Neonraster und der Sperrbildschirm">

</details>

## Sichere deine Konten

> [!IMPORTANT]
> AuthBar synchronisiert nicht. Deine Geheimschlüssel liegen nur im
> Schlüsselbund dieses Mac und sind als „nur dieses Gerät“ markiert. Sie sind
> daher nicht im iCloud-Schlüsselbund und werden weder aus Time Machine noch
> bei einer Migration auf einem anderen Mac wiederhergestellt. Wenn du diesen
> Mac ohne Backup verlierst oder zurücksetzt, sind die Konten weg.

Erstelle ein verschlüsseltes `.authbar`-Backup oder übertrage deine Konten in
Google Authenticator auf deinem Smartphone, und bewahre die
Wiederherstellungscodes deiner Dienste an einem sicheren Ort auf.
[docs/SECURITY.md](docs/SECURITY.md) beschreibt das gesamte Sicherheitsmodell
(auf Englisch).

## Mitwirken

[CONTRIBUTING.md](CONTRIBUTING.md) erklärt (auf Englisch), wie du aus dem
Quellcode baust, die Tests ausführst und wie das Projekt aufgebaut ist. Um eine
Sicherheitslücke zu melden, folge
[docs/SECURITY.md](docs/SECURITY.md#reporting-a-vulnerability) und eröffne kein
öffentliches Issue.

## Lizenz

[MIT](LICENSE)

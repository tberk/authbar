# App Store listing

Text to paste into App Store Connect for the macOS app. Character limits are
Apple's and are noted in parentheses.

## App information

| Field | Value |
| --- | --- |
| Name (30) | AuthBar |
| Subtitle (30) | 2FA codes in your menu bar |
| Bundle ID | `dev.tberk.AuthBar` |
| SKU | `authbar` |
| Primary category | Utilities |
| Secondary category | Productivity |
| Content rights | Doesn't contain, show or access third-party content |
| Age rating | Answer "None" / "No" to every question (4+) |
| Copyright | 2026 Tugberk Kilic |

## URLs

| Field | Value |
| --- | --- |
| Privacy Policy URL | https://github.com/tberk/authbar/blob/main/docs/PRIVACY.md |
| Support URL | https://github.com/tberk/authbar/issues |
| Marketing URL (optional) | https://github.com/tberk/authbar |

## App Privacy

Choose **"No, we do not collect data from this app."** The result is
"Data Not Collected". This matches `AuthBar/Resources/PrivacyInfo.xcprivacy`.

## Pricing

Your choice. A paid price needs the Paid Apps agreement (Business section).

## Version 1.0

### Promotional text (170)

Your two-factor codes, one click away in the menu bar. Touch ID to open, secrets
in this Mac's Keychain, no network access, no accounts, no tracking.

### Keywords (100, comma-separated, no spaces after commas)

```
authenticator,2fa,totp,two-factor,mfa,otp,one-time password,security,touch id,keychain,menu bar
```

### Description (4000)

```
AuthBar keeps your two-factor codes in the Mac menu bar. Click the icon, unlock with Touch ID, and copy a code with one click. No phone to find, no window to dig out.

ONE CLICK TO COPY
• Hover an account to see its current code and the 30-second countdown.
• Click to copy. Or start typing to search and press Return to copy the top match.
• Pin the accounts you use most, rename them, and drag to reorder.

BRING YOUR ACCOUNTS
• Import accounts from Google Authenticator exports. Scan the export QR codes, review what was found, then add them.
• Scan a setup QR code with your Mac's camera, or type in a setup key.
• Supports SHA-1, SHA-256 and SHA-512, 6 or 8 digits, and custom periods.

PRIVATE BY DESIGN
• Touch ID or your Mac password to open. AuthBar locks again after a timeout you choose (30 seconds to 5 minutes), and right away when your Mac sleeps, the screen locks or you switch users.
• Secrets are stored only in this Mac's Keychain, marked device-only, so they never sync to iCloud.
• No network access at all. No accounts, no analytics, no tracking.
• Copied codes are hidden from clipboard managers, kept off Universal Clipboard, and cleared after 30 seconds.
• AuthBar windows are hidden from screenshots and screen sharing.

BACKUPS YOU CONTROL
Because nothing syncs, AuthBar makes backups easy:
• Save an encrypted backup file (AES-256 with your passphrase) and restore it on this Mac or a new one.
• Or move accounts to your phone with Google Authenticator transfer QR codes.
Every export asks for Touch ID again.

MAKE IT YOURS
Follow the system appearance, or pick Light, Dark or Matrix, with green codes and falling digital rain.

AuthBar lives only in the menu bar: no Dock icon, no main window. It can start at login so your codes are always one click away.

AuthBar is open source: github.com/tberk/authbar
```

### What's New

```
First release.
```

## Screenshots

Upload `docs/app-store/screenshots/01-…05-*.png` in order (2880×1800, accepted
for Mac). They are rendered by `swift scripts/make-readme-images.swift` from the
demo captures made by `scripts/screenshots.sh`.

## App Review information

**Sign-in required:** No.

**Notes:**

```
AuthBar is a menu bar app (LSUIElement): it has no Dock icon or main window. Click the shield icon in the menu bar to open it, then unlock with Touch ID or the Mac password.

To try it without a real account, click + > Setup key, enter any issuer and account name and the key JBSWY3DPEHPK3PXP, then click Add Account. Hover the row to see the code and click to copy.

Camera: used only while the user scans a setup QR code or a Google Authenticator export QR code. Frames are processed in memory with Vision and never saved or sent.

User-selected files: used only to save and open encrypted backup files the user picks in an Open or Save panel.

The app has no network entitlement and collects no data.
```

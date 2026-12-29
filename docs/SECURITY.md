# Security model

## Secrets

- Secrets are stored **only** in the local Keychain, one item per account, along
  with the account's name, issuer, pin state and order. Items are device-only
  and never synchronizable, so they don't reach iCloud Keychain and can't be
  restored to another Mac.
- Release builds, and local builds on a Mac registered in the team, use the
  **data-protection keychain** with an app-private access group. Each secret is
  bound to `.userPresence`: it can only be read through the `LAContext` that
  passed Touch ID or the Mac password, and AuthBar invalidates that context when
  it locks. If AuthBar can't set up this protection, it doesn't save the secret.
- Local builds without a provisioning profile fall back to the app's sandboxed
  login-keychain items, still device-only and never synced, with the Touch ID
  gate enforced by the app. The fallback is allowed only when macOS confirms that
  the build has no entitlement that grants Keychain access groups.
- Secrets leave the Keychain only through an export the user starts. They are
  never logged, stored anywhere else or returned as text.
- AuthBar reads a secret only when an operation needs it and wipes it from memory
  right after. Swift `String`s from QR payloads and the manual-entry field can't
  be reliably zeroed; they're dropped as soon as they're parsed.

## Backup and export

- Every export asks for Touch ID or the Mac password **again**, even while
  AuthBar is unlocked. It stops if the account list has changed since it was
  shown, and warns before leaving out accounts it can't read.
- **Encrypted backup** (`.authbar`): AES-256-GCM, with the key derived from a
  passphrase by PBKDF2-HMAC-SHA256 (1,000,000 iterations, random salt). The
  file's other fields are authenticated too, and import refuses low iteration
  counts. Passphrases must be at least 10 characters; a forgotten one can't be
  recovered. Version 1 of the format stays importable in later releases.
- **QR codes**: Google Authenticator transfer codes, dropped when you leave them
  or AuthBar locks. Accounts the format can't carry are listed separately.
- Backups over 4 MiB and transfers of more than 100 QR codes are refused.
- An import stops if it can't read the stored secrets it needs to check for
  duplicates.
- There is **no plaintext export**.

## Locking

- Touch ID or the Mac password is required before the panel opens. Locking
  revokes that access immediately, drops all codes and pending results, and
  closes the Add Account and Export windows.
- AuthBar locks after the chosen timeout once the panel and those windows are
  closed. The Settings window shows no secrets and doesn't hold the timer off.
- It locks immediately on sleep, display sleep, screen lock, screensaver and fast
  user switching, and when the Keychain rejects its authorization.

### Keep open for 24 hours

This mode is off by default. It pauses the timeout, and sleep, display sleep,
screen lock and the screensaver no longer lock AuthBar. Lock Now, fast user
switching and quitting still end it.

- Starting or extending it asks for Touch ID or the password even while unlocked,
  unless the user authenticated within the last 3 minutes. Any lock, sleep,
  display sleep, screen lock or screensaver ends those 3 minutes early. The
  trade-off: someone who reaches the Mac in that time, before AuthBar locks, can
  turn the mode on.
- It can be extended by a day whenever 24 hours or less are left, so there are
  never more than 48 hours left. There is no limit on the total. If an extension
  fails, the earlier deadline stays.
- AuthBar prepares the codes for that time in advance and keeps them in memory,
  sealed with a random in-memory key. This increases exposure if the process is
  compromised during the session, since its memory holds both the codes and the
  key. The prepared codes don't contain the account secret or cover later periods.
- Managing accounts still requires Keychain access. If that has expired, AuthBar
  asks again instead of locking.
- The deadline follows both the clock and the elapsed time, including sleep, so
  changing the Mac's clock can't extend it. If the clock moves outside the
  prepared periods, no code is shown.

## Sandbox and permissions

- AuthBar runs in the App Sandbox with access only to the camera and to files the
  user picks in an Open or Save panel. There is **no network entitlement**. The
  only other entitlements the release script allows are the application ID, team
  ID and private Keychain access group.
- Hardened Runtime is on, and AuthBar uses no private APIs.
- Camera permission is requested only when a scan starts. Frames are analysed in
  memory and never saved, and the camera stops when you leave the scanner.

## Screen capture

- Windows set `sharingType = .none`, but
  [Apple advises against relying on it](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none).
- Codes and transfer QR images are also drawn on a layer with
  [`preventsCapture`](https://developer.apple.com/documentation/avfoundation/avsamplebufferdisplaylayer/preventscapture).
  If AuthBar can't prepare it, the code isn't drawn at all.
- That layer doesn't cover account names, the scanner preview or anything pasted
  into another app, and capture methods vary. Stop sharing and recording before
  revealing codes, especially transfer QR codes.

## Clipboard

- Copied codes carry markers that tell clipboard managers to ignore them, and
  stay off Universal Clipboard. If macOS doesn't accept the code with its markers,
  the copy fails.
- The clipboard is cleared after about 30 seconds, but only if it still holds that
  code.

## Code generation

TOTP per RFC 6238, tested against the RFC 6238 and RFC 4226 vectors.

## Reporting a vulnerability

Please report security issues privately through GitHub:
[Report a vulnerability](https://github.com/tberk/authbar/security/advisories/new).
Don't open a public issue.

Include what you found, how to reproduce it and the AuthBar and macOS versions.
You'll get a reply as soon as possible, and fixes are released before the issue
is disclosed. Only the latest release receives security fixes.

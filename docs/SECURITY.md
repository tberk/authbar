# Security model

Security comes first, then performance.

## Secrets

- Stored **only** in the local Keychain, one generic-password item per account.
  Items are `kSecAttrSynchronizable = false` and `…ThisDeviceOnly`, so they never
  sync to iCloud Keychain and are excluded from backups restored to other Macs.
- Distribution builds (App Store and Developer ID), and local builds on a Mac
  registered in the team, use the **data-protection
  keychain** with an app-private access group and bind each secret to
  `.userPresence`. A secret can only be read through the `LAContext` that passed
  Touch ID or the Mac password; AuthBar invalidates that context when it locks and
  sets `interactionNotAllowed` so the Keychain never prompts on its own.
  If AuthBar can't create the user-presence access control, it stops the save.
  A Keychain entitlement error permits a local fallback only when macOS
  confirms the absence of all three entitlements that can provide access
  groups (Keychain access groups, application identifier and app groups).
- Local builds without a provisioning profile (unregistered Mac or no team) fall back to the app's sandboxed,
  login-keychain items (same non-sync, device-only flags; the Touch ID gate is
  enforced by the app). Items made by one kind of build aren't visible to the other.
- Debug builds use their own bundle ID (`dev.tberk.AuthBar.debug`), so their
  Keychain items, access group and sandbox container are separate from a release
  build's. A build in development can't read or change the secrets of the
  installed app.
- Account names, issuers, pin state and order are stored as metadata on the same
  Keychain item, not in UserDefaults or files.
- Secrets never leave the Keychain except through an export the user starts
  (below). There is no API that returns secrets as text.
- For normal use, AuthBar fetches a secret for one code. When a 24-hour
  session starts or is extended, it computes one bounded batch per account, as
  described below. It immediately wipes each secret after computation
  (`SensitiveBytes` zeroes with `memset_s` and HMAC keys use CryptoKit's
  `SymmetricKey`). Swift `String`s from QR payloads and the manual-entry field
  can't be reliably zeroed; they're dropped as soon as they're parsed.
- Secrets are never logged, written to files, UserDefaults, analytics or crash
  reports. AuthBar has no analytics or crash reporting.

## Backup and export

Accounts are device-only, so Time Machine and Migration Assistant don't carry
them to another Mac. Export is the only way out, and it is deliberately narrow:

- Every export asks for Touch ID or the Mac password **again**, even while
  AuthBar is unlocked, and reads the secrets through that fresh `LAContext`,
  which is invalidated right after. The same context checks the account list
  before reading secrets. If the list changed, review it and retry the export.
- **Encrypted backup** (`.authbar`): a JSON envelope around an AES-256-GCM
  sealed box. The key comes from the passphrase via PBKDF2-HMAC-SHA256
  (1,000,000 iterations, random 16-byte salt per export). The envelope fields
  (format, version, KDF, iterations, cipher, salt) are authenticated as GCM
  associated data, and import refuses iteration counts below 100,000. The
  plaintext is a protobuf built in a wipeable byte buffer, never a `String`.
  Passphrases must be at least 10 characters; a forgotten one can't be recovered.
  The format is versioned and version 1 stays importable in later releases.
  New backups include the original position of pinned accounts. Older files
  restore in visible order. AuthBar warns about unreadable Keychain metadata
  and requires confirmation to export only the readable accounts.
- **QR codes**: Google Authenticator `otpauth-migration://` transfer codes, shown
  in a window with `sharingType = .none` and generated from raw bytes. They are
  dropped when you press Done, switch tabs, close the window or AuthBar locks.
  Accounts with a period other than 30 s or too large for a code are listed
  separately. A transfer is limited to 100 QR codes.
- Leaving an import or export tab cancels its pending work. A system call
  already in progress can finish. Accounts already saved stay in the Keychain,
  and retrying an import skips them. If a matching secret can't be read,
  AuthBar reports the error and stops the import. The preview offers Retry
  and only enables Add after duplicate verification succeeds.
- There is **no plaintext export** (no `otpauth://` list, CSV or unencrypted JSON).
- Files are read and written only where the user picks in an Open or Save panel
  (`files.user-selected.read-write`). Backups over 4 MiB are refused on both export and import.

## Locking

- Touch ID / password is required before the panel opens. Each authentication
  uses a fresh context. Locking revokes those sessions immediately,
  discards pending results and invalidates each authentication context as
  soon as any in-flight Keychain call finishes. Outside the 24-hour mode,
  a rejected Keychain authorization locks AuthBar and drops all cached codes.
- Auto-lock after the chosen timeout once the panel and the Add Account and
  Export windows are closed (a single one-shot timer, not a repeating one).
  The Settings window shows no secrets and does not hold the timer off.
  Changing the timeout counts time already spent idle and locks immediately
  if the new deadline has passed.
- "Keep open for 24 hours" (the bottom of the panel, or Settings › Security)
  pauses that timeout for one day. It is off by default. Settings asks for a
  confirmation each time, the panel shows a warning the first time.
- Starting it asks for Touch ID / the password even while unlocked, unless
  AuthBar was unlocked, or the mode confirmed, within the last 3 minutes. Then
  the authenticated session is used again. Any lock, sleep, display sleep,
  screen lock and the screensaver end those 3 minutes early, and skipping the
  prompt doesn't renew them. Neither does an attempt that fails. If the
  Keychain refuses the earlier authentication, AuthBar asks again, and locks
  first unless the mode is already running. The trade-off: someone who reaches
  the Mac within 3 minutes of an unlock, before AuthBar locks, can turn the
  mode on.
- "Extend 24h" adds another day under the same rules. It is available once 24
  hours or less are left, so there are never more than 48 hours left. It can be
  used again each time that is the case, so the total has no limit. If it fails
  or is cancelled, the earlier deadline stays. If that deadline passes first,
  AuthBar locks.
- The mode is held only in memory: quitting ends it, and so do Lock Now and
  fast user switching. While it runs, sleep, display sleep, screen lock and the
  screensaver do not lock AuthBar.
- Once authenticated, AuthBar prepares the codes whose periods overlap the
  window, at most 48 hours. Extending prepares a new batch in place of the old
  one. New accounts get only the remaining time. Each batch is sealed in memory
  with AES-GCM and a random, in-memory key. Display and copy can then use the
  current code without another Keychain read. Closing the panel clears
  displayed codes. Deleting an account drops its batch, and locking revokes
  access and drops all batches and keys.
  This mode increases exposure if the process is compromised during the
  session, since its memory contains both the sealed codes and their keys.
  No batch contains the account secret or grants access to later periods.
  Account management and exports still require Keychain access.
- During setup, AuthBar blocks concurrent edits and imports and suspends the
  idle timer. Cancelling restores the original idle deadline. The session ends
  at the earlier of the displayed deadline and the granted hours of elapsed
  time, including sleep. An extension counts from the shorter of the two, so
  changing the Mac's clock can't add up to more than 48 hours. A clock
  correction that leaves the prepared periods makes the code unavailable until
  time returns to a covered period. Display and copy never fall back to reading
  the secret in this mode.
- If Keychain authorization expires during account management, AuthBar asks
  for a fresh authentication and retries the rejected operation once.
  A denial prevents the operation without discarding prepared codes or
  extending the deadline. Exports always use separate fresh authentication.
- Immediate lock on system sleep, display sleep, screen lock, screensaver and
  fast user switching (the last one only, while kept open for 24 hours). Locking also closes the Add Account and Export windows.

## Sandboxing and permissions

- App Sandbox with exactly three sandbox entitlements: `app-sandbox`, `device.camera`
  and `files.user-selected.read-write` for backup files the user picks. The only
  other entitlements allowed by the release script are the application ID,
  team ID and private Keychain access group. **No network entitlement**.
  The app makes no network connections.
- Hardened Runtime on. No private APIs.
- Camera permission is requested only when a scan starts. Frames are analysed in
  memory with Vision and never saved; the capture session stops when you leave
  the scanner.
- AuthBar keeps `sharingType = .none` for capture methods that respect it.
  [Apple advises against relying on this setting](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none).
- The digits in account rows and tiles and the QR images shown for transfer
  use a separate AVFoundation display layer with
  [`preventsCapture`](https://developer.apple.com/documentation/avfoundation/avsamplebufferdisplaylayer/preventscapture)
  enabled before the first frame. If AuthBar can’t prepare the protected
  frame, it doesn’t fall back to drawing the code on a normal layer.
  This needs no screen recording permission. Debug documentation screenshots
  use ordinary text for made-up accounts only.
- This extra layer covers the digits and transfer images, not account names,
  the scanner preview, or anything pasted into another app. Capture methods
  vary. Stop sharing and recording before revealing codes, especially
  transfer QR codes.

## Clipboard

- Copied codes carry `org.nspasteboard.ConcealedType`, `TransientType` and
  `AutoGeneratedType`, and use `.currentHostOnly` (no Universal Clipboard).
- AuthBar confirms a copy and closes the panel only after macOS accepts the
  code with all three markers. A failed write keeps the panel open for retry
  and clears any partial code still owned by AuthBar. Starting another copy
  cancels the previous copy's pending panel close.
- After ~30 s the clipboard is cleared, but only if it still holds that code.

## Code generation

TOTP per RFC 6238 (HMAC-SHA1/256/512, 6/8 digits, configurable period), tested
against the RFC 6238 Appendix B and RFC 4226 Appendix D vectors.

## Reporting a vulnerability

Please report security issues privately through GitHub:
[Report a vulnerability](https://github.com/tberk/authbar/security/advisories/new)
(Security tab › Report a vulnerability). Don't open a public issue.

Include what you found, how to reproduce it and the AuthBar and macOS versions.
You'll get a reply as soon as possible, and fixes are released before the issue
is disclosed. Only the latest release receives security fixes.

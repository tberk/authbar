# Privacy Policy

_Last updated: 29 November 2026_

AuthBar is a two-factor (TOTP) authenticator for the macOS menu bar. It is built
to keep your accounts on your Mac and nowhere else.

## The short version

AuthBar doesn't collect, store, share or sell any personal data. It has no
network access, so it can't send anything anywhere. There are no accounts,
analytics, advertising, tracking or crash reporting.

## What stays on your Mac

- **Your accounts** (secret keys, names, issuers, pins and order) are stored only
  in your Mac's Keychain. They are marked device-only, so they don't sync to
  iCloud Keychain and aren't restored to another Mac from a backup.
- **Settings** (theme, lock timeout and similar preferences) are stored in the
  app's own preferences on your Mac.

The developer never receives any of this. Deleting AuthBar and its Keychain items
removes it.

## Camera

AuthBar asks for camera access only when you start scanning a QR code. Camera
frames are analysed in memory to read the code and are never saved or sent
anywhere. The camera stops when you leave the scanner.

## Files

AuthBar reads or writes a file only when you choose one in an Open or Save panel,
for example to save or restore an encrypted backup. Backups are encrypted with
your passphrase (AES-256-GCM) and are kept wherever you put them.

## Clipboard

When you copy a code, AuthBar marks it as concealed for clipboard managers, keeps
it off Universal Clipboard and clears it after about 30 seconds if it's still on
the clipboard.

## Moving accounts to your phone

If you choose to show Google Authenticator transfer QR codes, they appear on your
screen only. Nothing is uploaded; your phone reads them through its camera.

## Children

AuthBar doesn't collect data from anyone, including children.

## Changes

If this policy changes, the new version will be published here with a new date.
The full history is in this repository.

## Contact

Questions about this policy: open an issue at
<https://github.com/tberk/authbar/issues>. For security issues, see
[Reporting a vulnerability](SECURITY.md#reporting-a-vulnerability).

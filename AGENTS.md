# AuthBar

Follow [CONTRIBUTING.md](CONTRIBUTING.md) for builds, tests, project layout,
translations and pull requests. Use [docs/RELEASING.md](docs/RELEASING.md)
for releases.

- Preserve the [security model](docs/SECURITY.md). Keep AuthBar offline,
  store secrets only in the local Keychain and never log them.
- Treat imports as untrusted. Enforce size limits, validate inputs and test
  each rejection path.
- Check changed views in every theme listed in [Theme.swift](AuthBar/Views/Theme.swift).
- Explain any suppressed warnings, skipped tests or workarounds.

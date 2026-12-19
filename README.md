# Barbodak’s Migration Tool

Scan your full **Google Authenticator** export with your Mac’s camera. Choose which codes to import into **Apple Passwords**.

[Unlock Passwords with Touch ID](https://support.apple.com/en-gb/105115) and [AutoFill verification codes](https://support.apple.com/guide/passwords/mchl873a6e72/mac) without reaching for your phone.

![Three sample QR screens, account selection, and a screenshot of the Apple Passwords import window.](Docs/Walkthrough.gif)

## Install

macOS 15+ · [Homebrew](https://brew.sh) · [Troubleshooting](Docs/Help.md)

```sh
brew tap barbodak/migration-tool https://github.com/barbodak/google-auth-to-apple-passwords-migration-tool.git && \
  brew install barbodak/migration-tool/barbodak-migration-tool && \
  barbodak-migration-tool
```

In Apple Passwords, choose **Add to Password…** for each code. **Keep Google Authenticator until you’ve tested every login.**

The app [has no network access](Packaging/BarbodakMigrationTool.entitlements) and keeps scans in memory only. **Finish and clear** discards the scan and offers the uninstall command.

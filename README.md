# Barbodak’s Migration Tool

Even when your Mac fills in your password, you may still need your phone for the verification code. Apple Passwords can [suggest the code in the sign-in field](https://support.apple.com/guide/passwords/mchl873a6e72/mac). You can also [unlock Passwords with Touch ID](https://support.apple.com/en-gb/105115) and find the code alongside the saved login.

This tool uses your Mac’s camera to scan a Google Authenticator export, even when it spans several QR codes. You choose which accounts to move to Apple Passwords.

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

# Barbodak’s Migration Tool

**Move your verification codes from Google Authenticator to Apple Passwords using your Mac’s camera.**

I built this for a friend. If you’ve ever unlocked your phone, found the right account in Google Authenticator, and looked back at your Mac just in time to watch the code expire, you’ll know why.

I’d much rather [unlock Passwords with Touch ID](https://support.apple.com/en-gb/105115). When [AutoFill offers the code](https://support.apple.com/guide/passwords/mchl873a6e72/mac), I can sign in without typing six digits or leaving a live code on my clipboard.

Getting there was the annoying part. Google Authenticator packs several accounts into each QR code. A big export can span several screens. I wanted to hold my phone up to my Mac, scan the whole export, and pick the logins to keep.

That’s what this app does. Apple Passwords shows the codes together so you can match them to your logins. Then the app offers to help you uninstall it.

![Three QR scans lead to a review of Orbit, Maple, and Harbor. Apple Passwords then shows all three codes with an Add to Password button for each login.](Docs/Walkthrough.gif)

*The walkthrough uses the [three sample accounts](Examples/README.md). The Apple Passwords window is a screenshot from that test import.*

## Give it a try

On a Mac running **macOS 15 or later** with [Homebrew](https://brew.sh), paste this into Terminal. It builds the app on your Mac and opens it just below the camera.

```sh
brew tap barbodak/migration-tool https://github.com/barbodak/barbodak-migration-tool.git && \
  brew install barbodak/migration-tool/barbodak-migration-tool && \
  barbodak-migration-tool
```

Want a practice run? [Open these three sample codes on your phone](Examples/README.md) and scan them in order. They’re public test codes, so use throwaway logins only. You can also run `barbodak-migration-tool --demo` to try the interface without opening the camera or Passwords.

## Move your codes

1. **On your phone**, open Google Authenticator and choose **☰ → Transfer accounts → Export accounts**. Select the accounts and tap **Next**.
2. **On your Mac**, allow camera access and choose **Scan**. Face the phone screen toward the Mac. Line up the middle of the phone with the camera, with half the phone above the display. Pull straight back over about a second, keeping the screens parallel. If there’s another QR, the large number on the left tells you which screen to show.
3. **Choose what to move.** Uncheck anything you want to skip. Choose **Open in Passwords** to send the selection together. The panel folds away.
4. **In Apple Passwords**, click **Add to Password…** beside each code and choose the matching login or create one. Only the accounts you save there will be added.
5. Click the chevron beside the camera to return. If you see **Open next group**, finish that group too. Choose **Finish and clear** when you’re done.

**Keep Google Authenticator until you’ve tested every login.**

## What happens to your codes?

The app scans on your Mac. Its [sandbox permissions](Packaging/BarbodakMigrationTool.entitlements) allow camera access and give it no network access. It keeps the scan in memory and doesn’t save photos, QR codes, or setup keys to disk. Clearing the session or quitting discards the scan. Apple Passwords keeps the accounts you save and handles any iCloud sync. The optional GitHub links open in your browser only if you click them.

You probably only need this app once. I don’t want it hanging around your menu bar forever. The last screen lets you copy this command, then quit.

```sh
brew uninstall barbodak-migration-tool
```

<details>
<summary>Installation, privacy, and troubleshooting</summary>

- **Already installed?** Run `brew update && brew upgrade barbodak/migration-tool/barbodak-migration-tool`. To remove the tap after uninstalling, run `brew untap barbodak/migration-tool`.
- **Building from source?** You'll need Xcode or Apple's Command Line Tools with a macOS 15 or newer SDK. [Download the source](https://github.com/barbodak/barbodak-migration-tool/archive/refs/heads/main.zip), unzip it, and run `make run` in the folder. Both installation methods build locally. The app is ad-hoc signed and hasn't been notarized by Apple.
- **Missed a QR?** Repeat the motion or go back to the requested export screen. Duplicate scans are ignored. The scanner expects Google Authenticator exports and supports time-based SHA-1 codes with a 30-second period and six or eight digits.
- **Can't find a login?** Right-click a review row to copy the service or username. The app clears its copy after about a minute or when the session ends if the clipboard is unchanged. Clipboard managers may keep a copy. The app never copies setup keys or rotating codes.
- **Dismissed the import?** Reopen the panel and choose **Open again**, or go back and uncheck accounts you already added. The app uses an undocumented migration link to open Apple Passwords and can't tell which logins you saved. The link contains setup keys. Keep your screen private during migration.
- **Prefer separate devices?** Saving a password and its code together changes what someone with access to your unlocked vault can reach. You can leave individual accounts in Google Authenticator.
- **Want to inspect the build?** See the [Homebrew formula](Formula/barbodak-migration-tool.rb), [build script](Packaging/build.sh), and [tests](Tests/MigrationTests). Run `make test` to check the code locally.

</details>

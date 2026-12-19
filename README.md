# Barbodak’s Migration Tool

A small Swift app for moving time-based verification codes from Google Authenticator to Apple Passwords on macOS 15 or newer. No third-party dependencies.

## Try it on your Mac

Requires macOS 15 or newer and Xcode or Apple’s Command Line Tools with a macOS 15 or newer SDK. With Homebrew installed, paste this into Terminal to install and launch the app.

```sh
brew tap barbodak/migration-tool https://github.com/barbodak/barbodak-migration-tool.git && brew install barbodak/migration-tool/barbodak-migration-tool && barbodak-migration-tool
```

**[Open the three test QRs on your phone](Examples/README.md)** and choose **Next → Scan** on your Mac. Use only disposable logins with these public test codes. For a preview without camera access, run `barbodak-migration-tool --demo`.

[Watch the 32-second walkthrough](Docs/Walkthrough.gif) · [Download the offline test page](https://github.com/barbodak/barbodak-migration-tool/releases/download/v0.1.0/Test-QRs.html)

To remove the Homebrew installation, run `brew uninstall barbodak-migration-tool` and `brew untap barbodak/migration-tool`.

## Build without Homebrew

```sh
git clone https://github.com/barbodak/barbodak-migration-tool.git
cd barbodak-migration-tool
make run
```

If you received a ZIP, unzip it and run `make run` inside the extracted folder. The app builds locally and opens at the top of your screen. The build is ad-hoc signed and has not been notarized by Apple.

## Local commands

| Command | Result |
| --- | --- |
| `make demo` | Try five sample accounts across two export screens without a camera or Passwords |
| `make run` | Build and launch the sandboxed app |
| `make test` | Run the automated tests |
| `make snapshots` | Render only the synthetic walkthrough into `.build/demo-*.png` |

The panel unfolds from the built-in camera cutout or the top center of a display without a notch. Its expanded width stays the same throughout the migration. Return advances the setup prompts. Use the minus control to collapse the panel and pause scanning. Click the chevron beside the camera to resume. Escape or Command-Q quits and discards the session.

## Move accounts

1. Allow camera access when prompted on your Mac. The camera stays off until you choose **Scan**. Open Google Authenticator on your phone. Pick **Transfer accounts → Export accounts**. Some versions use **Transfer codes → Export codes**.
2. Select accounts, tap Next on the phone, then choose **Scan** on your Mac. Rest the phone lightly against the display, screen to screen, without pressing or sliding. Line up the middle of the phone with the lens, leaving half above the display. Use the centerline and the shaded bottom-edge range as approximate guides. Pull straight toward you over about one second, keeping the screens parallel. The side view shows the motion.
   - There is no live camera preview. When the phone edges or QR code are visible, arrows indicate which way to move. The camera cannot measure the center of the phone while it covers the lens.
   - A chime cues the pull when the camera detects coverage. The scanner can read the code even if the cue is missed. A different sound confirms a new page.
   - If the code doesn't scan, bring the phone back flat and repeat. For multiple screens, show the requested page from the same export. Duplicate scans are ignored.
3. Review the accounts. **Show codes** lets you check the current codes against the phone. Clear any checkmarks you don't want to transfer.
4. Leave **One at a time** selected and choose **Open in Passwords**. The header stays above Passwords and shows the current service, username when available, and position. Match that login in Passwords before clicking **Next** in the header. If you dismiss the prompt, **Open again** repeats the same account. The back arrow returns to review with earlier steps deselected.
5. For a combined request, select **Together without name guidance** before opening Passwords. The app cannot track individual prompts inside a group. If you switch back to guided setup, dismiss the group in Passwords and deselect any accounts you already added.
6. Check that the codes match and test sign-in before removing anything from Google Authenticator. **Finish and clear** drops the scan session from memory. It doesn't change Google Authenticator.

## Scope and privacy

- Reads compatible Google migration QRs by validating the account fields and screen metadata, including exports with a different version marker. Supports time-based SHA-1, 30-second, six- or eight-digit codes. Unsupported entries are disabled. Single-site setup QRs aren't Google exports.
- The default guided transfer uses [Apple’s verification code links](https://developer.apple.com/documentation/authenticationservices/securing-logins-with-icloud-keychain-verification-codes) one at a time. Opening a link does not confirm that an account was saved. The optional bulk transfer uses an undocumented combined migration URL.
- The app processes images locally and keeps the batch in memory. The app sandbox has camera access and no network entitlements. No account data goes to the clipboard, files, terminal, or analytics. The optional copy button copies only the uninstall command.
- Setup links contain secrets. They pass through macOS to Passwords with recent items disabled. The app can't guarantee memory erasure or control OS diagnostics, screen recording, or Passwords sync. Avoid sharing the screen during migration.
- Tested with generated exports and the [RFC 6238](https://www.rfc-editor.org/rfc/rfc6238) test vectors. Verify a multi-screen scan and Passwords matching on a test account before using real logins. The demo intentionally bypasses both the camera and the actual handoff.

## Homebrew packaging

The formula builds the sandboxed app from source. For local testing, `./Packaging/formula.sh local` generates a source archive and a matching formula in `dist/`. The local formula refers to the current folder on your Mac.

To prepare a release, run `./Packaging/formula.sh OWNER/REPOSITORY`, attach the exact generated archive to the corresponding GitHub release, and put the formula in a Homebrew tap. The script does not publish files. The formula requires a download URL accessible to Homebrew.

class BarbodakMigrationTool < Formula
  desc "Move Google Authenticator codes to Apple Passwords on your Mac"
  homepage "https://github.com/barbodak/barbodak-migration-tool"
  url "https://github.com/barbodak/barbodak-migration-tool/releases/download/v0.1.0/barbodak-migration-tool-0.1.0.tar.gz"
  version "0.1.0"
  sha256 "37f47fed273b217aee1e19e24aa150e4c6db063c3d12f1a7b4487c35e2dfc83e"

  depends_on macos: :sequoia

  def install
    system "sh", "Packaging/build.sh", "--disable-sandbox"
    libexec.install "dist/Barbodak’s Migration Tool.app"
    (bin/"barbodak-migration-tool").write <<~SH
      #!/bin/sh
      case "$1" in
        --version) exec /usr/bin/plutil -extract CFBundleShortVersionString raw "#{libexec}/Barbodak’s Migration Tool.app/Contents/Info.plist" ;;
        --demo) exec /usr/bin/open -n "#{libexec}/Barbodak’s Migration Tool.app" --args --demo ;;
        "") exec /usr/bin/open "#{libexec}/Barbodak’s Migration Tool.app" ;;
        *) echo 'Usage: barbodak-migration-tool [--demo | --version]' >&2; exit 2 ;;
      esac
    SH
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/barbodak-migration-tool --version")
    system "/usr/bin/codesign", "--verify", "--strict", "#{libexec}/Barbodak’s Migration Tool.app"
  end
end

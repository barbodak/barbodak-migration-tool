class BarbodakMigrationTool < Formula
  desc "Move Google Authenticator codes to Apple Passwords on your Mac"
  homepage "https://github.com/barbodak/google-auth-to-apple-passwords-migration-tool"
  url "https://github.com/barbodak/google-auth-to-apple-passwords-migration-tool/releases/download/v0.2.1/barbodak-migration-tool-0.2.1.tar.gz"
  version "0.2.1"
  sha256 "6962990746889e88942ac127a17df48383d8685a037dffac4979df1ccf8d9d2f"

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

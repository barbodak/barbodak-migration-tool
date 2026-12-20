class BarbodakMigrationTool < Formula
  desc "Move Google Authenticator codes to Apple Passwords on your Mac"
  homepage "https://github.com/barbodak/google-auth-to-apple-passwords-migration-tool"
  url "https://github.com/barbodak/google-auth-to-apple-passwords-migration-tool/releases/download/v0.2.2/barbodak-migration-tool-0.2.2-universal.tar.gz"
  version "0.2.2"
  sha256 "63c48fd7132ba1468143ad7c85ed0445e0a24bcd814dfda12d234c98d628c451"

  depends_on macos: :sequoia

  def install
    libexec.install "Barbodak’s Migration Tool.app"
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
    app = libexec/"Barbodak’s Migration Tool.app"
    assert_path_exists app/"Contents/MacOS/BarbodakMigrationTool"
    system "/usr/bin/codesign", "--verify", "--strict", "--all-architectures", app
  end
end

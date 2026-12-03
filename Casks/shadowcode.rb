cask "shadowcode" do
  arch arm: "aarch64", intel: "x64"

  version "2.8.0"
  sha256 arm: "7e6a6d93d2f46a5b4d177bb3f1b015f12a0b5dbfe6a510ee15b8f71439fb6a58",
         intel: "69a1bd28abd5d19788e3f3237dc92bf99fd7cbc637e487138ec0f3c618c0e090"

  url "https://github.com/ShadowfetchStudio/ShadowCode/releases/download/v#{version}/ShadowCode_#{version}_#{arch}.dmg"
  name "ShadowCode"
  desc "Local-first AI coding workspace with bundled llama.cpp, coding agents, and OS sandboxing"
  homepage "https://github.com/ShadowfetchStudio/ShadowCode#readme"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :monterey

  app "ShadowCode.app"
  binary "#{appdir}/ShadowCode.app/Contents/MacOS/shadowcode"

  zap trash: [
    "~/Library/Application Support/ShadowCode",
    "~/Library/Caches/com.shadowfetch.shadowcode",
    "~/Library/Preferences/com.shadowfetch.shadowcode.plist",
  ]
end

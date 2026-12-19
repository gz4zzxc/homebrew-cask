cask "longbridge-desktop" do
  arch arm: "aarch64", intel: "x86_64"

  version "1.3.2,g0f826e1"
  sha256 arm:   "22dad10ec94e984f1b7d7b1dcfa2adbe3a5bc7adb06d7313c07c205f7ab1d330",
         intel: "ddf1525485428f4e33596ea250461918de3c3211fc38e64c874b92b75403153e"

  url "https://assets.lbkrs.com/github/release/longbridge-desktop/stable/longbridge-v#{version.csv.first}-#{version.csv.second}-macos-#{arch}.dmg"
  name "Longbridge"
  name "长桥证券"
  desc "Native cross-market securities trading client"
  homepage "https://longbridge.com/desktop/"

  livecheck do
    url "https://assets.lbkrs.com/github/release/longbridge-desktop/stable/latest.json"
    strategy :json do |json|
      json["assets"].filter_map do |asset|
        match = asset["name"].match(/longbridge-v(\d+(?:\.\d+)+)-g([0-9a-f]+)-macos-aarch64\.dmg/)
        "#{match[1]},g#{match[2]}" if match
      end
    end
  end

  # Same-version rebuilds change only the build hash. Homebrew compares the
  # app's CFBundleShortVersionString (the marketing version), so these updates
  # require `brew upgrade --greedy-auto-updates`; see the README note.
  auto_updates true
  depends_on :macos

  app "Longbridge.app"

  uninstall quit: "com.longbridge.app.desktop"

  zap trash: [
    "~/Library/Application Support/Longbridge",
    "~/Library/Caches/com.longbridge.app.desktop",
    "~/Library/Caches/longbridge",
    "~/Library/HTTPStorages/com.longbridge.app.desktop.binarycookies",
    "~/Library/Logs/Longbridge",
    "~/Library/Preferences/com.longbridge.app.desktop.plist",
    "~/Library/Saved Application State/com.longbridge.app.desktop.savedState",
    "~/Library/WebKit/com.longbridge.app.desktop",
  ]
end

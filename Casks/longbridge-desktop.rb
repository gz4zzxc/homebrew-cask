cask "longbridge-desktop" do
  arch arm: "aarch64", intel: "x86_64"

  version "1.4.1,gba8745c"
  sha256 arm:   "a957a2aa9f9530f5e1a635840dd2168fb2bb3decef15ed55aa91420fccf532ac",
         intel: "4b340a97cf356c395647a1265a74d78fc5d3c843c131be3b2d43d084efca266d"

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

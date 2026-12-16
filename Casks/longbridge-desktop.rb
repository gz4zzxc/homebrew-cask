cask "longbridge-desktop" do
  arch arm: "aarch64", intel: "x86_64"

  version "1.3.1,g144cc32"
  sha256 arm:   "099dafe57f2bb4788f9599beaeac399e2457208333ab6a95f55d770ab74d7d90",
         intel: "281b0f6a454c5db97cf4349270b2e20bbccb57bebd24cbd92220c32cb454443c"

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

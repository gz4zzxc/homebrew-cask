require_relative "test_helper"

class ParsersTest < Minitest::Test
  include TestHelper

  PARSERS_DIR = File.join(REPO_ROOT, ".github/scripts/parsers")
  SHA_ARM = "1" * 64
  SHA_INTEL = "2" * 64

  def test_quick_outline_skips_rolling_draft_prerelease_missing_dmg_and_downgrade
    releases = [
      {
        "tag_name" => "dev-build",
        "draft" => false,
        "prerelease" => false,
        "assets" => [{ "name" => "QuickOutline-dev-macos.dmg", "browser_download_url" => "https://example.com/dev.dmg" }]
      },
      {
        "tag_name" => "2.5.0",
        "draft" => true,
        "prerelease" => false,
        "assets" => [{ "name" => "QuickOutline-2.5.0-macos.dmg", "browser_download_url" => "https://example.com/2.5.0.dmg" }]
      },
      {
        "tag_name" => "2.4.1",
        "draft" => false,
        "prerelease" => true,
        "assets" => [{ "name" => "QuickOutline-2.4.1-macos.dmg", "browser_download_url" => "https://example.com/2.4.1.dmg" }]
      },
      {
        "tag_name" => "2.4.0",
        "draft" => false,
        "prerelease" => false,
        "assets" => [{ "name" => "QuickOutline-2.4.0-linux.tar.gz", "browser_download_url" => "https://example.com/2.4.0.tar.gz" }]
      },
      {
        "tag_name" => "2.3.1",
        "draft" => false,
        "prerelease" => false,
        "assets" => [{ "name" => "QuickOutline-2.3.1-macos.dmg", "browser_download_url" => "https://example.com/2.3.1.dmg" }]
      }
    ]

    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_quick_outline.sh")],
        env: { "CURRENT_VERSION" => "2.3.0", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(releases)
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "true", outputs["update_needed"]
      assert_equal "2.3.1", outputs["new_version"]
      assert_equal "2.3.0", outputs["old_version"]
      assert_equal "https://example.com/2.3.1.dmg", outputs["download_url"]
    end

    # Downgrade guard
    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_quick_outline.sh")],
        env: { "CURRENT_VERSION" => "2.10.0", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(releases)
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      assert_equal "false", parse_github_output(output_path)["update_needed"]
    end

    # Equal version
    with_github_output do |output_path, _dir|
      _out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_quick_outline.sh")],
        env: { "CURRENT_VERSION" => "2.3.1", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(releases)
      )
      assert status.success?
      assert_equal "false", parse_github_output(output_path)["update_needed"]
    end
  end

  def test_longbridge_desktop_upgrade_unchanged_and_contract_guards
    manifest = {
      "version" => "1.2.1",
      "assets" => [
        {
          "name" => "longbridge-v1.2.1-gabcdef1-macos-aarch64.dmg",
          "url" => "https://assets.lbkrs.com/github/release/longbridge-desktop/stable/longbridge-v1.2.1-gabcdef1-macos-aarch64.dmg",
          "sha256" => SHA_ARM
        },
        {
          "name" => "longbridge-v1.2.1-gabcdef1-macos-x86_64.dmg",
          "url" => "https://assets.lbkrs.com/github/release/longbridge-desktop/stable/longbridge-v1.2.1-gabcdef1-macos-x86_64.dmg",
          "sha256" => SHA_INTEL
        }
      ]
    }

    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_longbridge_desktop.sh")],
        env: { "CURRENT_VERSION" => "1.2.0,g7595e75", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(manifest)
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "true", outputs["update_needed"]
      assert_equal "1.2.1,gabcdef1", outputs["new_version"]
      assert_equal "1.2.1", outputs["new_version_display"]
      assert_equal SHA_ARM, outputs["arm_expected_sha"]
      assert_equal SHA_INTEL, outputs["intel_expected_sha"]
    end

    # Same version + build hash -> update_needed=false
    with_github_output do |output_path, _dir|
      _out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_longbridge_desktop.sh")],
        env: { "CURRENT_VERSION" => "1.2.1,gabcdef1", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(manifest)
      )
      assert status.success?
      assert_equal "false", parse_github_output(output_path)["update_needed"]
    end

    # Regression guard: asset URL changed from template
    drifted_manifest = Marshal.load(Marshal.dump(manifest))
    drifted_manifest["assets"][0]["url"] = "https://cdn.example.com/other/longbridge.dmg"
    with_github_output do |output_path, _dir|
      out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_longbridge_desktop.sh")],
        env: { "CURRENT_VERSION" => "1.2.0,g7595e75", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(drifted_manifest)
      )
      refute status.success?
      assert_includes out, "no longer matches the Cask URL template"
    end

    # Regression guard: missing -g<sha> build suffix
    no_build_manifest = Marshal.load(Marshal.dump(manifest))
    no_build_manifest["assets"][0]["name"] = "longbridge-v1.2.1-macos-aarch64.dmg"
    with_github_output do |output_path, _dir|
      out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_longbridge_desktop.sh")],
        env: { "CURRENT_VERSION" => "1.2.0,g7595e75", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate(no_build_manifest)
      )
      refute status.success?
      assert_includes out, "no -g<sha> build suffix"
    end
  end

  def test_adobe_downloader_parser
    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_adobe_downloader.sh")],
        env: { "CURRENT_VERSION" => "3.2.0", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate({ "tag_name" => "3.10.0" })
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "true", outputs["update_needed"]
      assert_equal "3.10.0", outputs["new_version"]
      assert_equal "https://github.com/X1a0He/Adobe-Downloader/releases/download/3.10.0/Adobe.Downloader.dmg", outputs["download_url"]
    end

    # Rejects v-prefixed tag
    with_github_output do |output_path, _dir|
      out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_adobe_downloader.sh")],
        env: { "CURRENT_VERSION" => "3.2.0", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate({ "tag_name" => "v3.3.0" })
      )
      refute status.success?
      assert_includes out, "Invalid version tag format"
    end

    # Downgrade guard
    with_github_output do |output_path, _dir|
      _out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_adobe_downloader.sh")],
        env: { "CURRENT_VERSION" => "3.10.0", "GITHUB_OUTPUT" => output_path },
        stdin: JSON.generate({ "tag_name" => "3.2.0" })
      )
      assert status.success?
      assert_equal "false", parse_github_output(output_path)["update_needed"]
    end
  end

  def test_eudic_sparkle_parser
    feed = <<~XML
      <?xml version="1.0" encoding="utf-8"?>
      <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
        <channel>
          <item>
            <enclosure url="https://static.eudic.net/pkg/eudicmac.dmg"
                       sparkle:version="1234"
                       sparkle:shortVersionString="26.10.0" />
          </item>
        </channel>
      </rss>
    XML

    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_eudic.sh")],
        env: { "CURRENT_VERSION" => "26.9.1", "GITHUB_OUTPUT" => output_path },
        stdin: feed
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "true", outputs["update_needed"]
      assert_equal "26.10.0", outputs["new_version"]
      assert_equal "26.10.0", outputs["new_version_display"]
      assert_equal "https://static.eudic.net/pkg/eudicmac.dmg", outputs["download_url"]
    end

    # Fails on missing shortVersionString
    with_github_output do |output_path, _dir|
      out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_eudic.sh")],
        env: { "CURRENT_VERSION" => "26.9.1", "GITHUB_OUTPUT" => output_path },
        stdin: "<rss><channel></channel></rss>"
      )
      refute status.success?
      assert_includes out, "Failed to parse Eudic version"
    end
  end

  def test_catalyst_browse_redirect_handles_crlf_case_and_multi_hops
    headers = "HTTP/1.1 302 Found\r\n" \
              "Location: https://support.d-imaging.sony.co.jp/intermediate\r\n\r\n" \
              "HTTP/2 302 \r\n" \
              "location: https://di.update.sony.net/NEX/fR3a8940b9/Catalyst_Browse.dmg\r\n\r\n"

    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_catalyst_browse_redirect.sh")],
        env: { "CURRENT_VERSION" => "2026.1.0,oldtoken", "GITHUB_OUTPUT" => output_path },
        stdin: headers
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "https://di.update.sony.net/NEX/fR3a8940b9/Catalyst_Browse.dmg", outputs["url"]
      assert_equal "fR3a8940b9", outputs["url_token"]
      assert_equal "2026.1.0,oldtoken", outputs["old_version"]
      assert_equal "true", outputs["download_needed"]
    end

    # Short-circuits when URL token is unchanged
    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_catalyst_browse_redirect.sh")],
        env: { "CURRENT_VERSION" => "2026.1.1,fR3a8940b9", "GITHUB_OUTPUT" => output_path },
        stdin: headers
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "fR3a8940b9", outputs["url_token"]
      assert_equal "false", outputs["download_needed"]
    end

    # Proceeds when FORCE_CHECK=true even if URL token is unchanged
    with_github_output do |output_path, _dir|
      _out, err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_catalyst_browse_redirect.sh")],
        env: {
          "CURRENT_VERSION" => "2026.1.1,fR3a8940b9",
          "FORCE_CHECK" => "true",
          "GITHUB_OUTPUT" => output_path
        },
        stdin: headers
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      assert_equal "true", parse_github_output(output_path)["download_needed"]
    end

    # Rejects unexpected redirect URL path
    with_github_output do |output_path, _dir|
      out, _err, status = run_cmd(
        ["bash", File.join(PARSERS_DIR, "parse_catalyst_browse_redirect.sh")],
        env: { "CURRENT_VERSION" => "2026.1.0,oldtoken", "GITHUB_OUTPUT" => output_path },
        stdin: "HTTP/2 302\r\nLocation: https://example.com/unexpected.dmg\r\n"
      )
      refute status.success?
      assert_includes out, "Failed to extract version token"
    end
  end

  def test_catalyst_browse_pkg_parser
    with_github_output do |output_path, dir|
      pkg_dir = File.join(dir, "expanded/App.pkg")
      FileUtils.mkdir_p(pkg_dir)
      File.write(File.join(pkg_dir, "PackageInfo"), <<~XML)
        <pkg-info format-version="2">
          <bundle-version>
            <bundle id="com.sony.SonyCreativeSoftware.Browse" CFBundleShortVersionString="2026.2.0" />
          </bundle-version>
        </pkg-info>
      XML

      _out, err, status = run_cmd(
        [RbConfig.ruby, File.join(PARSERS_DIR, "parse_catalyst_browse_pkg.rb")],
        env: {
          "EXPAND_PKG_DIR" => File.join(dir, "expanded"),
          "PKG_BASENAME" => "Catalyst Browse 2026.2.pkg",
          "URL_TOKEN" => "abc123",
          "OLD_VERSION" => "2026.1.1,fR3a8940b9",
          "GITHUB_OUTPUT" => output_path
        }
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal "true", outputs["update_needed"]
      assert_equal "2026.2.0,abc123", outputs["new_version"]
      assert_equal "2026.2.0", outputs["new_version_display"]

      # Fails when PKG filename major.minor disagrees with PackageInfo
      _out_mismatch, err_mismatch, status_mismatch = run_cmd(
        [RbConfig.ruby, File.join(PARSERS_DIR, "parse_catalyst_browse_pkg.rb")],
        env: {
          "EXPAND_PKG_DIR" => File.join(dir, "expanded"),
          "PKG_BASENAME" => "Catalyst Browse 2026.1.pkg",
          "URL_TOKEN" => "abc123",
          "OLD_VERSION" => "2026.1.1,fR3a8940b9",
          "GITHUB_OUTPUT" => output_path
        }
      )
      refute status_mismatch.success?
      assert_includes err_mismatch, "does not match PackageInfo major.minor"
    end
  end
end

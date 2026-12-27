require_relative "test_helper"

class UpdateRbTest < Minitest::Test
  include TestHelper

  UPDATE_RB = File.join(REPO_ROOT, ".github/actions/commit-update/update.rb")
  OLD_SHA = "a" * 64
  NEW_SHA = "b" * 64
  OLD_ARM_SHA = "c" * 64
  NEW_ARM_SHA = "d" * 64
  OLD_INTEL_SHA = "e" * 64
  NEW_INTEL_SHA = "f" * 64

  def setup_fixture(dir, token:, cask_body:, readme_body:)
    FileUtils.mkdir_p(File.join(dir, "Casks"))
    File.write(File.join(dir, "Casks", "#{token}.rb"), cask_body)
    File.write(File.join(dir, "README.md"), readme_body)
  end

  def run_update(dir, env)
    base_env = {
      "CASK_NAME" => "",
      "NEW_VERSION" => "",
      "NEW_SHA256" => "",
      "NEW_SHA256_ARM" => "",
      "NEW_SHA256_INTEL" => "",
      "DISPLAY_VERSION" => ""
    }
    run_cmd([RbConfig.ruby, UPDATE_RB], env: base_env.merge(env), chdir: dir)
  end

  def test_universal_sha_and_readme_update_with_default_display_version
    Dir.mktmpdir do |dir|
      setup_fixture(
        dir,
        token: "sample-app",
        cask_body: <<~RUBY,
          cask "sample-app" do
            version "1.0.0"
            sha256 "#{OLD_SHA}"
          end
        RUBY
        readme_body: <<~MD
          | 应用名称 | Cask 名称 | 当前版本 | 架构支持 | 官网/项目 |
          | --- | --- | --- | --- | --- |
          | Sample App | `sample-app` | 1.0.0 | Universal | [官网](https://example.com) |
        MD
      )

      _out, err, status = run_update(dir, {
        "CASK_NAME" => "sample-app",
        "NEW_VERSION" => "1.2.3",
        "NEW_SHA256" => NEW_SHA
      })

      assert status.success?, "Expected success, got stderr: #{err}"
      cask = File.read(File.join(dir, "Casks/sample-app.rb"))
      readme = File.read(File.join(dir, "README.md"))
      assert_includes cask, %(  version "1.2.3")
      assert_includes cask, %(  sha256 "#{NEW_SHA}")
      assert_includes readme, "| Sample App | `sample-app` | 1.2.3 | Universal |"
    end
  end

  def test_dual_arch_sha_and_explicit_display_version
    Dir.mktmpdir do |dir|
      setup_fixture(
        dir,
        token: "longbridge-desktop",
        cask_body: <<~RUBY,
          cask "longbridge-desktop" do
            version "1.2.0,g1111111"
            sha256 arm:   "#{OLD_ARM_SHA}",
                   intel: "#{OLD_INTEL_SHA}"
          end
        RUBY
        readme_body: "| 长桥 | `longbridge-desktop` | 1.2.0 | ARM64 + Intel | [官网](https://example.com) |\n"
      )

      _out, err, status = run_update(dir, {
        "CASK_NAME" => "longbridge-desktop",
        "NEW_VERSION" => "1.3.0,g2222222",
        "NEW_SHA256_ARM" => NEW_ARM_SHA,
        "NEW_SHA256_INTEL" => NEW_INTEL_SHA,
        "DISPLAY_VERSION" => "1.3.0"
      })

      assert status.success?, "Expected success, got stderr: #{err}"
      cask = File.read(File.join(dir, "Casks/longbridge-desktop.rb"))
      readme = File.read(File.join(dir, "README.md"))
      assert_includes cask, %(  version "1.3.0,g2222222")
      assert_includes cask, %(  sha256 arm:   "#{NEW_ARM_SHA}",)
      assert_includes cask, %(         intel: "#{NEW_INTEL_SHA}")
      assert_includes readme, "| 长桥 | `longbridge-desktop` | 1.3.0 | ARM64 + Intel |"
    end
  end

  def test_no_check_preserves_sha256_symbol
    Dir.mktmpdir do |dir|
      setup_fixture(
        dir,
        token: "eudic",
        cask_body: <<~RUBY,
          cask "eudic" do
            version "26.9.0"
            sha256 :no_check
          end
        RUBY
        readme_body: "| 欧路词典 | `eudic` | 26.9.0 | Universal | [官网](https://example.com) |\n"
      )

      _out, err, status = run_update(dir, {
        "CASK_NAME" => "eudic",
        "NEW_VERSION" => "26.9.1",
        "NEW_SHA256" => "no_check"
      })

      assert status.success?, "Expected success, got stderr: #{err}"
      cask = File.read(File.join(dir, "Casks/eudic.rb"))
      assert_includes cask, %(  version "26.9.1")
      assert_includes cask, "  sha256 :no_check"
    end
  end

  def test_aborts_when_no_check_on_checksummed_cask
    Dir.mktmpdir do |dir|
      setup_fixture(
        dir,
        token: "sample-app",
        cask_body: %(cask "sample-app" do\n  version "1.0.0"\n  sha256 "#{OLD_SHA}"\nend\n),
        readme_body: "| Sample | `sample-app` | 1.0.0 | Universal | [url](https://example.com) |\n"
      )

      _out, err, status = run_update(dir, {
        "CASK_NAME" => "sample-app",
        "NEW_VERSION" => "1.1.0",
        "NEW_SHA256" => "no_check"
      })

      refute status.success?
      assert_includes err, "sha256 :no_check"
    end
  end

  def test_aborts_when_version_missing_or_duplicated
    [
      %(cask "sample-app" do\n  sha256 "#{OLD_SHA}"\nend\n),
      %(cask "sample-app" do\n  version "1.0.0"\n  version "1.0.0"\n  sha256 "#{OLD_SHA}"\nend\n)
    ].each do |cask_body|
      Dir.mktmpdir do |dir|
        setup_fixture(
          dir,
          token: "sample-app",
          cask_body: cask_body,
          readme_body: "| Sample | `sample-app` | 1.0.0 | Universal | [url](https://example.com) |\n"
        )

        _out, err, status = run_update(dir, {
          "CASK_NAME" => "sample-app",
          "NEW_VERSION" => "1.1.0",
          "NEW_SHA256" => NEW_SHA
        })

        refute status.success?
        assert_includes err, "Expected exactly one match"
      end
    end
  end

  def test_missing_readme_version_cell_does_not_overwrite_architecture
    Dir.mktmpdir do |dir|
      cask = %(cask "sample-app" do\n  version "1.0.0"\n  sha256 "#{OLD_SHA}"\nend\n)
      readme = "| Sample | `sample-app` | Universal | [url](https://example.com) |\n"
      setup_fixture(dir, token: "sample-app", cask_body: cask, readme_body: readme)

      _out, err, status = run_update(dir, {
        "CASK_NAME" => "sample-app",
        "NEW_VERSION" => "1.1.0",
        "NEW_SHA256" => NEW_SHA
      })

      refute status.success?
      assert_includes err, "README.md version for sample-app"
      assert_equal cask, File.read(File.join(dir, "Casks/sample-app.rb"))
      assert_equal readme, File.read(File.join(dir, "README.md"))
    end
  end

  def test_aborts_when_readme_row_missing_or_duplicated
    [
      "| Other | `other-app` | 1.0.0 | Universal | [url](https://example.com) |\n",
      "| S1 | `sample-app` | 1.0.0 | Universal | [u](https://a.com) |\n| S2 | `sample-app` | 1.0.0 | Universal | [u](https://b.com) |\n"
    ].each do |readme_body|
      Dir.mktmpdir do |dir|
        setup_fixture(
          dir,
          token: "sample-app",
          cask_body: %(cask "sample-app" do\n  version "1.0.0"\n  sha256 "#{OLD_SHA}"\nend\n),
          readme_body: readme_body
        )

        _out, err, status = run_update(dir, {
          "CASK_NAME" => "sample-app",
          "NEW_VERSION" => "1.1.0",
          "NEW_SHA256" => NEW_SHA
        })

        refute status.success?
        assert_includes err, "Expected exactly one match"
      end
    end
  end
end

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
  SAMPLE_ROW = "| Sample | `sample-app` | 1.0.0 | Universal | [url](https://example.com) |\n"
  SAMPLE_UPDATE = { "CASK_NAME" => "sample-app", "NEW_VERSION" => "1.1.0", "NEW_SHA256" => NEW_SHA }.freeze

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

  def with_sample(readme, version: "1.0.0")
    Dir.mktmpdir do |dir|
      cask = %(cask "sample-app" do\n  version "#{version}"\n  sha256 "#{OLD_SHA}"\nend\n)
      setup_fixture(dir, token: "sample-app", cask_body: cask, readme_body: readme)
      yield dir, cask
    end
  end

  def assert_readme_rejected(readme, message, version: "1.0.0", update: SAMPLE_UPDATE)
    with_sample(readme, version: version) do |dir, cask|
      _out, err, status = run_update(dir, update)
      refute status.success?, "Unexpectedly updated #{readme.inspect}"
      assert_includes err, message
      assert_equal cask, File.read(File.join(dir, "Casks/sample-app.rb"))
      assert_equal readme, File.read(File.join(dir, "README.md"))
    end
  end

  def test_read_only_target_leaves_both_files_intact_and_allows_retry
    ["Casks/sample-app.rb", "README.md"].each do |target|
      with_sample(SAMPLE_ROW) do |dir, cask|
        path = File.join(dir, target)
        File.chmod(0444, path)
        out, err, status = run_update(dir, SAMPLE_UPDATE)

        refute status.success?, target
        assert_empty out
        assert_includes err, target
        assert_equal cask, File.binread(File.join(dir, "Casks/sample-app.rb"))
        assert_equal SAMPLE_ROW, File.binread(File.join(dir, "README.md"))
        assert_equal 0444, File.stat(path).mode & 07777

        File.chmod(0640, path)
        _out, err, status = run_update(dir, SAMPLE_UPDATE)
        assert status.success?, err
        assert_equal 0640, File.stat(path).mode & 07777
        assert_equal cask.sub("1.0.0", "1.1.0").sub(OLD_SHA, NEW_SHA), File.binread(File.join(dir, "Casks/sample-app.rb"))
        assert_equal SAMPLE_ROW.sub("1.0.0", "1.1.0"), File.binread(File.join(dir, "README.md"))
      end
    end
  end

  def test_rename_failure_preserves_originals_and_cleans_up
    ["Casks/sample-app.rb", "README.md"].each do |target|
      with_sample(SAMPLE_ROW) do |dir, cask|
        File.write(File.join(dir, "fail_rename.rb"), <<~'RUBY')
          module FailRename
            def rename(source, destination)
              raise Errno::EIO, "injected failure" if destination == ENV.fetch("FAIL_TARGET")
              super
            end
          end
          File.singleton_class.prepend(FailRename)
        RUBY
        cask_path = File.join(dir, "Casks/sample-app.rb")
        readme_path = File.join(dir, "README.md")
        File.chmod(0750, cask_path)
        File.chmod(0640, readme_path)
        env = SAMPLE_UPDATE.merge("RUBYOPT" => "-r./fail_rename", "FAIL_TARGET" => target)
        out, err, status = run_update(dir, env)

        refute status.success?
        assert_empty out
        assert_includes err, "Failed to replace #{target}"
        assert_includes err, "injected failure"
        assert_equal cask, File.binread(cask_path)
        assert_equal SAMPLE_ROW, File.binread(readme_path)
        assert_equal 0750, File.stat(cask_path).mode & 07777
        assert_equal 0640, File.stat(readme_path).mode & 07777
        assert_equal ["Casks", "README.md", "fail_rename.rb"], Dir.children(dir).sort
        assert_equal ["sample-app.rb"], Dir.children(File.join(dir, "Casks"))
      end
    end
  end

  def test_preserves_horizontal_padding_and_other_rows
    other = SAMPLE_ROW.sub("sample-app", "sample-app-pro")
    [
      SAMPLE_ROW.sub(" 1.0.0", "\t1.0.0"),
      "| Sample 1.0.0 |\t `sample-app` \t| \t1.0.0\t  | Universal | [url](https://example.com) | \t\r\n"
    ].each do |row|
      with_sample(other + row) do |dir|
        _out, err, status = run_update(dir, SAMPLE_UPDATE)
        assert status.success?, err
        assert_equal other + row.sub("\t1.0.0", "\t1.1.0"), File.read(File.join(dir, "README.md"))
      end
    end
  end

  def test_comma_version_fallback_can_be_read_on_the_next_update
    with_sample(SAMPLE_ROW, version: "1.0.0,old") do |dir|
      [["1.1.0,first", ""], ["1.1.0,second", ""], ["1.2.0,third", "1.2.0"]].each do |version, display|
        _out, err, status = run_update(dir, SAMPLE_UPDATE.merge("NEW_VERSION" => version, "DISPLAY_VERSION" => display))
        assert status.success?, err
        expected = display.empty? ? version : display
        assert_equal SAMPLE_ROW.sub("1.0.0", expected), File.read(File.join(dir, "README.md"))
      end
    end
  end

  def test_aborts_when_readme_version_is_stale
    ["0.9.0", "1.0.0,wrong"].each do |stale|
      assert_readme_rejected(SAMPLE_ROW.sub("1.0.0", stale), "README.md version for sample-app", version: "1.0.0,old")
    end
  end

  def test_rejects_a_display_version_that_the_next_update_cannot_read
    update = SAMPLE_UPDATE.merge("NEW_VERSION" => "1.1.0,new", "DISPLAY_VERSION" => "1.1.0,wrong")
    assert_readme_rejected(SAMPLE_ROW, "DISPLAY_VERSION", update: update)
  end

  def test_missing_readme_version_cell_does_not_overwrite_architecture
    assert_readme_rejected(SAMPLE_ROW.sub(" 1.0.0 |", ""), "README.md")
  end

  def test_aborts_when_readme_row_is_incomplete_or_malformed
    [
      "| Sample | `sample-app` | 1.0.0 |\n",
      "| Sample | `sample-app` | 1.0.0 | Universal |\n",
      SAMPLE_ROW.sub(" |\n", "\n"),
      SAMPLE_ROW.sub(" |\n", " | extra |\n"),
      SAMPLE_ROW.sub("Sample", "\t"),
      SAMPLE_ROW.sub("Universal", " \t"),
      SAMPLE_ROW.sub("[url](https://example.com)", ""),
      SAMPLE_ROW.sub("1.0.0", "\t"),
      SAMPLE_ROW.sub("1.0.0", "\n1.0.0")
    ].each { |row| assert_readme_rejected(row, "README.md") }
  end

  def test_aborts_when_readme_row_missing_or_duplicated
    [
      SAMPLE_ROW.sub("sample-app", "other-app"),
      SAMPLE_ROW * 2,
      SAMPLE_ROW + SAMPLE_ROW.sub("1.0.0", ""),
      SAMPLE_ROW + "| S2 |\t`sample-app`\t| invalid version |\n",
      "| S2 | `sample-app`\n" + SAMPLE_ROW
    ].each { |readme| assert_readme_rejected(readme, "Expected exactly one match") }
  end
end

require_relative "test_helper"

class ActionValidationTest < Minitest::Test
  include TestHelper

  COMMIT_VALIDATE = File.join(REPO_ROOT, ".github/actions/commit-update/validate_inputs.sh")
  DL_VALIDATE = File.join(REPO_ROOT, ".github/actions/download-verify/validate_inputs.sh")
  DL_VERIFY = File.join(REPO_ROOT, ".github/actions/download-verify/verify_file.sh")

  SHA_A = "a" * 64
  SHA_B = "b" * 64

  def valid_commit_env(overrides = {})
    {
      "CASK_NAME" => "adobe-downloader",
      "NEW_VERSION" => "3.3.0",
      "OLD_VERSION" => "3.2.0",
      "DISPLAY_VERSION" => "",
      "DOWNLOAD_URL" => "https://github.com/X1a0He/Adobe-Downloader/releases/tag/3.3.0",
      "NEW_SHA256" => SHA_A,
      "NEW_SHA256_INTEL" => "",
      "NEW_SHA256_ARM" => ""
    }.merge(overrides)
  end

  def valid_download_env(overrides = {})
    {
      "URL" => "https://example.com/app.dmg",
      "OUTPUT_PATH" => "/tmp/app.dmg",
      "MIN_SIZE" => "1024",
      "EXPECTED_SHA256" => ""
    }.merge(overrides)
  end

  def test_commit_validate_accepts_universal_dual_arch_and_no_check
    [
      valid_commit_env,
      valid_commit_env(
        "CASK_NAME" => "longbridge-desktop",
        "NEW_VERSION" => "1.3.0,g1234567",
        "DISPLAY_VERSION" => "1.3.0",
        "NEW_SHA256" => "",
        "NEW_SHA256_ARM" => SHA_A,
        "NEW_SHA256_INTEL" => SHA_B
      ),
      valid_commit_env("CASK_NAME" => "eudic", "NEW_SHA256" => "no_check")
    ].each do |env|
      _out, err, status = run_cmd(["bash", COMMIT_VALIDATE], env: env)
      assert status.success?, "Expected success for #{env.inspect}, got stderr: #{err}"
    end
  end

  def test_commit_validate_rejects_bad_cask_name_and_missing_file
    [
      valid_commit_env("CASK_NAME" => ""),
      valid_commit_env("CASK_NAME" => "Adobe_Downloader"),
      valid_commit_env("CASK_NAME" => "../escape"),
      valid_commit_env("CASK_NAME" => "non-existent-cask")
    ].each do |env|
      out, _err, status = run_cmd(["bash", COMMIT_VALIDATE], env: env)
      refute status.success?, "Expected failure for CASK_NAME=#{env['CASK_NAME']}, stdout: #{out}"
    end
  end

  def test_commit_validate_rejects_bad_versions_and_injection_strings
    [
      valid_commit_env("NEW_VERSION" => ""),
      valid_commit_env("NEW_VERSION" => "$(id)"),
      valid_commit_env("NEW_VERSION" => "1.0.0;rm -rf /"),
      valid_commit_env("NEW_VERSION" => "-1.0.0"),
      valid_commit_env("OLD_VERSION" => "1.0 0"),
      valid_commit_env("DISPLAY_VERSION" => "1.0`id`")
    ].each do |env|
      out, _err, status = run_cmd(["bash", COMMIT_VALIDATE], env: env)
      refute status.success?, "Expected failure for version env #{env.inspect}, stdout: #{out}"
    end
  end

  def test_commit_validate_rejects_bad_urls_and_sha_combinations
    [
      valid_commit_env("DOWNLOAD_URL" => ""),
      valid_commit_env("DOWNLOAD_URL" => "http://example.com/file.dmg"),
      valid_commit_env("DOWNLOAD_URL" => "https://example.com/file with spaces.dmg"),
      valid_commit_env("NEW_SHA256" => SHA_A, "NEW_SHA256_ARM" => SHA_B),
      valid_commit_env("NEW_SHA256" => ""),
      valid_commit_env("NEW_SHA256" => "", "NEW_SHA256_ARM" => SHA_A),
      valid_commit_env("NEW_SHA256" => "", "NEW_SHA256_INTEL" => SHA_B),
      valid_commit_env("NEW_SHA256" => "not-a-sha"),
      valid_commit_env("NEW_SHA256" => "", "NEW_SHA256_ARM" => "A" * 64, "NEW_SHA256_INTEL" => SHA_B)
    ].each do |env|
      out, _err, status = run_cmd(["bash", COMMIT_VALIDATE], env: env)
      refute status.success?, "Expected failure for #{env.inspect}, stdout: #{out}"
    end
  end

  def test_download_validate_inputs
    [
      valid_download_env,
      valid_download_env("EXPECTED_SHA256" => SHA_A)
    ].each do |env|
      _out, err, status = run_cmd(["bash", DL_VALIDATE], env: env)
      assert status.success?, "Expected success, got stderr: #{err}"
    end

    [
      valid_download_env("URL" => "http://example.com/app.dmg"),
      valid_download_env("URL" => "https://example.com/a b.dmg"),
      valid_download_env("OUTPUT_PATH" => ""),
      valid_download_env("MIN_SIZE" => "10MB"),
      valid_download_env("EXPECTED_SHA256" => "xyz")
    ].each do |env|
      out, _err, status = run_cmd(["bash", DL_VALIDATE], env: env)
      refute status.success?, "Expected failure for #{env.inspect}, stdout: #{out}"
    end
  end

  def test_download_verify_file_success_and_failures
    with_github_output do |output_path, dir|
      payload = "hello-homebrew-cask-binary"
      expected_sha = Digest::SHA256.hexdigest(payload)
      file_path = File.join(dir, "sample.dmg")
      File.write(file_path, payload)

      _out, err, status = run_cmd(
        ["bash", DL_VERIFY],
        env: {
          "OUTPUT_PATH" => file_path,
          "MIN_SIZE" => payload.bytesize.to_s,
          "EXPECTED_SHA256" => expected_sha,
          "GITHUB_OUTPUT" => output_path
        }
      )
      assert status.success?, "Expected success, got stderr: #{err}"
      outputs = parse_github_output(output_path)
      assert_equal expected_sha, outputs["sha256"]
      assert_equal payload.bytesize.to_s, outputs["file_size"]

      # Fails when file is smaller than MIN_SIZE
      out_small, _err, status_small = run_cmd(
        ["bash", DL_VERIFY],
        env: {
          "OUTPUT_PATH" => file_path,
          "MIN_SIZE" => (payload.bytesize + 1).to_s,
          "EXPECTED_SHA256" => "",
          "GITHUB_OUTPUT" => output_path
        }
      )
      refute status_small.success?
      assert_includes out_small, "too small"

      # Fails when SHA256 mismatches
      out_bad_sha, _err, status_bad_sha = run_cmd(
        ["bash", DL_VERIFY],
        env: {
          "OUTPUT_PATH" => file_path,
          "MIN_SIZE" => "1",
          "EXPECTED_SHA256" => SHA_A,
          "GITHUB_OUTPUT" => output_path
        }
      )
      refute status_bad_sha.success?
      assert_includes out_bad_sha, "SHA256 mismatch"

      # Fails when file does not exist
      out_missing, _err, status_missing = run_cmd(
        ["bash", DL_VERIFY],
        env: {
          "OUTPUT_PATH" => File.join(dir, "missing.dmg"),
          "MIN_SIZE" => "1",
          "EXPECTED_SHA256" => "",
          "GITHUB_OUTPUT" => output_path
        }
      )
      refute status_missing.success?
      assert_includes out_missing, "file not found"
    end
  end
end

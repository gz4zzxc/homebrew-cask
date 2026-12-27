require "yaml"
require_relative "test_helper"

class RepoConsistencyTest < Minitest::Test
  include TestHelper

  def cask_files
    Dir.glob(File.join(REPO_ROOT, "Casks/*.rb")).sort
  end

  def readme_versions
    rows = {}
    File.readlines(File.join(REPO_ROOT, "README.md")).each do |line|
      cells = line.chomp.split("|", -1).map { |cell| cell.gsub(/\A[ \t]+|[ \t]+\z/, "") }
      token = cells[2].to_s[/\A`([a-z0-9-]+)`\z/, 1]
      next unless cells.first == "" && token

      refute rows.key?(token), "Duplicate README row for #{token}"
      assert_equal 7, cells.size, "Expected five cells between outer pipes for #{token}"
      assert_empty cells.last, "Unexpected text after README row for #{token}"
      refute_includes cells[1..5], "", "Expected nonempty README cells for #{token}"
      rows[token] = cells[3]
    end
    rows
  end

  def test_casks_and_readme_version_table_are_in_sync
    readme = readme_versions
    tokens = cask_files.map { |path| File.basename(path, ".rb") }

    assert_equal tokens.sort, readme.keys.sort, "README version table tokens must match Casks/*.rb"

    cask_files.each do |path|
      token = File.basename(path, ".rb")
      content = File.read(path)
      version_match = content.match(/^  version "([^"]+)"$/)
      assert version_match, "Expected version stanza in #{path}"
      version = version_match[1]
      assert_includes [version, version.partition(",").first], readme[token], "README version mismatch for #{token}"
    end
  end

  def test_casks_and_update_workflows_match_one_to_one
    cask_tokens = cask_files.map { |path| File.basename(path, ".rb") }.sort
    workflow_tokens = Dir.glob(File.join(REPO_ROOT, ".github/workflows/update-*.yml")).map do |path|
      File.basename(path, ".yml").sub(/\Aupdate-/, "")
    end.sort

    assert_equal cask_tokens, workflow_tokens, "Each cask must have a matching update-<token>.yml workflow"
  end

  def test_casks_have_required_stanzas
    cask_files.each do |path|
      content = File.read(path)
      token = File.basename(path, ".rb")
      assert_match(/^  livecheck do$/, content, "#{token} must define livecheck")
      assert_match(/^  depends_on /, content, "#{token} must define depends_on")
      assert_match(/^  zap /, content, "#{token} must define zap")
      if content.match?(/^  pkg /)
        assert_match(/^  uninstall /, content, "#{token} uses pkg and must define uninstall")
      end
    end
  end

  def test_all_ruby_files_pass_syntax_check
    ruby_files = Dir.glob(File.join(REPO_ROOT, "{Casks,test}/**/*.rb")) +
                 Dir.glob(File.join(REPO_ROOT, ".github/**/*.rb"))
    refute_empty ruby_files

    ruby_files.sort.each do |path|
      _out, err, status = run_cmd([RbConfig.ruby, "-c", path])
      assert status.success?, "Ruby syntax error in #{path}: #{err}"
    end
  end

  def test_all_shell_scripts_pass_syntax_check
    sh_files = Dir.glob(File.join(REPO_ROOT, ".github/**/*.sh")).sort
    refute_empty sh_files

    sh_files.each do |path|
      _out, err, status = run_cmd(["bash", "-n", path])
      assert status.success?, "Bash syntax error in #{path}: #{err}"
    end
  end

  def test_workflows_and_actions_are_valid_yaml_with_hybrid_update_jobs
    yaml_files = Dir.glob(File.join(REPO_ROOT, ".github/workflows/*.yml")) +
                 Dir.glob(File.join(REPO_ROOT, ".github/actions/*/action.yml"))
    refute_empty yaml_files

    yaml_files.sort.each do |path|
      data = YAML.safe_load(File.read(path))
      assert_kind_of Hash, data, "Expected YAML mapping in #{path}"
    end

    Dir.glob(File.join(REPO_ROOT, ".github/workflows/update-*.yml")).sort.each do |path|
      workflow = YAML.safe_load(File.read(path))
      jobs = workflow.fetch("jobs")
      check_job = jobs.fetch("check")
      update_job = jobs.fetch("update")

      assert_equal "ubuntu-latest", check_job["runs-on"], "#{path} check job must run on ubuntu-latest"
      assert_equal "macos-latest", update_job["runs-on"], "#{path} update job must run on macos-latest"
      assert_equal "check", update_job["needs"], "#{path} update job must depend on check"
      assert_kind_of Hash, update_job["concurrency"], "#{path} update job must define concurrency"
      assert_nil workflow["concurrency"], "#{path} must not define top-level concurrency"
    end
  end
end

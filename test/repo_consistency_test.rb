require_relative "test_helper"

class RepoConsistencyTest < Minitest::Test
  include TestHelper

  def cask_files
    Dir.glob(File.join(REPO_ROOT, "Casks/*.rb")).sort
  end

  def readme_versions
    rows = {}
    File.readlines(File.join(REPO_ROOT, "README.md")).each do |line|
      match = line.match(/^\|[^|\n]+\|\s*`([a-z0-9-]+)`\s*\|\s*([^|\n ]+)\s*\|/)
      next unless match

      rows[match[1]] = match[2]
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
      display_version = version_match[1].split(",").first
      assert_equal display_version, readme[token], "README version mismatch for #{token}"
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
end

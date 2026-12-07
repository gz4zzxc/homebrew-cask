require "digest"
require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"

module TestHelper
  REPO_ROOT = File.expand_path("..", __dir__)

  def run_cmd(cmd, env: {}, stdin: nil, chdir: REPO_ROOT)
    stdout, stderr, status = Open3.capture3(env, *cmd, stdin_data: stdin, chdir: chdir)
    [stdout, stderr, status]
  end

  def parse_github_output(path)
    result = {}
    return result unless File.exist?(path)

    File.readlines(path).each do |line|
      stripped = line.chomp
      next if stripped.empty?

      key, value = stripped.split("=", 2)
      result[key] = value unless key.nil?
    end
    result
  end

  def with_github_output
    Dir.mktmpdir do |dir|
      output_path = File.join(dir, "github_output.txt")
      File.write(output_path, "")
      yield output_path, dir
    end
  end
end

require "tempfile"

# Inputs have already been validated by the composite action.
def replace_once(text, pattern)
  abort "Expected exactly one match for #{pattern.inspect}" unless text.scan(pattern).size == 1
  text.sub(pattern) { yield Regexp.last_match }
end

def valid_display?(display, version)
  display == version || display == version.partition(",").first
end

def with_staged_update(path, content)
  stat = File.lstat(path)
  abort "Expected a regular file: #{path}" unless stat.file?
  # Renaming in a writable directory could otherwise replace a read-only file.
  raise Errno::EACCES, path unless File.writable?(path) && (stat.mode & 0222) != 0

  Tempfile.create(".#{File.basename(path)}.", File.dirname(path)) do |file|
    begin
      file.binmode
      raise IOError, "Short write" unless file.write(content) == content.bytesize
      file.flush
      file.chmod(stat.mode & 07777)
      file.close
    rescue SystemCallError, IOError => error
      abort "Failed to stage #{path}: #{error.message}"
    end
    yield file.path
  end
end

def replace_pair(path, staged_cask, staged_readme)
  # Each rename is atomic. Keep the original cask until the README rename succeeds.
  backup = "#{staged_cask}.bak"
  File.link(path, backup)
  begin
    File.rename(staged_cask, path)
  rescue StandardError => error
    File.unlink(backup)
    abort "Failed to replace #{path}: #{error.message}"
  end

  begin
    File.rename(staged_readme, "README.md")
  rescue StandardError => error
    message = "Failed to replace README.md: #{error.message}"
    begin
      File.rename(backup, path)
    rescue StandardError => rollback_error
      abort "#{message}. Failed to restore #{path}: #{rollback_error.message}. Original saved at #{backup}"
    end
    abort "#{message}. Restored #{path}"
  end

  begin
    File.unlink(backup)
  rescue SystemCallError => error
    abort "Both files updated but failed to remove #{backup}: #{error.message}"
  end
end

token = ENV.fetch("CASK_NAME")
version = ENV.fetch("NEW_VERSION")
path = "Casks/#{token}.rb"
old_version = nil
cask = replace_once(File.read(path), /^  version "([^"\n]+)"$/) do |match|
  old_version = match[1]
  %(  version "#{version}")
end

new_sha256 = ENV.fetch("NEW_SHA256")
if new_sha256.empty?
  cask = replace_once(cask, /^(  sha256 arm: +)"[0-9a-f]{64}",$/) do |match|
    %(#{match[1]}"#{ENV.fetch("NEW_SHA256_ARM")}",)
  end
  cask = replace_once(cask, /^( +intel: +)"[0-9a-f]{64}"$/) do |match|
    %(#{match[1]}"#{ENV.fetch("NEW_SHA256_INTEL")}")
  end
elsif new_sha256 == "no_check"
  abort "Expected exactly one `sha256 :no_check` in #{path}" unless cask.scan(/^  sha256 :no_check$/).size == 1
else
  cask = replace_once(cask, /^  sha256 "[0-9a-f]{64}"$/) { %(  sha256 "#{new_sha256}") }
end

display = ENV.fetch("DISPLAY_VERSION", "")
display = version if display.empty?
abort "DISPLAY_VERSION does not match NEW_VERSION for #{token}" unless valid_display?(display, version)

# Count the token even if its row ends here or has a malformed version cell.
token_row = /^[ \t]*\|[^|\r\n]*\|[ \t]*`#{Regexp.escape(token)}`[ \t]*(?:\|[^\r\n]*)?(?=\r?$)/
readme = replace_once(File.read("README.md"), token_row) do |match|
  cells = match[0].split("|", -1)
  unless cells.size == 7 && cells.last.match?(/\A[ \t]*\z/) && cells[1..5].all? { |cell| cell.match?(/\S/) }
    abort "Expected five nonempty cells between outer pipes in README.md row for #{token}"
  end

  current = cells[3].match(/\A([ \t]*)(\S+)([ \t]*)\z/)
  unless current && valid_display?(current[2], old_version)
    abort "README.md version for #{token} does not match #{path} (#{old_version})"
  end
  cells[3] = "#{current[1]}#{display}#{current[3]}"
  cells.join("|")
end

begin
  with_staged_update(path, cask) do |staged_cask|
    with_staged_update("README.md", readme) do |staged_readme|
      replace_pair(path, staged_cask, staged_readme)
    end
  end
rescue SystemCallError, IOError => error
  abort "Failed to update #{path} and README.md: #{error.message}"
end

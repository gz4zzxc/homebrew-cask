# Inputs have already been validated by the composite action.
def replace_once(text, pattern)
  abort "Expected exactly one match for #{pattern.inspect}" unless text.scan(pattern).size == 1
  text.sub(pattern) { yield Regexp.last_match }
end

def valid_display?(display, version)
  display == version || display == version.partition(",").first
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

File.write(path, cask)
File.write("README.md", readme)

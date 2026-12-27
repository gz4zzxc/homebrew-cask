# Inputs have already been validated by the composite action.
def replace_once(text, pattern)
  abort "Expected exactly one match for #{pattern.inspect}" unless text.scan(pattern).size == 1
  text.sub(pattern) { yield Regexp.last_match }
end

token = ENV.fetch("CASK_NAME")
version = ENV.fetch("NEW_VERSION")
path = "Casks/#{token}.rb"
old_display = nil
cask = replace_once(File.read(path), /^  version "([^"\n]+)"$/) do |match|
  old_display = match[1].split(",", 2).first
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

display = ENV.fetch("DISPLAY_VERSION")
display = version if display.empty?
row = /^(\|[^|\n]+\| *`#{Regexp.escape(token)}` *\| *)([^|\n ]+)( *\|)/
readme = replace_once(File.read("README.md"), row) do |match|
  abort "README.md version for #{token} does not match #{path} (expected #{old_display})" unless match[2] == old_display
  "#{match[1]}#{display}#{match[3]}"
end

File.write(path, cask)
File.write("README.md", readme)

# Inputs have already been validated by the composite action.
def replace_once(text, pattern)
  abort "Expected exactly one match for #{pattern.inspect}" unless text.scan(pattern).size == 1
  text.sub(pattern) { yield Regexp.last_match }
end

token = ENV.fetch("CASK_NAME")
version = ENV.fetch("NEW_VERSION")
path = "Casks/#{token}.rb"
cask = replace_once(File.read(path), /^  version "[^"]+"$/) { %(  version "#{version}") }

if ENV.fetch("NEW_SHA256").empty?
  cask = replace_once(cask, /^(  sha256 arm: +)"[0-9a-f]{64}",$/) do |match|
    %(#{match[1]}"#{ENV.fetch("NEW_SHA256_ARM")}",)
  end
  cask = replace_once(cask, /^( +intel: +)"[0-9a-f]{64}"$/) do |match|
    %(#{match[1]}"#{ENV.fetch("NEW_SHA256_INTEL")}")
  end
else
  cask = replace_once(cask, /^  sha256 "[0-9a-f]{64}"$/) { %(  sha256 "#{ENV.fetch("NEW_SHA256")}") }
end

display = ENV.fetch("DISPLAY_VERSION")
display = version if display.empty?
row = /^(\|[^|\n]+\| *`#{Regexp.escape(token)}` *\| *)[^|\n ]+( *\|)/
readme = replace_once(File.read("README.md"), row) { |m| "#{m[1]}#{display}#{m[2]}" }

File.write(path, cask)
File.write("README.md", readme)

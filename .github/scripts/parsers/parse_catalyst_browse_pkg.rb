#!/usr/bin/env ruby
require "rexml/document"

root = ENV.fetch("EXPAND_PKG_DIR")
pkg_basename = ENV.fetch("PKG_BASENAME")
url_token = ENV.fetch("URL_TOKEN")
old_version = ENV.fetch("OLD_VERSION")
github_output = ENV.fetch("GITHUB_OUTPUT")

pkg_filename_match = pkg_basename.match(/\ACatalyst Browse (\d+\.\d+)\.pkg\z/)
unless pkg_filename_match
  warn "::error::Unexpected PKG filename format: #{pkg_basename}"
  exit 1
end

versions = Dir.glob(File.join(root, "**", "PackageInfo")).flat_map do |info_path|
  doc = REXML::Document.new(File.read(info_path))
  doc.elements.to_a("//bundle").map do |el|
    bid = el.attributes["CFBundleIdentifier"] || el.attributes["id"]
    el.attributes["CFBundleShortVersionString"] if bid == "com.sony.SonyCreativeSoftware.Browse"
  end
end.compact.uniq

unless versions.size == 1
  warn "::error::Expected exactly 1 CFBundleShortVersionString in PackageInfo, got #{versions.inspect}"
  exit 1
end

actual_version = versions.first
unless actual_version.match?(/\A\d+(?:\.\d+)+\z/)
  warn "::error::Invalid Catalyst Browse version from PackageInfo: #{actual_version.empty? ? '<empty>' : actual_version}"
  exit 1
end

expected_major_minor = actual_version.split(".")[0, 2].join(".")
if pkg_basename != "Catalyst Browse #{expected_major_minor}.pkg"
  warn "::error::PKG filename (#{pkg_basename}) does not match PackageInfo major.minor (#{expected_major_minor} from #{actual_version})"
  exit 1
end

puts "PKG filename: #{pkg_basename}"
puts "Actual version in PackageInfo: #{actual_version}"

new_version = "#{actual_version},#{url_token}"
puts "Latest version: #{new_version}"

if new_version == old_version
  puts "::notice::Already at latest version: #{old_version}"
  File.open(github_output, "a") { |f| f.puts("update_needed=false") }
  exit 0
end

puts "::notice::New version available: #{new_version}"

File.open(github_output, "a") do |f|
  f.puts("new_version=#{new_version}")
  f.puts("new_version_display=#{actual_version}")
  f.puts("update_needed=true")
  f.puts("old_version=#{old_version}")
end

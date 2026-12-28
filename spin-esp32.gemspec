# frozen_string_literal: true

require_relative "lib/spin_esp32"

Gem::Specification.new do |spec|
  spec.name = "spin-esp32"
  spec.version = SpinEsp32::VERSION
  spec.authors = ["SpinEsp32 contributors"]
  spec.summary = "Ruby programs as firmware for the ESP32-S3."
  spec.description = "Compiles Ruby with Spinel, builds an ESP32-S3 image with the Arduino core, and runs it on the board or in QEMU."
  spec.license = "MIT"
  spec.homepage = "https://github.com/rubyspins/spin-esp32"
  spec.metadata = { "changelog_uri" => "https://github.com/rubyspins/spin-esp32/blob/main/CHANGELOG.md",
                   "source_code_uri" => "https://github.com/rubyspins/spin-esp32",
                   "rubygems_mfa_required" => "true" }
  spec.required_ruby_version = ">= 3.2"

  # Explicit file list works before the first git commit and ships both require spellings.
  spec.files = [
    "LICENSE",
    "README.md",
    "CHANGELOG.md",
    "exe/spin-esp32",
    *Dir.glob("{board,examples,tool}/**/*.{rb,c,ino}", base: __dir__).sort,
    "spin.toml",
    "spin-esp32.rb",
    "spin_esp32.rb",
    *Dir.glob("lib/**/*.rb", base: __dir__).sort,
    *Dir.glob("sig/**/*.rbs", base: __dir__).sort
  ].uniq
  spec.bindir = "exe"
  spec.executables = ["spin-esp32"]
  spec.require_paths = ["lib"]
  # rbs -I sig validate checks the signatures in sig/ (bin/verify runs it).
  spec.add_development_dependency "rbs", ">= 3.4", "< 5"
end

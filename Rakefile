# frozen_string_literal: true

require "etc"
require "rake/testtask"

BUILD = File.join(__dir__, "build")
SPINEL_PIN = File.read(File.join(__dir__, "spinel.pin")).strip
SPINEL_DIR = ENV.fetch("SPINEL_DIR", File.join(BUILD, "spinel-#{SPINEL_PIN}"))
SPINEL_BIN = File.join(SPINEL_DIR, "bin")
SPINEL = File.join(SPINEL_BIN, "spinel")
FLUXPINEL = File.join(SPINEL_BIN, "fluxpinel")

def fetch(repo, commit, dir)
  sh "git", "init", "-q", dir
  sh "git", "-C", dir, "fetch", "-q", "--depth", "1", repo, commit
  sh "git", "-C", dir, "checkout", "-q", "FETCH_HEAD"
end

file(SPINEL) do
  fetch("https://github.com/matz/spinel.git", SPINEL_PIN, SPINEL_DIR)
  sh "make", "-C", SPINEL_DIR, "deps"
  sh "make", "-C", SPINEL_DIR, "-j#{Etc.nprocessors}"
end

file(FLUXPINEL => SPINEL) do
  sh "make", "-C", SPINEL_DIR, "-j#{Etc.nprocessors}", "fluxpinel"
end

task spinel_path: FLUXPINEL do
  ENV["PATH"] = [SPINEL_BIN, ENV["PATH"]].join(File::PATH_SEPARATOR)
end

Rake::TestTask.new do |t|
  t.pattern = "test/**/*_test.rb"
end

task test: :spinel_path

task default: :test

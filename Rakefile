# frozen_string_literal: true

require "etc"

SPINEL_PIN = File.read("spinel.pin").strip
SPINEL_DIR = ENV.fetch("SPINEL_DIR", File.join(Dir.pwd, "build", "spinel-#{SPINEL_PIN}"))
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

# Puts the spinel and the fluxpinel first on PATH.
task spinel_path: FLUXPINEL do
  ENV["PATH"] = [SPINEL_BIN, ENV["PATH"]].join(File::PATH_SEPARATOR)
end

desc "Run the tests with the spinel and the fluxpinel of spinel.pin, or of SPINEL_DIR"
task test: :spinel_path do
  sh "bundle", "exec", "ruby", "test/refusal_test.rb"
end

desc "Check the code with RuboCop's Lint"
task :lint do
  sh "bundle", "exec", "rubocop", "Gemfile", "Rakefile", "rubocop-spinelable.gemspec", "lib", "test/refusal_test.rb"
end

task default: %w[lint test]

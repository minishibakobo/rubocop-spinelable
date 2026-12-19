require_relative "lib/plugins"

Plugins.add(ARGV.first || "x")
Plugins.run(ARGV.last || "plugin.rb")

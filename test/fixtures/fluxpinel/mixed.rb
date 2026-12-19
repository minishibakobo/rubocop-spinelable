path = ARGV.first || "plugin.rb"
load(path)
code = gets.to_s
eval(code)

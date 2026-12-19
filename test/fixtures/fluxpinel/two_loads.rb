def run(first, second)
  load(first)
  load(second)
end

run(ARGV[0] || "a.rb", ARGV[1] || "b.rb")

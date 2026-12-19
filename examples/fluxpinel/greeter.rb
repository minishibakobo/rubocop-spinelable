class Greeter
  def self.add(name)
    define_method("hello_#{name}") { "hello #{name}" }
  end
end

Greeter.add(ARGV.first || "world")
puts Greeter.new.respond_to?(:hello_world)

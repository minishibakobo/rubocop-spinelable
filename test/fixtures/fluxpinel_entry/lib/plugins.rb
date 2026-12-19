module Plugins
  def self.add(name)
    define_method("hello_#{name}") { name }
  end

  def self.run(path)
    load(path)
  end
end

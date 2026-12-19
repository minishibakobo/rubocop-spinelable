class Plugins
  def self.add(names)
    names.each { |n| define_method(n) { n }; load(n) }
  end
end

Plugins.add(ARGV)

class Example
  class << self
    def answer
      42
    end
  end
end

t = Thread.new { Example.answer }
puts t.value

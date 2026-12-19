# rubocop-spinelable

> [!WARNING]
> **Experimental.** The cops, their configuration and their output may change at any time.

A RuboCop plugin that reports Ruby code that is not Spinelable: code the
[Spinel](https://github.com/matz/spinel) compiler refuses to compile. It
runs `spinel --emit-types`, which compiles the program without writing a
binary, and reports the refusals it prints as offenses at their lines.

With [Fluxpinel](https://github.com/matz/spinel/blob/master/fluxpinel/README.md),
the interpreter of Spinel, set up, the plugin also runs
`fluxpinel compile --select --dry-run` and sorts each refusal into one of
two cops:

| Cop | Default severity | Reports |
|---|---|---|
| `Spinelable/Refusal` | error | a refusal that keeps the program from being a Spinel binary |
| `Spinelable/InterpreterPlace` | warning | a refusal that the interpreter of Fluxpinel runs, with Spinel compiling the rest of the program |

Without `Fluxpinel` set, every refusal is a `Spinelable/Refusal`.

## Requirements

- Ruby 3.2 or later
- RuboCop 1.72 or later
- A `spinel` executable, built from source as the
  [Spinel README](https://github.com/matz/spinel#quick-start) describes.
  The offenses are the refusals of the `spinel` you run.
- For `Spinelable/InterpreterPlace`: Fluxpinel, built with
  `make fluxpinel` in the Spinel checkout, which puts `bin/fluxpinel`
  beside `bin/spinel`. It needs libffi.

## Installation

```ruby
# Gemfile
gem "rubocop-spinelable", github: "minishibakobo/rubocop-spinelable"
```

```yaml
# .rubocop.yml
plugins:
  - rubocop-spinelable
```

## Configuration

```yaml
Spinelable/Refusal:
  Command: spinel        # a command on PATH, or a path to the executable
  Fluxpinel: fluxpinel   # optional: a command on PATH, or a path to bin/fluxpinel
  Entry: app.rb          # optional: the program's main file
```

The settings of `Spinelable/Refusal` serve both cops.

- `Entry` is a path relative to the `.rubocop.yml` that applies to the
  inspected files. The cops compile that program, with every file it
  requires, and report in each inspected file the refusals that fall in it.
- Without `Entry`, each inspected file is compiled as a program of its own,
  with the files it requires.
- For a library, set `Entry` to a script that calls its API.
- `fluxpinel` runs in the directory of that `.rubocop.yml`. When the
  program (`Entry`, or the inspected file) is not under that directory,
  every refusal is a `Spinelable/Refusal`.
- When `spinel` or `fluxpinel` cannot be run or writes no result, a
  `Spinelable/Refusal` offense is on line 1 and its message says why.

### Accepting Fluxpinel

When all the refusals of a program are `Spinelable/InterpreterPlace`
offenses, `fluxpinel compile --select` builds the program as a Spinel
binary with the interpreter for those places. To accept such a program,
set the severity of the cop to `info`:

```yaml
Spinelable/InterpreterPlace:
  Severity: info
```

RuboCop then prints those offenses and exits with status 0. A
`Spinelable/Refusal` offense still fails the run.

## Examples

The files are in [`examples/`](examples).

### Spinelable

A singleton class and a thread compile:

```ruby
# examples/spinelable.rb
class Example
  class << self
    def answer
      42
    end
  end
end

t = Thread.new { Example.answer }
puts t.value
```

```console
$ bundle exec rubocop --only Spinelable/Refusal,Spinelable/InterpreterPlace examples/spinelable.rb
Inspecting 1 file
.

1 file inspected, no offenses detected
```

### Not Spinelable

`eval` of a string read at run time is refused:

```ruby
# examples/not_spinelable.rb
code = gets.to_s
eval(code)
```

```console
$ bundle exec rubocop --only Spinelable/Refusal,Spinelable/InterpreterPlace examples/not_spinelable.rb
Inspecting 1 file
E

Offenses:

examples/not_spinelable.rb:2:1: E: Spinelable/Refusal: unsupported eval of a runtime string is not supported by AOT compilation (define the code statically): node 5 (CallNode eval) recv=-/ty-1 argc=1 arg0ty6
eval(code)
^^^^^^^^^^

1 file inspected, 1 offense detected
```

### Spinelable with Fluxpinel

`define_method` with a name made at run time is refused by Spinel, and
the interpreter of Fluxpinel runs it:

```yaml
# examples/fluxpinel/.rubocop.yml
plugins:
  - rubocop-spinelable

Spinelable/Refusal:
  Fluxpinel: fluxpinel
```

```ruby
# examples/fluxpinel/greeter.rb
class Greeter
  def self.add(name)
    define_method("hello_#{name}") { "hello #{name}" }
  end
end

Greeter.add(ARGV.first || "world")
puts Greeter.new.respond_to?(:hello_world)
```

```console
$ bundle exec rubocop --only Spinelable/Refusal,Spinelable/InterpreterPlace examples/fluxpinel/greeter.rb
Inspecting 1 file
W

Offenses:

examples/fluxpinel/greeter.rb:3:1: W: Spinelable/InterpreterPlace: Module#define_method with a non-literal name is not supported; use a literal Symbol or String (see docs/limitations.md); Fluxpinel: the interpreter runs the define_method (the compiled part does not see a method that it defines)
    define_method("hello_#{name}") { "hello #{name}" }
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

1 file inspected, 1 offense detected
```

## What it reports

The offenses are the compile-time refusals `spinel` prints, with its own
messages. Spinel's
[limitations](https://github.com/matz/spinel/blob/master/docs/limitations.md)
list what it refuses.

With `Fluxpinel` set, the cops sort the refusals as
`fluxpinel compile --select --dry-run` does:

- A refusal is a `Spinelable/InterpreterPlace` offense when Fluxpinel says
  that its interpreter runs the place. Its message ends with what
  Fluxpinel says of the place.
- Any other refusal is a `Spinelable/Refusal` offense: Fluxpinel has no
  rule for the place. With one such place, the binary of
  `fluxpinel compile` is no Spinel binary: its interpreter runs the whole
  program.
- Fluxpinel can name a place that `spinel` alone does not print, after
  another refusal in the same method or top level. The place is an
  offense of the cop that its line says, with the words of Fluxpinel.
- While a program has a place with no rule, Fluxpinel does not say which
  of its other places the interpreter runs, and they are
  `Spinelable/Refusal` offenses too. Fixing the places with no rule makes
  them `Spinelable/InterpreterPlace` offenses.

A run with no offense does not prove a program Spinelable:

- `spinel` prints only the first refusal within one method, and within the
  top level of a program; fixing it reveals the next.
- A method the program never calls is not compiled, so a refusal inside it
  is not reported.
- A program that compiles can still behave differently from CRuby at run
  time; `spinel diff`, described in the
  [Spinel README](https://github.com/matz/spinel#contributing), compares the two.

RuboCop's cache sees changes to the `spinel` version, to `Entry` and to the
`*.rb` files under the directory of the `.rubocop.yml`. After changing a
required file outside them, run `rubocop --cache false`.

## Development

```console
$ bundle exec rake test
```

`rake test` fetches the matz/spinel commit named in `spinel.pin`, builds
Spinel and Fluxpinel under `build/`, and runs the tests with the `bin`
directory of that checkout first on `PATH`. Set `SPINEL_DIR` to a Spinel
checkout where `make fluxpinel` has run to use it instead.

## License

MIT

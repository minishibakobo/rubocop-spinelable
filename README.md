# rubocop-spinelable

> [!WARNING]
> **Experimental.** The cops, their configuration and their output may change at any time.

A RuboCop plugin that reports Ruby code that is not Spinelable: code the
[Spinel](https://github.com/matz/spinel) compiler refuses to compile. It
runs `spinel --emit-types`, which compiles the program without writing a
binary, and reports the refusals it prints as offenses at their lines.

With [Fluxpinel](https://github.com/matz/spinel/blob/master/fluxpinel/README.md),
the interpreter of Spinel, set up, the plugin also runs
`fluxpinel compile --select --dry-run` and sorts each refusal by what
Fluxpinel does with it:

| Cop | The refused place |
|---|---|
| `Spinelable/FluxpinelPartial` | The interpreter of Fluxpinel runs the place, and Spinel compiles the rest of the program. |
| `Spinelable/FluxpinelWhole` | Fluxpinel runs the whole program in its interpreter. |
| `Spinelable/Refusal` | Fluxpinel is not set, or it does not sort the place. |

Each cop is an error by default.

## Requirements

- Ruby 3.2 or later
- RuboCop 1.72 or later
- A `spinel` executable, built from source as the
  [Spinel README](https://github.com/matz/spinel#quick-start) describes.
  The offenses are the refusals of the `spinel` you run.
- For the Fluxpinel cops: Fluxpinel, built with `make fluxpinel` in the
  Spinel checkout, which puts `bin/fluxpinel` beside `bin/spinel`. It
  needs libffi.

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

## Choosing what is Spinelable

The severity of the two Fluxpinel cops says what the project accepts.

Spinel alone (the default): every refusal fails the run.
`FluxpinelCommand` only sorts the offenses into the three cops.

```yaml
Spinelable/Refusal:
  FluxpinelCommand: fluxpinel
```

Fluxpinel for a place: a place that the interpreter runs alone passes.

```yaml
Spinelable/Refusal:
  FluxpinelCommand: fluxpinel

Spinelable/FluxpinelPartial:
  Severity: info
```

Fluxpinel for the whole program: a program that the interpreter runs
whole passes too.

```yaml
Spinelable/Refusal:
  FluxpinelCommand: fluxpinel

Spinelable/FluxpinelPartial:
  Severity: info

Spinelable/FluxpinelWhole:
  Severity: info
```

An `info` offense is printed, and RuboCop exits with status 0. To print
such places as warnings that fail the run, set `Severity: warning`.

## Configuration

```yaml
Spinelable/Refusal:
  Command: spinel                # a command on PATH, or a path to the executable
  FluxpinelCommand: fluxpinel    # optional: a command on PATH, or a path to bin/fluxpinel
  Entry: app.rb                  # optional: the program's main file
```

The settings of `Spinelable/Refusal` serve the three cops.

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

## Examples

The files are in [`examples/`](examples). The output is that of the Spinel commit in [`spinel.pin`](spinel.pin).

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
$ bundle exec rubocop --only Spinelable/Refusal examples/spinelable.rb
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
$ bundle exec rubocop --only Spinelable/Refusal examples/not_spinelable.rb
Inspecting 1 file
E

Offenses:

examples/not_spinelable.rb:2:1: E: Spinelable/Refusal: unsupported eval of a runtime string is not supported by AOT compilation (define the code statically): node 5 (CallNode eval) recv=-/ty-1 argc=1 arg0ty6
eval(code)
^^^^^^^^^^

1 file inspected, 1 offense detected
```

### With Fluxpinel

This project prints a place that the interpreter runs alone as a warning:

```yaml
# examples/fluxpinel/.rubocop.yml
plugins:
  - rubocop-spinelable

Spinelable/Refusal:
  FluxpinelCommand: fluxpinel

Spinelable/FluxpinelPartial:
  Severity: warning
```

`define_method` with a name made at run time is a place that the
interpreter runs alone. `eval` of a string read at run time makes
Fluxpinel run the whole program in its interpreter.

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

```ruby
# examples/fluxpinel/evaluator.rb
code = gets.to_s
eval(code)
```

```console
$ bundle exec rubocop --only Spinelable/Refusal,Spinelable/FluxpinelPartial,Spinelable/FluxpinelWhole examples/spinelable.rb examples/fluxpinel/greeter.rb examples/fluxpinel/evaluator.rb
Inspecting 3 files
.WE

Offenses:

examples/fluxpinel/greeter.rb:3:1: W: Spinelable/FluxpinelPartial: Module#define_method with a non-literal name is not supported; use a literal Symbol or String (see docs/limitations.md); Fluxpinel: the interpreter runs the define_method (the compiled part does not see a method that it defines)
    define_method("hello_#{name}") { "hello #{name}" }
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
examples/fluxpinel/evaluator.rb:2:1: E: Spinelable/FluxpinelWhole: unsupported eval of a runtime string is not supported by AOT compilation (define the code statically): node 5 (CallNode eval) recv=-/ty-1 argc=1 arg0ty6; Fluxpinel: no rule for this place, so the interpreter runs all of the program
eval(code)
^^^^^^^^^^

3 files inspected, 2 offenses detected
```

## What it reports

The offenses are the compile-time refusals `spinel` prints, with its own
messages. Spinel's
[limitations](https://github.com/matz/spinel/blob/master/docs/limitations.md)
list what it refuses.

With `FluxpinelCommand` set, the cops sort the refusals as
`fluxpinel compile --select --dry-run` does, and add what Fluxpinel says
of the place to the message:

- A place that the interpreter runs alone is a
  `Spinelable/FluxpinelPartial` offense.
- A place with no rule of Fluxpinel makes it run the whole program in the
  interpreter. That place, and each other refused place of the program,
  is a `Spinelable/FluxpinelWhole` offense. Fixing the places with no rule
  turns the other places into `Spinelable/FluxpinelPartial` offenses.
- Fluxpinel can name a place that `spinel` alone does not print, after
  another refusal in the same method or top level. Such a place is an
  offense too.

The cops judge the source: whether the interpreter of Fluxpinel runs the
program to the end is a question for a run of it.

A run with no offense does not prove a program Spinelable:

- `spinel` prints only the first refusal within one method, and within the
  top level of a program; fixing it reveals the next.
- A method the program never calls is not compiled, so a refusal inside it
  is not reported.
- A program that compiles can still behave differently from CRuby at run
  time; `spinel diff`, described in the
  [Spinel README](https://github.com/matz/spinel#contributing), compares the two.

RuboCop's cache sees changes to the `spinel` and `fluxpinel` versions, to `Entry` and to the
`*.rb` files under the directory of the `.rubocop.yml`. After changing a
required file outside them, run `rubocop --cache false`.

## Development

```console
$ bundle install
$ rake lint test
```

`rake` and [`picorake`](https://github.com/minishibakobo/picorake) run the same tasks. The gems go to `.bundle/gems`, and
`.ruby-version` names the CRuby.

`rake test` fetches the matz/spinel commit named in `spinel.pin`, builds
Spinel and Fluxpinel under `build/` unless they are there, and runs the tests, several at a time, with the `bin`
directory of that checkout first on `PATH`. Set `SPINEL_DIR` to a Spinel
checkout where `make fluxpinel` has run to use it instead. The tests also compare the output of each command in
[Examples](#examples) with what this README shows.

## License

MIT

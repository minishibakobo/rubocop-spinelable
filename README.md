# rubocop-spinelable

> [!WARNING]
> **Experimental.** The cop, its configuration and its output may change at any time.

A RuboCop plugin that reports Ruby code that is not Spinelable: code the
[Spinel](https://github.com/matz/spinel) compiler refuses to compile. The
cop `Spinelable/Refusal` runs `spinel --emit-types`, which compiles the
program without writing a binary, and reports the refusals it prints as
offenses at their lines.

## Requirements

- Ruby 3.2 or later
- RuboCop 1.72 or later
- A `spinel` executable, built from source as the
  [Spinel README](https://github.com/matz/spinel#quick-start) describes.
  The offenses are the refusals of the `spinel` you run.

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
  Command: spinel   # a command on PATH, or a path to the executable
  Entry: app.rb     # optional: the program's main file
```

- `Entry` is a path relative to the `.rubocop.yml` that applies to the
  inspected files. The cop compiles that program, with every file it
  requires, and reports in each inspected file the refusals that fall in it.
- Without `Entry`, each inspected file is compiled as a program of its own,
  with the files it requires.
- For a library, set `Entry` to a script that calls its API.
- When `spinel` cannot be run or writes no result, the offense is on line 1
  and its message says why.

## Examples

Both files are in [`examples/`](examples).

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

## What it reports

The offenses are the compile-time refusals `spinel` prints, with its own
messages. Spinel's
[limitations](https://github.com/matz/spinel/blob/master/docs/limitations.md)
list what it refuses.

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

`rake test` fetches the matz/spinel commit named in `spinel.pin`, builds it
under `build/`, and runs the tests with that `spinel` first on `PATH`. Set
`SPINEL_DIR` to a directory that holds a built `spinel` to use it instead.

## License

MIT

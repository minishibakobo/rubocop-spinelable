# frozen_string_literal: true

require "minitest/autorun"
require "open3"
require "tmpdir"

class RefusalTest < Minitest::Test
  parallelize_me!

  ROOT = File.expand_path("..", __dir__)
  REFUSAL = "E: Spinelable/Refusal: unsupported eval of a runtime string"
  COPS = "Spinelable/Refusal,Spinelable/FluxpinelPartial,Spinelable/FluxpinelWhole"
  PARTIAL = "Spinelable/FluxpinelPartial"
  WHOLE = "Spinelable/FluxpinelWhole"
  NO_RULE = "Fluxpinel: no rule for this place, so the interpreter runs all of the program"
  DEFINE_METHOD = "Module#define_method with a non-literal name is not supported"

  def rubocop(*args, stdin_data: "")
    Open3.capture2e("bundle", "exec", "rubocop", "--cache", "false", "--format", "emacs", *args,
                    chdir: ROOT, stdin_data: stdin_data)
  end

  File.read(File.join(ROOT, "README.md")).scan(/^```console\n\$ (bundle exec rubocop [^\n]*)\n(.*?)^```$/m).each do |command, output|
    define_method("test_readme_shows_what_#{command.split.drop(3).join('_')}_prints") do
      assert_equal output, Open3.capture2e(*command.split, "--cache", "false", chdir: ROOT).first
    end
  end

  def test_readme_has_its_three_examples
    assert_equal 3, self.class.runnable_methods.grep(/\Atest_readme_shows_/).size
  end

  def test_spinelable_program_has_no_offense
    out, status = rubocop("--only", "Spinelable/Refusal", "examples/spinelable.rb")
    assert status.success?, out
  end

  def test_refused_construct_is_an_offense
    out, status = rubocop("--only", "Spinelable/Refusal", "examples/not_spinelable.rb")
    refute status.success?, out
    assert_match %r{examples/not_spinelable\.rb:2:1: #{REFUSAL}}, out
  end

  def test_entry_reports_a_refusal_in_a_required_file
    out, status = rubocop("--only", "Spinelable/Refusal", "test/fixtures/entry/lib.rb")
    refute status.success?, out
    assert_match %r{entry/lib\.rb:3:1: #{REFUSAL}}, out
  end

  def test_refusals_on_one_line_are_one_offense_with_each_message
    out, status = rubocop("--only", "Spinelable/Refusal", "test/fixtures/same_line/program.rb")
    refute status.success?, out
    assert_match %r{program\.rb:1:1: #{REFUSAL}.* / unsupported eval of a runtime string}, out
  end

  def test_unsaved_source_is_reported_at_its_own_line
    out, status = rubocop("--only", "Spinelable/Refusal", "--stdin", "examples/not_spinelable.rb",
                          stdin_data: "puts 1\ncode = gets.to_s\neval(code)\n")
    refute status.success?, out
    assert_match %r{not_spinelable\.rb:3:1: #{REFUSAL}}, out
  end

  def test_refusal_survives_another_cops_autocorrect
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, ".rubocop.yml"), "plugins:\n  - rubocop-spinelable\n")
      File.write(File.join(dir, "program.rb"), "code = gets.to_s\n\n\neval(code)\n")
      out, status = rubocop("--only", "Spinelable/Refusal,Layout/EmptyLines", "--autocorrect",
                            File.join(dir, "program.rb"))
      refute status.success?, out
      assert_match %r{program\.rb:3:1: #{REFUSAL}}, out
    end
  end

  def test_missing_command_names_the_command
    out, status = rubocop("--only", "Spinelable/Refusal", "test/fixtures/no_command/program.rb")
    refute status.success?, out
    assert_match %r{program\.rb:1:1: E: Spinelable/Refusal: `spinel-not-installed` not found}, out
  end

  def test_without_fluxpinel_every_refusal_is_a_refusal
    out, status = rubocop("--only", COPS, "test/fixtures/strict/greeter.rb")
    refute status.success?, out
    assert_match %r{greeter\.rb:3:1: E: Spinelable/Refusal: #{DEFINE_METHOD}}, out
    refute_match %r{Spinelable/Fluxpinel}, out
  end

  def test_place_the_interpreter_runs_alone_is_fluxpinel_partial
    out, status = rubocop("--only", COPS, "examples/fluxpinel/greeter.rb")
    refute status.success?, out
    assert_match %r{greeter\.rb:3:1: W: #{PARTIAL}: #{DEFINE_METHOD}.*; Fluxpinel: the interpreter runs the define_method}, out
    refute_match %r{Spinelable/(Refusal|FluxpinelWhole)}, out
  end

  def test_place_with_no_rule_is_fluxpinel_whole
    out, status = rubocop("--only", COPS, "test/fixtures/fluxpinel/eval.rb")
    refute status.success?, out
    assert_match %r{eval\.rb:2:1: E: #{WHOLE}: unsupported eval.*; #{NO_RULE}}, out
    refute_match %r{Spinelable/(Refusal|FluxpinelPartial)}, out
  end

  def test_every_place_of_a_program_the_interpreter_runs_whole_is_fluxpinel_whole
    out, status = rubocop("--only", COPS, "test/fixtures/fluxpinel/mixed.rb")
    refute status.success?, out
    assert_match %r{mixed\.rb:2:1: E: #{WHOLE}: unsupported call.*; Fluxpinel: the interpreter runs all of the program}, out
    assert_match %r{mixed\.rb:4:1: E: #{WHOLE}: unsupported eval.*; #{NO_RULE}}, out
    refute_match %r{Spinelable/(Refusal|FluxpinelPartial)}, out
  end

  def test_places_in_a_required_file_are_fluxpinel_partial
    out, status = rubocop("--only", COPS, "test/fixtures/fluxpinel_entry/lib/plugins.rb")
    refute status.success?, out
    assert_match %r{plugins\.rb:3:1: E: #{PARTIAL}: #{DEFINE_METHOD}}, out
    assert_match %r{plugins\.rb:7:1: E: #{PARTIAL}: .*Fluxpinel: the interpreter runs the load}, out
  end

  def test_place_spinel_hid_that_the_interpreter_runs_alone_is_fluxpinel_partial
    out, status = rubocop("--only", COPS, "test/fixtures/fluxpinel/two_loads.rb")
    refute status.success?, out
    assert_match %r{two_loads\.rb:2:1: E: #{PARTIAL}: .*Fluxpinel: the interpreter runs the load}, out
    assert_match %r{two_loads\.rb:3:1: E: #{PARTIAL}: Fluxpinel: the interpreter runs the load}, out
    refute_match %r{Spinelable/(Refusal|FluxpinelWhole)}, out
  end

  def test_places_on_one_line_carry_each_note_of_fluxpinel
    out, status = rubocop("--only", COPS, "test/fixtures/fluxpinel/one_line.rb")
    refute status.success?, out
    assert_match %r{one_line\.rb:3:1: E: #{PARTIAL}: .*the interpreter runs the define_method .*; Fluxpinel: the interpreter runs the load}, out
  end

  def test_accepting_partial_passes_a_place_the_interpreter_runs_alone
    out, status = rubocop("--only", COPS, "test/fixtures/accept_partial/load.rb")
    assert status.success?, out
    assert_match %r{load\.rb:2:1: I: #{PARTIAL}: .*Fluxpinel: the interpreter runs the load}, out
  end

  def test_accepting_partial_still_fails_a_whole_program_in_the_interpreter
    out, status = rubocop("--only", COPS, "test/fixtures/accept_partial/eval.rb")
    refute status.success?, out
    assert_match %r{eval\.rb:2:1: E: #{WHOLE}: unsupported eval}, out
  end

  def test_accepting_whole_passes_a_whole_program_in_the_interpreter
    out, status = rubocop("--only", COPS, "test/fixtures/accept_whole/eval.rb")
    assert status.success?, out
    assert_match %r{eval\.rb:2:1: I: #{WHOLE}: unsupported eval}, out
  end

  def test_missing_fluxpinel_names_the_command
    out, status = rubocop("--only", COPS, "test/fixtures/no_fluxpinel/program.rb")
    refute status.success?, out
    assert_match %r{program\.rb:1:1: E: Spinelable/Refusal: `fluxpinel-not-installed` not found}, out
    assert_match %r{program\.rb:2:1: #{REFUSAL}}, out
  end
end

# frozen_string_literal: true

require "minitest/autorun"
require "open3"
require "tmpdir"

class RefusalTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  REFUSAL = "E: Spinelable/Refusal: unsupported eval of a runtime string"

  def rubocop(*args, stdin_data: "")
    Open3.capture2e("bundle", "exec", "rubocop", "--cache", "false", "--format", "emacs", *args,
                    chdir: ROOT, stdin_data: stdin_data)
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
end

# frozen_string_literal: true

require "digest"
require "json"
require "open3"
require "tmpdir"

module RuboCop
  module Cop
    module Spinelable
      class Refusal < Base
        JUDGED = {}
        RUNS = /\A[^:\s]+: (.+?):(\d+): (the interpreter runs the .+)\z/
        WHOLE = ": the interpreter runs all of the program"
        NO_RULE = /#{WHOLE}: no rule for (.+?):(\d+): (.+)\z/
        WHOLE_NOTE = "Fluxpinel: the interpreter runs all of the program"
        NO_RULE_NOTE = "Fluxpinel: no rule for this place, so the interpreter runs all of the program"

        def self.support_multiple_source?
          true
        end

        def on_new_investigation
          path = processed_source.file_path
          return unless File.file?(path)

          disk = File.binread(path).lines
          messages = Hash.new { |hash, line| hash[line] = [] }
          judged(entry || File.expand_path(path)).each do |place|
            next unless place["level"] == level
            next unless place["file"].nil? || File.identical?(place["file"], path)

            messages[source_line(disk[place["line"] - 1], place["line"])] << place["message"]
          end
          messages.each do |line, texts|
            add_offense(processed_source.buffer.line_range(line), message: texts.uniq.join(" / "))
          end
        end

        def external_dependency_checksum
          @external_dependency_checksum ||= begin
            base = config.base_dir_for_path_parameters
            files = Dir.glob("**/*.rb", base: base).map { |file| File.join(base, file) }
            files << entry if entry
            Digest::SHA1.hexdigest(JSON.dump([version, files.uniq.sort.map { |file| [file, stat(file)] }]))
          end
        end

        private

        def level
          nil
        end

        def settings
          cop_config
        end

        def entry
          value = settings["Entry"]
          value && File.expand_path(value, config.base_dir_for_path_parameters)
        end

        def command
          settings["Command"]
        end

        def fluxpinel
          settings["FluxpinelCommand"]
        end

        def source_line(text, line)
          lines = processed_source.raw_source.b.lines
          index = lines.each_index.select { |i| lines[i] == text }.min_by { |i| (i + 1 - line).abs }
          index ? index + 1 : line.clamp(1, [lines.size, 1].max)
        end

        def stat(file)
          stat = File.stat(file)
          [stat.mtime.to_f, stat.size]
        rescue Errno::ENOENT
          nil
        end

        def version
          [command, fluxpinel].compact.map do |program|
            Open3.capture2(program, "--version").first
          rescue Errno::ENOENT
            nil
          end
        end

        def judged(program)
          JUDGED[[command, fluxpinel, program, external_dependency_checksum]] ||= judge(program)
        end

        def judge(program)
          refusals = diagnostics(program).select { |diagnostic| diagnostic["severity"] == "error" }
          return refusals if fluxpinel.nil? || refusals.empty? || refusals.any? { |refusal| refusal["file"].nil? }

          base = config.base_dir_for_path_parameters
          lines = selection(program, base)
          return refusals + lines if lines.first.is_a?(Hash)

          runs = lines.filter_map { |line| line.match(RUNS) }.map do |m|
            told(m, base).merge("level" => "partial", "message" => "Fluxpinel: #{m[3]}")
          end
          hidden = lines.filter_map { |line| line.match(NO_RULE) }.map do |m|
            told(m, base).merge("level" => "whole", "message" => "#{m[3]}; #{NO_RULE_NOTE}")
          end
          whole = lines.any? { |line| line.include?(WHOLE) }
          places = refusals.map { |refusal| sorted(refusal, runs, hidden, whole) }
          extra = (runs + hidden).reject { |place| places.any? { |known| same_place?(known, place) } }
          places + extra.group_by { |place| [place["file"], place["line"]] }.map do |_, same|
            same.first.merge("message" => same.map { |place| place["message"] }.join("; "))
          end
        end

        def sorted(refusal, runs, hidden, whole)
          notes = runs.select { |place| same_place?(place, refusal) }.map { |place| place["message"] }
          return refusal.merge("level" => "partial", "message" => [refusal["message"], *notes].join("; ")) if notes.any?
          return refusal unless whole

          note = hidden.any? { |place| same_place?(place, refusal) } ? NO_RULE_NOTE : WHOLE_NOTE
          refusal.merge("level" => "whole", "message" => "#{refusal['message']}; #{note}")
        end

        def told(match, base)
          { "severity" => "error", "file" => File.expand_path(match[1], base), "line" => match[2].to_i }
        end

        def same_place?(one, other)
          one["line"] == other["line"] && File.identical?(one["file"], other["file"])
        end

        def selection(program, base)
          out, = Open3.capture2e(fluxpinel, "compile", "--select", "--dry-run", program.delete_prefix("#{base}/"),
                                 chdir: base)
          out.lines(chomp: true)
        rescue Errno::ENOENT
          [failure("`#{fluxpinel}` not found; put Fluxpinel on PATH or set FluxpinelCommand")]
        end

        def diagnostics(program)
          Dir.mktmpdir do |dir|
            out = File.join(dir, "types.json")
            _, err, = Open3.capture3(command, program, "--emit-types", "-o", out)
            next JSON.parse(File.read(out))["diagnostics"] if File.exist?(out)

            [failure("#{command} #{program}: #{err}")]
          end
        rescue Errno::ENOENT
          [failure("`#{command}` not found; put spinel on PATH or set Command")]
        end

        def failure(message)
          { "severity" => "error", "file" => nil, "line" => 1, "message" => message }
        end
      end
    end
  end
end

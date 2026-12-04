# frozen_string_literal: true

require "digest"
require "json"
require "open3"
require "tmpdir"

module RuboCop
  module Cop
    module Spinelable
      class Refusal < Base
        def self.support_multiple_source?
          true
        end

        def on_new_investigation
          path = processed_source.file_path
          return unless File.file?(path)

          disk = File.binread(path).lines
          messages = Hash.new { |hash, line| hash[line] = [] }
          diagnostics(entry || File.expand_path(path)).each do |diagnostic|
            next unless diagnostic["severity"] == "error"
            next unless diagnostic["file"].nil? || File.identical?(diagnostic["file"], path)

            messages[source_line(disk[diagnostic["line"] - 1], diagnostic["line"])] << diagnostic["message"]
          end
          messages.each do |line, texts|
            add_offense(processed_source.buffer.line_range(line), message: texts.uniq.join(" / "))
          end
        end

        def external_dependency_checksum
          base = config.base_dir_for_path_parameters
          files = Dir.glob("**/*.rb", base: base).map { |file| File.join(base, file) }
          files << entry if entry
          Digest::SHA1.hexdigest(JSON.dump([version, files.uniq.sort.map { |file| [file, stat(file)] }]))
        end

        private

        def entry
          value = cop_config["Entry"]
          value && File.expand_path(value, config.base_dir_for_path_parameters)
        end

        def command
          cop_config["Command"]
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
          Open3.capture2(command, "--version").first
        rescue Errno::ENOENT
          nil
        end

        def diagnostics(program)
          @diagnostics ||= {}
          @diagnostics[program] ||= Dir.mktmpdir do |dir|
            out = File.join(dir, "types.json")
            _, err, = Open3.capture3(command, program, "--emit-types", "-o", out)
            next JSON.parse(File.read(out))["diagnostics"] if File.exist?(out)

            [failure("#{command} #{program}: #{err}")]
          end
        rescue Errno::ENOENT
          @diagnostics[program] = [failure("`#{command}` not found; put spinel on PATH or set Command")]
        end

        def failure(message)
          { "severity" => "error", "file" => nil, "line" => 1, "message" => message }
        end
      end
    end
  end
end

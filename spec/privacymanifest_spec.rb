# frozen_string_literal: true

require 'danger'
require 'open3'
require 'tmpdir'
require_relative '../lib/privacymanifest/plugin'

RSpec.describe Danger::DangerPrivacymanifest do
  it 'scans renamed, modified, and added Swift paths and skips deleted files' do
    Dir.mktmpdir do |directory|
      Dir.chdir(directory) do
        run_git('init', '--quiet')
        run_git('config', 'user.name', 'RSpec')
        run_git('config', 'user.email', 'rspec@example.invalid')
        File.write('Before.swift', "let renamedTimestamp = file.creationDate\n")
        File.write('Modified.swift', "let timestamp = nil\n")
        File.write('Deleted.swift', "let removedTimestamp = file.creationDate\n")
        run_git('add', '.')
        run_git('commit', '--quiet', '-m', 'Base')
        base = run_git('rev-parse', 'HEAD').strip

        renamed = '更新 Swift.swift'
        File.rename('Before.swift', renamed)
        File.write('Modified.swift', "let timestamp = file.creationDate\n")
        File.write('Added.swift', "let addedTimestamp = file.creationDate\n")
        File.delete('Deleted.swift')
        run_git('add', '-A')
        run_git('commit', '--quiet', '-m', 'Change Swift files')

        plugin = described_class.new(nil)
        allow(plugin).to receive(:git).and_return(double(diff: Git.open(directory).diff(base, 'HEAD')))
        allow(plugin).to receive(:warn)

        plugin.report

        expect(plugin).to have_received(:warn).exactly(3).times
        [renamed, 'Modified.swift', 'Added.swift'].each do |path|
          expect(plugin).to have_received(:warn).with(a_string_including('creationDate'), file: path, line: 1)
        end
      end
    end
  end

  def run_git(*arguments)
    output, error, status = Open3.capture3('git', *arguments)
    raise error unless status.success?

    output
  end
end

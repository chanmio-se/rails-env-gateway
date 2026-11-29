# frozen_string_literal: true

require "bundler/gem_tasks"
require "bundler/audit/task"
require "fileutils"
require "rbconfig"
require "rspec/core/rake_task"
require "tmpdir"

RSpec::Core::RakeTask.new(:spec)

Bundler::Audit::Task.new

desc "Check Ruby syntax of all shipped and test sources"
task :syntax do
  files = Dir["lib/**/*.{rb,rake}", "spec/**/*.rb", "examples/**/*.rb", "*.gemspec", "Rakefile"]
  abort "No Ruby sources found" if files.empty?

  files.each do |file|
    next if system(RbConfig.ruby, "-c", file, out: File::NULL)

    abort "Ruby syntax check failed: #{file}"
  end
  puts "Ruby syntax OK (#{files.length} files)"
end

desc "Build the gem with RubyGems warnings treated as errors"
task :gem_lint do
  output = File.join(Dir.tmpdir, "env-gateway-#{Env::Gateway::VERSION}.gem")
  begin
    sh "gem", "build", "env-gateway.gemspec", "--strict", "--output", output
  ensure
    FileUtils.rm_f(output)
  end
end

task default: [:spec, :syntax, :gem_lint]

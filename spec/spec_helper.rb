# frozen_string_literal: true

require "simplecov"

SimpleCov.enable_coverage :branch if SimpleCov.respond_to?(:enable_coverage)

SimpleCov.start do
  add_filter "/spec/"
  track_files "lib/**/*.rb"
  command_name "RSpec"
end

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "env/gateway"
require "stringio"
require "logger"
require_relative "support/fakes"

module SpecSupport
  class FakeClock
    def initialize(now = Time.at(1_700_000_000))
      @now = now
    end

    attr_reader :now

    def advance(seconds)
      @now += seconds
      self
    end
  end

  class MemoryLogger
    attr_reader :lines

    def initialize
      @lines = []
      @lock = Mutex.new
    end

    %i[debug info warn error fatal].each do |level|
      define_method(level) do |message|
        @lock.synchronize { @lines << [level, message.to_s] }
      end
    end

    def to_s
      @lock.synchronize { @lines.map(&:last).join("\n") }
    end
  end
end

RSpec.configure do |config|
  config.expect_with(:rspec) { |expectations| expectations.syntax = :expect }
  config.disable_monkey_patching!

  config.around do |example|
    Env::Gateway.reset!
    example.run
  ensure
    Env::Gateway.reset!
  end
end

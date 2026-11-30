# frozen_string_literal: true

module Env
  module Gateway
  class Configuration
    attr_accessor :logger, :clock
    attr_reader :registry

    def initialize
      @registry = Registry.new
      @logger = Logging::Null.new
      @clock = -> { Time.now }
    end

    def register(name, &block)
      raise ConfigurationError, "registration block required" unless block

      dsl = DefinitionDSL.new
      block.arity.zero? ? dsl.instance_eval(&block) : block.call(dsl)
      definition = dsl.build(name)
      validate_definition!(definition)
      @registry.register(definition)
    end

    def validate!
      @registry.all.each { |definition| validate_definition!(definition) }
      self
    end

    private

    def validate_definition!(definition)
      raise ConfigurationError.new("owner is required", credential_name: definition.name) unless definition.owner

      true
    end
  end
  end
end

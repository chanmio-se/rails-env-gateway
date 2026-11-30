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
      if @registry.service_registered?(name)
        raise ConfigurationError.new("name is already registered as a service", credential_name: name)
      end

      dsl = DefinitionDSL.new
      block.arity.zero? ? dsl.instance_eval(&block) : block.call(dsl)
      definition = dsl.build(name)
      validate_definition!(definition)
      @registry.register(definition)
    end

    def service(name, &block)
      raise ConfigurationError, "service block required" unless block
      if @registry.registered?(name)
        raise ConfigurationError.new("name is already registered as a credential", credential_name: name)
      end

      dsl = ServiceDSL.new(name)
      block.arity.zero? ? dsl.instance_eval(&block) : block.call(dsl)
      definition = dsl.build
      validate_service!(definition)
      @registry.register_service(definition)
    end

    def validate!
      @registry.all.each { |definition| validate_definition!(definition) }
      @registry.all_services.each { |definition| validate_service!(definition) }
      self
    end

    private

    def validate_owner!(definition)
      raise ConfigurationError.new("owner is required", credential_name: definition.name) unless definition.owner

      true
    end

    def validate_definition!(definition)
      validate_owner!(definition)
      if definition.env_key.nil? || definition.env_key.empty?
        raise ConfigurationError.new("env_key is required", credential_name: definition.name)
      end

      true
    end

    def validate_service!(definition)
      validate_owner!(definition)
      if definition.fields.empty?
        raise ConfigurationError.new(
          "at least one credential field is required", credential_name: definition.name
        )
      end

      true
    end
  end
  end
end

# frozen_string_literal: true

module Env
  module Gateway
  class Configuration
    attr_accessor :logger, :clock
    attr_reader :registry, :provider_factory

    def initialize
      @registry = Registry.new
      @provider_factory = Provider::Factory.new
      @logger = Logging::Null.new
      @clock = -> { Time.now }
      register_builtins
    end

    def register(name, &block)
      raise ConfigurationError, "registration block required" unless block

      dsl = DefinitionDSL.new
      block.arity.zero? ? dsl.instance_eval(&block) : block.call(dsl)
      definition = dsl.build(name)
      validate_definition!(definition)
      @registry.register(definition)
    end

    def register_provider(name, klass = nil, &block)
      @provider_factory.register(name, klass, &block)
    end

    def validate!
      @registry.all.each { |definition| validate_definition!(definition) }
      self
    end

    private

    def register_builtins
      @provider_factory.register(:env, Provider::Env)
      @provider_factory.register(:aws_secrets_manager, Provider::AwsSecretsManager)
      @provider_factory.register(:aws, Provider::AwsSecretsManager)
    end

    def validate_definition!(definition)
      unless definition.provider_name && @provider_factory.registered?(definition.provider_name)
        raise UnknownProviderError.new(
          "provider is not registered", credential_name: definition.name,
          provider: definition.provider_name
        )
      end

      unless definition.owner
        raise ConfigurationError.new("owner is required", credential_name: definition.name)
      end

      true
    end
  end
  end
end

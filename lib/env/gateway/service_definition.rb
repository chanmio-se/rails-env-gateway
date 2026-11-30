# frozen_string_literal: true

module Env
  module Gateway
  # One ENV-backed field inside a service definition.
  class ServiceField
    attr_reader :name, :env_key

    def initialize(name:, env_key:, secret: true)
      @name = name.to_sym
      @env_key = env_key.to_s.freeze
      @secret = secret != false
      freeze
    end

    def secret?
      @secret
    end
  end

  # Immutable definition produced by the service registration DSL.
  class ServiceDefinition
    attr_reader :name, :owner, :metadata, :fields

    def initialize(name:, owner:, metadata:, fields:)
      @name = name.to_sym
      @owner = owner&.to_sym
      @metadata = metadata.dup.freeze
      @fields = fields.dup.freeze
      freeze
    end

    def field(name)
      @fields.find { |field| field.name == name.to_sym } ||
        raise(KeyError, "field=#{name} is not defined")
    end

    # ENV keys are routing information, so they stay out of safe summaries.
    def to_h
      {
        name: name,
        owner: owner,
        metadata_keys: metadata.keys.map(&:to_s).sort,
        fields: fields.map(&:name)
      }
    end
  end

  # Declarative block used by Configuration#service.
  class ServiceDSL
    def initialize(name)
      @service_name = name.to_sym
      @owner = nil
      @metadata = {}
      @fields = {}
    end

    def owner(name)
      @owner = name
      self
    end

    def metadata(options = nil, **kwargs)
      extra = options.is_a?(Hash) ? options.merge(kwargs) : kwargs
      @metadata.merge!(extra)
      self
    end

    def credential(name, env_key: nil, secret: true)
      field_name = name.to_sym
      if @fields.key?(field_name)
        raise ConfigurationError.new("duplicate credential field", credential_name: @service_name)
      end
      if CredentialSet.public_instance_methods.include?(field_name)
        raise ConfigurationError.new("reserved credential field", credential_name: @service_name)
      end
      if env_key.nil? || env_key.to_s.empty?
        raise ConfigurationError.new(
          "env_key is required", credential_name: @service_name, keys: field_name
        )
      end

      @fields[field_name] = ServiceField.new(name: field_name, env_key: env_key, secret: secret)
      self
    end

    def build
      ServiceDefinition.new(
        name: @service_name,
        owner: @owner,
        metadata: @metadata,
        fields: @fields.values
      )
    end
  end
  end
end

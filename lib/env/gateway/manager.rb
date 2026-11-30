# frozen_string_literal: true

require "digest"

module Env
  module Gateway
  # Reads ENV values and exposes them as Credential objects or CredentialSets.
  class Manager
    def initialize(configuration)
      @configuration = configuration
      @registry = configuration.registry
    end

    def fetch(name, **_options)
      load_credential(@registry.fetch(name))
    end

    def fetch_value(name, **options)
      fetch(name, **options).value
    end

    def service(name)
      definition = @registry.fetch_service(name)
      credentials = definition.fields.to_h do |field|
        [field.name, load_credential(definition, field: field)]
      end
      CredentialSet.new(
        name: definition.name,
        owner: definition.owner,
        metadata: definition.metadata,
        credentials: credentials
      )
    end

    def service_value(name, field)
      definition = @registry.fetch_service(name)
      selected = begin
        definition.field(field)
      rescue KeyError
        raise UnknownCredentialError.new(
          "credential field is not registered", credential_name: "#{name}.#{field}"
        )
      end
      load_credential(definition, field: selected).value
    end

    def status(name = nil)
      return status_all if name.nil?

      key = name.to_sym
      if @registry.registered?(key)
        status_for(@registry.fetch(key))
      elsif @registry.service_registered?(key)
        status_for_service(@registry.fetch_service(key))
      else
        raise UnknownCredentialError.new("credential is not registered", credential_name: key)
      end
    end

    private

    def status_all
      @registry.all.map { |definition| status_for(definition) } +
        @registry.all_services.map { |definition| status_for_service(definition) }
    end

    def load_credential(definition, field: nil)
      credential_name = field ? field.name : definition.name
      key = field ? field.env_key : env_key_for(definition)
      value = ENV[key]
      if value.nil? || value.to_s.empty?
        raise MissingCredentialError.new(
          "credential is not set",
          credential_name: credential_name,
          env_key: key,
          service_name: field ? definition.name : nil
        )
      end

      metadata = definition.metadata.merge(env_key: key)
      metadata = metadata.merge(service_name: definition.name) if field

      Credential.new(
        name: credential_name,
        value: value,
        fingerprint: Digest::SHA256.hexdigest(value)[0, 16],
        source: "env:#{key}",
        owner: definition.owner,
        metadata: metadata,
        secret: field ? field.secret? : true
      )
    rescue Env::Gateway::Error
      raise
    rescue StandardError => error
      raise ProviderError.new(
        "env fetch failed",
        credential_name: credential_name,
        service_name: field ? definition.name : nil,
        error_class: error.class.name
      )
    end

    def env_key_for(definition)
      definition.env_key ||
        raise(ConfigurationError.new("env_key is required", credential_name: definition.name))
    end

    def status_for(definition)
      {
        name: definition.name,
        owner: definition.owner,
        metadata_keys: definition.metadata.keys.map(&:to_s).sort
      }
    end

    def status_for_service(definition)
      status_for(definition).merge(fields: definition.fields.map(&:name))
    end
  end
  end
end

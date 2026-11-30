# frozen_string_literal: true

require "digest"

module Env
  module Gateway
  # Reads ENV values and exposes them as Credential objects.
  class Manager
    def initialize(configuration)
      @configuration = configuration
      @registry = configuration.registry
    end

    def fetch(name, **_options)
      definition = @registry.fetch(name)
      load_credential(definition)
    end

    def fetch_value(name, **options)
      fetch(name, **options).value
    end

    def status(name = nil)
      definitions = name ? [@registry.fetch(name)] : @registry.all
      results = definitions.map { |definition| status_for(definition) }
      name ? results.first : results
    end

    private

    def load_credential(definition)
      key = env_key_for(definition)
      value = ENV[key]
      if value.nil? || value.to_s.empty?
        raise MissingCredentialError.new(
          "credential is not set", credential_name: definition.name, env_key: key
        )
      end

      Credential.new(
        name: definition.name,
        value: value,
        fingerprint: Digest::SHA256.hexdigest(value)[0, 16],
        source: "env:#{key}",
        owner: definition.owner,
        metadata: definition.metadata.merge(env_key: key)
      )
    rescue Env::Gateway::Error
      raise
    rescue StandardError => error
      raise ProviderError.new(
        "env fetch failed",
        credential_name: definition.name,
        error_class: error.class.name
      )
    end

    def env_key_for(definition)
      definition.env_key || definition.name.to_s.upcase
    end

    def status_for(definition)
      {
        name: definition.name,
        owner: definition.owner,
        metadata_keys: definition.metadata.keys.map(&:to_s).sort
      }
    end
  end
  end
end

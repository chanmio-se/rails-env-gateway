# frozen_string_literal: true

module Env
  module Gateway
  # Wires registry and providers together as a simple credential gateway.
  class Manager
    def initialize(configuration)
      @configuration = configuration
      @registry = configuration.registry
      @providers = {}
      @providers_lock = Mutex.new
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

    def provider_for(definition)
      @providers_lock.synchronize do
        @providers[definition.name] ||= @configuration.provider_factory.build(
          definition.provider_name, **definition.provider_options
        )
      end
    end

    def load_credential(definition)
      response = provider_for(definition).fetch(credential_name: definition.name, stage: :active)
      Credential.new(
        name: definition.name,
        value: response.value,
        version: response.version,
        source: response.source,
        fetched_at: response.fetched_at,
        owner: definition.owner,
        metadata: definition.metadata.merge(response.metadata)
      )
    rescue Env::Gateway::Error
      raise
    rescue StandardError => error
      raise ProviderError.new(
        "provider fetch failed",
        credential_name: definition.name,
        provider: definition.provider_name,
        error_class: error.class.name
      )
    end

    def status_for(definition)
      {
        name: definition.name,
        owner: definition.owner,
        provider: definition.provider_name,
        metadata_keys: definition.metadata.keys.map(&:to_s).sort
      }
    end
  end
  end
end

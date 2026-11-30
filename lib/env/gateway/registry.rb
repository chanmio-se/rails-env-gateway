# frozen_string_literal: true

module Env
  module Gateway
  # Thread-safe registry of credential and service definitions.
  class Registry
    def initialize
      @definitions = {}
      @services = {}
      @lock = Mutex.new
    end

    def register(definition)
      @lock.synchronize { @definitions[definition.name] = definition }
      definition
    end

    def register_service(definition)
      @lock.synchronize { @services[definition.name] = definition }
      definition
    end

    def fetch(name)
      key = name.to_sym
      found = @lock.synchronize { @definitions[key] }
      return found if found

      raise UnknownCredentialError.new("credential is not registered", credential_name: key)
    end

    def fetch_service(name)
      key = name.to_sym
      found = @lock.synchronize { @services[key] }
      return found if found

      raise UnknownCredentialError.new("service is not registered", credential_name: key)
    end

    def registered?(name)
      @lock.synchronize { @definitions.key?(name.to_sym) }
    end

    def service_registered?(name)
      @lock.synchronize { @services.key?(name.to_sym) }
    end

    def names
      @lock.synchronize { @definitions.keys }.freeze
    end

    def service_names
      @lock.synchronize { @services.keys }.freeze
    end

    def all
      @lock.synchronize { @definitions.values }.freeze
    end

    def all_services
      @lock.synchronize { @services.values }.freeze
    end

    def clear
      @lock.synchronize do
        @definitions.clear
        @services.clear
      end
      self
    end
  end
  end
end

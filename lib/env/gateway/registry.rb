# frozen_string_literal: true

module Env
  module Gateway
  # Thread-safe registry of credential definitions.
  class Registry
    def initialize
      @definitions = {}
      @lock = Mutex.new
    end

    def register(definition)
      @lock.synchronize { @definitions[definition.name] = definition }
      definition
    end

    def fetch(name)
      key = name.to_sym
      found = @lock.synchronize { @definitions[key] }
      return found if found

      raise UnknownCredentialError.new("credential is not registered", credential_name: key)
    end

    def registered?(name)
      @lock.synchronize { @definitions.key?(name.to_sym) }
    end

    def names
      @lock.synchronize { @definitions.keys }.freeze
    end

    def all
      @lock.synchronize { @definitions.values }.freeze
    end

    def clear
      @lock.synchronize { @definitions.clear }
      self
    end
  end
  end
end

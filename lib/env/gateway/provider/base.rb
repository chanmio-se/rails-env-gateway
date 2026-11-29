# frozen_string_literal: true

module Env
  module Gateway
  module Provider
    # Provider result. Contains only non-secret routing information plus the
    # value itself; the value is never included in inspect output.
    class Response
      attr_reader :value, :version, :fetched_at, :source, :metadata

      def initialize(value:, version: nil, fetched_at: Time.now, source: "unknown", metadata: {})
        @value = value.to_s.freeze
        @version = version.nil? ? nil : version.to_s.freeze
        @fetched_at = fetched_at
        @source = source.to_s.freeze
        @metadata = metadata.dup.freeze
      end

      def inspect
        "#<#{self.class.name} source=#{source} version=#{version || "unknown"} value=[FILTERED]>"
      end
    end

    class Base
      attr_reader :name, :options

      def initialize(name:, **options)
        @name = name.to_sym
        @options = options.dup.freeze
      end

      def fetch(credential_name:, **_options)
        raise NotImplementedError, "#{self.class}#fetch must be implemented"
      end

      # Safe description for status/logging. Subclasses must never override
      # this with secret-bearing option values.
      def description
        name.to_s
      end

      protected

      def blank?(value)
        value.nil? || value.to_s.empty?
      end
    end

    # Extensible provider factory. Built-ins are registered by Configuration.
    class Factory
      def initialize
        @builders = {}
        @lock = Mutex.new
      end

      def register(name, klass = nil, &block)
        builder = klass || block
        raise ConfigurationError, "provider builder or class required" unless builder

        @lock.synchronize { @builders[name.to_sym] = builder }
        self
      end

      def build(name, **options)
        builder = @lock.synchronize { @builders[name.to_sym] }
        unless builder
          raise UnknownProviderError.new("unknown provider", provider: name)
        end

        if builder.respond_to?(:call)
          builder.call(name: name, **options)
        else
          builder.new(name: name, **options)
        end
      end

      def registered?(name)
        @lock.synchronize { @builders.key?(name.to_sym) }
      end

      def names
        @lock.synchronize { @builders.keys }.freeze
      end
    end
  end
  end
end

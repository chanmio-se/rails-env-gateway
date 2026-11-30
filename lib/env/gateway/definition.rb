# frozen_string_literal: true

module Env
  module Gateway
  # Immutable definition produced by the registration DSL.
  class Definition
    attr_reader :name, :env_key, :owner, :metadata

    # Accepts both keyword arguments and a single attributes hash so callers
    # can build definitions from configuration data without splatting.
    def initialize(attributes = nil, **keywords)
      attrs = attributes.is_a?(Hash) ? attributes.merge(keywords) : keywords
      @name = attrs.fetch(:name).to_sym
      @env_key = attrs[:env_key]&.to_s&.freeze
      @owner = attrs[:owner]&.to_sym
      @metadata = (attrs[:metadata] || {}).dup.freeze
      freeze
    end

    # ENV keys are intentionally omitted: they are routing information and
    # callers only need the definition's identity and ownership.
    def to_h
      {
        name: name,
        owner: owner,
        metadata_keys: metadata.keys.map(&:to_s).sort
      }
    end
  end

  # Declarative block used by Configuration#register.
  class DefinitionDSL
    def initialize
      @env_key = nil
      @owner = nil
      @metadata = {}
    end

    # Sets the ENV key explicitly. Configuration validation requires it.
    def env_key(key)
      @env_key = key
      self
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

    def build(name)
      Definition.new(
        name: name,
        env_key: @env_key,
        owner: @owner,
        metadata: @metadata
      )
    end
  end
  end
end

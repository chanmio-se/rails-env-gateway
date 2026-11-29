# frozen_string_literal: true

module Env
  module Gateway
  # Immutable definition produced by the registration DSL.
  class Definition
    attr_reader :name, :provider_name, :provider_options, :owner, :metadata

    # Accepts both keyword arguments and a single attributes hash so callers
    # can build definitions from configuration data without splatting.
    def initialize(attributes = nil, **keywords)
      attrs = attributes.is_a?(Hash) ? attributes.merge(keywords) : keywords
      @name = attrs.fetch(:name).to_sym
      @provider_name = attrs.fetch(:provider_name).to_sym
      @provider_options = (attrs[:provider_options] || {}).dup.freeze
      @owner = attrs[:owner]&.to_sym
      @metadata = (attrs[:metadata] || {}).dup.freeze
      freeze
    end

    # Provider options are intentionally omitted: they may contain secrets.
    def to_h
      {
        name: name,
        provider: provider_name,
        owner: owner,
        metadata_keys: metadata.keys.map(&:to_s).sort
      }
    end
  end

  # Declarative block used by Configuration#register.
  class DefinitionDSL
    def initialize
      @provider_name = :env
      @provider_options = {}
      @owner = nil
      @metadata = {}
    end

    # When the first argument is a Hash it is treated as options and the
    # provider name stays at its default (:env).
    def provider(name = nil, options = nil, **kwargs)
      if name.is_a?(Hash)
        kwargs = name.merge(kwargs)
        name = nil
      end
      @provider_name = name ? name.to_sym : :env
      @provider_options = merge_options(options, kwargs)
      self
    end

    def owner(name)
      @owner = name
      self
    end

    def metadata(options = nil, **kwargs)
      @metadata.merge!(merge_options(options, kwargs))
      self
    end

    def build(name)
      Definition.new(
        name: name,
        provider_name: @provider_name,
        provider_options: @provider_options,
        owner: @owner,
        metadata: @metadata
      )
    end

    private

    def merge_options(positional, keyword)
      result = {}
      result.merge!(positional) if positional.is_a?(Hash)
      result.merge!(keyword)
      result
    end
  end
  end
end

# frozen_string_literal: true

module Env
  module Gateway
  # A snapshot of a credential. Secret values are redacted in #to_s and
  # #inspect; fields explicitly marked secret: false are treated as public.
  class Credential
    REDACTED = "[FILTERED]"

    attr_reader :name, :value, :fingerprint, :source, :fetched_at, :owner, :metadata

    def initialize(name:, value:, fingerprint:, source:, fetched_at: Time.now,
                   owner: nil, metadata: {}, secret: true)
      if value.nil? || value.to_s.empty?
        raise ArgumentError, "value must not be empty"
      end

      @name = name.to_sym
      @value = value.to_s.freeze
      @fingerprint = fingerprint.nil? ? nil : fingerprint.to_s.freeze
      @source = source.to_s.freeze
      @fetched_at = fetched_at
      @owner = owner&.to_sym
      @metadata = metadata.dup.freeze
      @secret = secret != false
      freeze
    end

    def secret?
      @secret
    end

    # Secret values are redacted; fields explicitly marked secret: false are
    # treated as public and may be rendered.
    def to_s
      secret? ? REDACTED : value
    end

    def inspect
      "#<#{self.class.name} name=#{name} fingerprint=#{fingerprint || "unknown"} " \
        "source=#{source} metadata_keys=#{metadata.keys.map(&:to_s).sort.join(",")} " \
        "value=#{secret? ? REDACTED : value}>"
    end

    def safe_summary
      summary = {
        name: name,
        owner: owner,
        source: source,
        fingerprint: fingerprint,
        fetched_at: fetched_at
      }
      summary[:value] = value unless secret?
      summary
    end
  end
  end
end

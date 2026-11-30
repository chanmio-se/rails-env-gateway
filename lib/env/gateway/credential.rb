# frozen_string_literal: true

module Env
  module Gateway
  # A snapshot of a credential. The raw value is only reachable through the
  # explicit #value reader; #to_s and #inspect are always redacted.
  class Credential
    REDACTED = "[FILTERED]"

    attr_reader :name, :value, :fingerprint, :source, :fetched_at, :owner, :metadata

    def initialize(name:, value:, fingerprint:, source:, fetched_at: Time.now,
                   owner: nil, metadata: {})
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
      freeze
    end

    # Deliberately redacted: accidental interpolation into logs is harmless.
    def to_s
      REDACTED
    end

    def inspect
      "#<#{self.class.name} name=#{name} fingerprint=#{fingerprint || "unknown"} " \
        "source=#{source} metadata_keys=#{metadata.keys.map(&:to_s).sort.join(",")} " \
        "value=#{REDACTED}>"
    end

    def safe_summary
      {
        name: name,
        owner: owner,
        source: source,
        fingerprint: fingerprint,
        fetched_at: fetched_at
      }
    end
  end
  end
end

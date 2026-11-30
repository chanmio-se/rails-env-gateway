# frozen_string_literal: true

module Env
  module Gateway
  # A group of ENV-backed credentials belonging to one service.
  # The set is always redacted because it may contain secret fields; fields
  # explicitly declared with secret: false are rendered as plain values.
  class CredentialSet
    REDACTED = Credential::REDACTED

    attr_reader :name, :owner, :metadata, :credentials

    def initialize(name:, owner:, metadata:, credentials:)
      @name = name.to_sym
      @owner = owner&.to_sym
      @metadata = metadata.dup.freeze
      @credentials = credentials.dup.freeze
      @credentials.each_key do |field|
        define_singleton_method(field) { credentials.fetch(field) }
      end
      freeze
    end

    def fields
      credentials.keys
    end

    def [](field)
      credentials.fetch(field.to_sym)
    end

    # A set can contain secrets, so it is never safe to render wholesale.
    def to_s
      REDACTED
    end

    def inspect
      rendered = credentials.map do |field, credential|
        "#{field}=#{credential.secret? ? REDACTED : credential.value}"
      end.join(" ")
      "#<#{self.class.name} name=#{name} owner=#{owner} " \
        "fields=#{fields.join(",")} #{rendered}>"
    end

    def safe_summary
      {
        name: name,
        owner: owner,
        metadata_keys: metadata.keys.map(&:to_s).sort,
        fields: credentials.transform_values(&:safe_summary)
      }
    end
  end
  end
end

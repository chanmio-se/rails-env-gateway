# frozen_string_literal: true

require "env/gateway/logging"

module Env
  module Gateway
  # Base error. Only allow-listed context fields reach the message, and their
  # values are sanitized, so a secret can never be interpolated into an
  # exception message even if a caller passes an unexpected context key.
  class Error < StandardError
    SAFE_CONTEXT_KEYS = %i[
      provider keys stage error_class secret_id env_key credential
    ].freeze

    attr_reader :credential_name, :context

    def initialize(message = nil, credential_name: nil, **context)
      @credential_name = credential_name
      @context = context.reject { |_key, value| value.nil? }
      super(build_message(message))
    end

    private

    def build_message(message)
      parts = ["[Env::Gateway]"]
      parts << "credential=#{Logging.sanitize(credential_name)}" if credential_name
      safe_context.each { |key, value| parts << "#{key}=#{Logging.sanitize(value)}" }
      safe_message = Logging.sanitize(message)
      parts << safe_message unless safe_message.empty?
      parts.join(" ")
    end

    def safe_context
      @context.select { |key, _value| SAFE_CONTEXT_KEYS.include?(key.to_sym) }
    end
  end

  class ConfigurationError < Error; end
  class UnknownCredentialError < Error; end
  class UnknownProviderError < Error; end

  class ProviderError < Error; end
  class MissingCredentialError < ProviderError; end
  class UnsupportedOperationError < Error; end
  end
end

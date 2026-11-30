# frozen_string_literal: true

module Env
  module Gateway
  module Logging
    # Silent logger used by default. Host applications (and the Railtie) can
    # replace it with Rails.logger or any Logger-compatible object.
    class Null
      LEVELS = %i[debug info warn error fatal].freeze

      LEVELS.each do |level|
        define_method(level) { |*_args, **_kwargs| nil }
      end

      def formatter=(_value); end
      def level=(_value); end
      def level; nil; end
    end

    # Only these fields are ever forwarded to a logger. Raw credential values
    # are deliberately not part of the allow list.
    SAFE_FIELDS = %i[
      credential provider source fingerprint fetched_at status step error_class
      strategy owner result listener reason event detail count
    ].freeze

    SAFE_SCALARS = [Symbol, Numeric, TrueClass, FalseClass, NilClass, Time].freeze

    module_function

    def log(logger, level, event, **fields)
      logger = logger.call if logger.respond_to?(:call)
      return unless logger
      return unless logger.respond_to?(level)

      safe = fields.select { |key, _value| SAFE_FIELDS.include?(key) }
      message = ([event.to_s] + safe.map { |key, value| "#{key}=#{sanitize(value)}" }).join(" ")
      logger.public_send(level, message)
    rescue StandardError
      # Logging must never break credential access.
      nil
    end

    def sanitize(value)
      case value
      when *SAFE_SCALARS
        value.to_s
      when String
        value.length > 120 ? "#{value[0, 117]}..." : value
      when Hash
        value.keys.map(&:to_s).sort.join(",")
      when Array
        "[#{value.length} items]"
      else
        value.class.name
      end
    end
  end
  end
end

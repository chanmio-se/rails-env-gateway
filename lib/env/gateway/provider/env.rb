# frozen_string_literal: true

require "digest"

module Env
  module Gateway
  module Provider
    # Reads credentials from ENV.
    class Env < Base
      def fetch(credential_name:, **_options)
        key = env_key(credential_name)
        value = ENV[key]
        if blank?(value)
          raise MissingCredentialError.new(
            "credential is not set",
            credential_name: credential_name, provider: name, env_key: key
          )
        end

        Response.new(
          value: value,
          version: Digest::SHA256.hexdigest(value)[0, 16],
          source: "env:#{key}",
          metadata: { env_key: key }
        )
      end

      private

      def env_key(credential_name)
        configured = options[:key] || options[:env_key]
        return configured.to_s if configured

        credential_name.to_s.upcase
      end
    end
  end
  end
end

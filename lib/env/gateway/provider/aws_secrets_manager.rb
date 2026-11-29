# frozen_string_literal: true

module Env
  module Gateway
  module Provider
    # AWS Secrets Manager provider.
    #
    # The AWS SDK is loaded lazily and only when a client is not injected.
    # Tests can inject a fake client and therefore never touch AWS.
    class AwsSecretsManager < Base
      def initialize(name:, secret_id: nil, region: nil, client: nil, **options)
        super(name: name, **options)
        @secret_id = (secret_id || options[:secret_id]).to_s
        raise ConfigurationError.new("secret_id is required", provider: name) if @secret_id.empty?

        @region = region || options[:region]
        @client = client
      end

      def fetch(credential_name:, **_options)
        response = with_provider_errors(credential_name, :get_secret_value) do
          client.get_secret_value(secret_id: @secret_id)
        end

        value = field(response, :secret_string)
        if blank?(value)
          raise MissingCredentialError.new(
            "secret value is empty", credential_name: credential_name, provider: name,
            secret_id: @secret_id
          )
        end

        Response.new(
          value: value,
          version: field(response, :version_id),
          fetched_at: Time.now,
          source: "aws-secrets-manager:#{@secret_id}",
          metadata: {
            arn: field(response, :arn),
            version_stages: Array(field(response, :version_stages))
          }
        )
      end

      def description
        "aws_secrets_manager(secret_id=#{@secret_id})"
      end

      private

      def client
        @client ||= build_client
      end

      def build_client
        require "aws-sdk-secretsmanager"
        args = {}
        args[:region] = @region if @region
        ::Aws::SecretsManager::Client.new(**args)
      rescue LoadError
        raise ConfigurationError.new(
          "aws-sdk-secretsmanager must be installed when no client is injected",
          provider: name
        )
      end

      def field(object, key)
        return object[key] || object[key.to_s] if object.respond_to?(:key?)
        return object.public_send(key) if object.respond_to?(key)

        nil
      end

      def with_provider_errors(credential_name, operation)
        yield
      rescue ProviderError
        raise
      rescue StandardError => error
        raise ProviderError.new(
          "AWS Secrets Manager #{operation} failed",
          credential_name: credential_name,
          provider: name,
          error_class: error.class.name
        )
      end
    end
  end
  end
end

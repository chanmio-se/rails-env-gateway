# frozen_string_literal: true

RSpec.describe Env::Gateway::Provider::AwsSecretsManager do
  BuildResponse = Struct.new(:secret_string, :version_id, :arn, :version_stages, keyword_init: true)

  class BuildStubClient
    def get_secret_value(**params)
      BuildResponse.new(secret_string: "aws-secret-value", version_id: params[:version_id] || "ver-1")
    end
  end

  it "builds the SDK client lazily when no client is injected" do
    require "aws-sdk-secretsmanager"
    client = BuildStubClient.new
    allow(::Aws::SecretsManager::Client).to receive(:new)
      .with(region: "ap-northeast-1").and_return(client)
    provider = described_class.new(name: :aws, secret_id: "prod/api", region: "ap-northeast-1")

    expect(provider.fetch(credential_name: :api).value).to eq("aws-secret-value")
    expect(::Aws::SecretsManager::Client).to have_received(:new).with(region: "ap-northeast-1")
  end

  it "reports a clear error when the SDK is missing" do
    provider = described_class.new(name: :aws, secret_id: "prod/api")
    allow(provider).to receive(:require).with("aws-sdk-secretsmanager").and_raise(LoadError)

    expect { provider.fetch(credential_name: :api) }
      .to raise_error(Env::Gateway::ProviderError) { |error|
        expect(error.message).to include("error_class=Env::Gateway::ConfigurationError")
      }
  end

  it "raises a missing-credential error when the SDK response has no value field" do
    client = Object.new
    def client.get_secret_value(**)
      Object.new
    end
    provider = described_class.new(name: :aws, secret_id: "prod/api", client: client)

    expect { provider.fetch(credential_name: :api) }
      .to raise_error(Env::Gateway::MissingCredentialError, /secret value is empty/)
  end

  it "propagates provider errors without double wrapping" do
    client = Object.new
    def client.get_secret_value(**)
      raise Env::Gateway::MissingCredentialError, "not found"
    end
    provider = described_class.new(name: :aws, secret_id: "prod/api", client: client)

    expect { provider.fetch(credential_name: :api) }
      .to raise_error(Env::Gateway::MissingCredentialError, /not found/)
  end
end

# frozen_string_literal: true

RSpec.describe Env::Gateway::Provider::AwsSecretsManager do
  Response = Struct.new(:secret_string, :version_id, :arn, :version_stages, keyword_init: true)

  class FakeClient
    attr_reader :calls

    def initialize(responses: nil)
      @responses = responses
      @calls = []
    end

    def get_secret_value(**params)
      @calls << [:get_secret_value, params]
      return @responses.shift if @responses

      Response.new(
        secret_string: "aws-secret-value",
        version_id: "ver-current",
        arn: "arn:aws:secretsmanager:region:account:secret:demo",
        version_stages: ["AWSCURRENT"]
      )
    end
  end

  let(:client) { FakeClient.new }
  let(:provider) do
    described_class.new(name: :aws_secrets_manager, secret_id: "prod/stripe", region: "ap-northeast-1", client: client)
  end

  it "fetches the active value" do
    response = provider.fetch(credential_name: :stripe)

    expect(response.value).to eq("aws-secret-value")
    expect(response.version).to eq("ver-current")
    expect(client.calls.first[1][:secret_id]).to eq("prod/stripe")
  end

  it "returns routing metadata and source" do
    response = provider.fetch(credential_name: :stripe)

    expect(response.metadata).to include(
      arn: "arn:aws:secretsmanager:region:account:secret:demo",
      version_stages: ["AWSCURRENT"]
    )
    expect(response.source).to eq("aws-secrets-manager:prod/stripe")
    expect(response.fetched_at).to be_a(Time)
  end

  it "raises a secret-free error when the secret is empty" do
    empty_client = FakeClient.new(responses: [Response.new(secret_string: "", version_id: "v")])
    empty_provider = described_class.new(name: :aws, secret_id: "prod/empty", client: empty_client)

    expect { empty_provider.fetch(credential_name: :empty) }
      .to raise_error(Env::Gateway::MissingCredentialError) { |error|
        expect(error.message).not_to include("secret-string")
        expect(error.message).to include("credential=empty")
      }
  end

  it "wraps SDK failures without leaking the SDK message or value" do
    failing_client = Object.new
    def failing_client.get_secret_value(**)
      raise StandardError, "aws-secret-value leaked"
    end
    failing = described_class.new(name: :aws, secret_id: "prod/stripe", client: failing_client)

    expect { failing.fetch(credential_name: :stripe) }
      .to raise_error(Env::Gateway::ProviderError) { |error|
        expect(error.message).to include("error_class=StandardError")
        expect(error.message).not_to include("aws-secret-value leaked")
      }
  end

  it "requires a secret_id" do
    expect { described_class.new(name: :aws) }
      .to raise_error(Env::Gateway::ConfigurationError)
  end

  it "exposes a safe description" do
    expect(provider.description).to eq("aws_secrets_manager(secret_id=prod/stripe)")
    expect(provider.inspect).not_to include("aws-secret-value")
  end
end

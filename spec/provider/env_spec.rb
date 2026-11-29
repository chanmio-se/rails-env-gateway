# frozen_string_literal: true

RSpec.describe Env::Gateway::Provider::Env do
  let(:provider) { described_class.new(name: :env) }

  around do |example|
    original = ENV["STRIPE_API_KEY"]
    example.run
  ensure
    original.nil? ? ENV.delete("STRIPE_API_KEY") : ENV["STRIPE_API_KEY"] = original
  end

  it "reads the credential from a derived ENV key" do
    ENV["STRIPE_API_KEY"] = "secret-env-value"

    response = provider.fetch(credential_name: :stripe_api_key)

    expect(response.value).to eq("secret-env-value")
    expect(response.source).to eq("env:STRIPE_API_KEY")
    expect(response.version).to match(/\A[0-9a-f]{16}\z/)
  end

  it "supports an explicit ENV key" do
    ENV["STRIPE_API_KEY"] = "secret-env-value"
    configured = described_class.new(name: :env, key: "STRIPE_API_KEY")

    expect(configured.fetch(credential_name: :stripe).value).to eq("secret-env-value")
  end

  it "raises a secret-free error when the ENV key is missing" do
    ENV.delete("STRIPE_API_KEY")

    expect { provider.fetch(credential_name: :stripe_api_key) }
      .to raise_error(Env::Gateway::MissingCredentialError) { |error|
        expect(error.message).to include("credential=stripe_api_key")
        expect(error.message).not_to include("secret")
      }
  end

  it "supports the env_key alias and derives a version from the value" do
    ENV["STRIPE_API_KEY"] = "secret-env-value"
    configured = described_class.new(name: :env, env_key: "STRIPE_API_KEY")

    response = configured.fetch(credential_name: :stripe)

    expect(response.value).to eq("secret-env-value")
    expect(response.metadata).to eq(env_key: "STRIPE_API_KEY")
    expect(response.version).to eq(Digest::SHA256.hexdigest("secret-env-value")[0, 16])
  end

  it "rejects a blank ENV value" do
    ENV["STRIPE_API_KEY"] = ""

    expect { provider.fetch(credential_name: :stripe_api_key) }
      .to raise_error(Env::Gateway::MissingCredentialError, /env_key=STRIPE_API_KEY/)
  end

  it "redacts the value in inspect" do
    ENV["STRIPE_API_KEY"] = "secret-env-value"

    expect(provider.fetch(credential_name: :stripe_api_key).inspect)
      .not_to include("secret-env-value")
  end
end

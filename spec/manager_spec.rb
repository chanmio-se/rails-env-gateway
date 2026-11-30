# frozen_string_literal: true

RSpec.describe Env::Gateway::Manager do
  around do |example|
    originals = { "API_KEY" => ENV["API_KEY"], "API" => ENV["API"] }
    example.run
  ensure
    originals.each do |key, value|
      value.nil? ? ENV.delete(key) : ENV[key] = value
    end
  end

  subject(:manager) { described_class.new(Env::Gateway.configuration) }

  def configure
    Env::Gateway.configure do |config|
      config.register(:api) do
        env_key "API_KEY"
        owner :ops
        metadata service: "billing"
      end
    end
  end

  it "fetches credentials from ENV" do
    ENV["API_KEY"] = "secret"
    configure

    credential = manager.fetch(:api)

    expect(credential.value).to eq("secret")
    expect(credential.fingerprint).to match(/\A[0-9a-f]{16}\z/)
    expect(credential.source).to eq("env:API_KEY")
    expect(credential.metadata).to eq(service: "billing", env_key: "API_KEY")
  end

  it "derives the ENV key from the credential name when omitted" do
    ENV["API"] = "secret"
    Env::Gateway.configure { |config| config.register(:api) { owner :ops } }

    expect(manager.fetch(:api).source).to eq("env:API")
  end

  it "exposes a metadata-only status" do
    configure

    expect(manager.status(:api)).to eq(
      name: :api, owner: :ops, metadata_keys: ["service"]
    )
  end

  it "raises a safe error when the ENV key is missing" do
    ENV.delete("API_KEY")
    configure

    expect { manager.fetch(:api) }
      .to raise_error(Env::Gateway::MissingCredentialError) { |error|
        expect(error.message).to include("env_key=API_KEY")
        expect(error.message).not_to include("secret")
      }
  end

  it "wraps unexpected ENV errors without leaking their message" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("API_KEY").and_raise(RuntimeError, "boom-secret")
    configure

    expect { manager.fetch(:api) }
      .to raise_error(Env::Gateway::ProviderError) { |error|
        expect(error.message).to include("error_class=RuntimeError")
        expect(error.message).not_to include("boom-secret")
      }
  end

  it "raises a safe error for unknown credentials" do
    configure

    expect { manager.status(:missing) }
      .to raise_error(Env::Gateway::UnknownCredentialError, /credential=missing/)
  end
end

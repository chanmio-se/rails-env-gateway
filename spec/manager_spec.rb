# frozen_string_literal: true

RSpec.describe Env::Gateway::Manager do
  let(:provider) do
    SpecSupport::FakeProvider.new(responses: [{ value: "secret", version: "v1" }])
  end

  subject(:manager) { described_class.new(Env::Gateway.configuration) }

  def configure
    provider_ref = provider
    Env::Gateway.configure do |config|
      config.register_provider(:fake) { |**_options| provider_ref }
      config.register(:api) do
        provider :fake
        owner :ops
        metadata service: "billing"
      end
    end
  end

  it "fetches credentials from the provider" do
    configure

    credential = manager.fetch(:api)

    expect(credential.value).to eq("secret")
    expect(credential.version).to eq("v1")
  end

  it "exposes status for registered credentials" do
    configure

    expect(manager.status(:api)).to eq(
      name: :api, owner: :ops, provider: :fake, metadata_keys: ["service"]
    )
  end

  it "raises a safe error for unknown credentials" do
    configure

    expect { manager.status(:missing) }
      .to raise_error(Env::Gateway::UnknownCredentialError, /credential=missing/)
  end
end

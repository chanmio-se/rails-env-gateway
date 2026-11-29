# frozen_string_literal: true

RSpec.describe Env::Gateway do
  around do |example|
    original = ENV["STRIPE_KEY"]
    example.run
  ensure
    original.nil? ? ENV.delete("STRIPE_KEY") : ENV["STRIPE_KEY"] = original
  end

  def register_stripe(config)
    config.register(:stripe) do
      provider :env, key: "STRIPE_KEY"
      owner :deal
      metadata service: "payments"
    end
  end

  it "exposes a declarative configuration and hides provider details from fetch" do
    ENV["STRIPE_KEY"] = "secret-token"
    described_class.configure { |config| register_stripe(config) }

    credential = described_class.fetch(:stripe)

    expect(credential).to be_a(Env::Gateway::Credential)
    expect(credential.value).to eq("secret-token")
    expect(credential.source).to eq("env:STRIPE_KEY")
    expect(described_class.fetch_value(:stripe)).to eq("secret-token")
  end

  it "redacts credentials in to_s, inspect and status output" do
    ENV["STRIPE_KEY"] = "secret-token"
    described_class.configure { |config| register_stripe(config) }
    credential = described_class.fetch(:stripe)

    expect(credential.to_s).not_to include("secret-token")
    expect(credential.inspect).not_to include("secret-token")
    expect(described_class.status.to_s).not_to include("secret-token")
    expect(credential.safe_summary).not_to have_key(:value)
  end

  it "reports status for registered credentials" do
    ENV["STRIPE_KEY"] = "secret-token"
    described_class.configure { |config| register_stripe(config) }

    status = described_class.status(:stripe)
    expect(status).to eq(
      name: :stripe, owner: :deal, provider: :env, metadata_keys: ["service"]
    )
    expect(described_class.status.map { |row| row[:name] }).to eq([:stripe])
  end
end

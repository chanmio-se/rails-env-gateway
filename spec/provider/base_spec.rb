# frozen_string_literal: true

RSpec.describe Env::Gateway::Provider::Base do
  subject(:provider) { described_class.new(name: "env", region: "us-east-1") }

  it "normalizes its name and keeps a frozen copy of options" do
    options = { region: "us-east-1" }
    configured = described_class.new(name: :env, **options)
    options[:region] = "changed"

    expect(configured.name).to eq(:env)
    expect(configured.options).to eq(region: "us-east-1")
    expect(configured.options).to be_frozen
  end

  it "requires subclasses to implement fetch" do
    expect { provider.fetch(credential_name: :api) }
      .to raise_error(NotImplementedError, /fetch must be implemented/)
  end

  it "exposes a safe default description" do
    expect(provider.description).to eq("env")
    expect(provider.description).not_to include("us-east-1")
  end
end

RSpec.describe Env::Gateway::Provider::Response do
  it "normalizes and freezes non-secret routing information" do
    metadata = { env_key: "API_KEY" }
    response = described_class.new(
      value: :secret, version: 12, fetched_at: Time.at(0),
      source: :env, metadata: metadata
    )
    metadata[:env_key] = "changed"

    expect(response.value).to eq("secret")
    expect(response.value).to be_frozen
    expect(response.version).to eq("12")
    expect(response.fetched_at).to eq(Time.at(0))
    expect(response.source).to eq("env")
    expect(response.metadata).to eq(env_key: "API_KEY")
    expect(response.metadata).to be_frozen
  end

  it "allows a missing version" do
    expect(described_class.new(value: "secret").version).to be_nil
  end

  it "redacts the value in inspect" do
    response = described_class.new(value: "top-secret", version: "v1", source: "fake")

    expect(response.inspect).to include("source=fake", "version=v1", "value=[FILTERED]")
    expect(response.inspect).not_to include("top-secret")
  end
end

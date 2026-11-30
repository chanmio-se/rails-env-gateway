# frozen_string_literal: true

RSpec.describe Env::Gateway::Definition do
  def definition(**overrides)
    described_class.new(
      **{ name: "api", owner: "ops" }.merge(overrides)
    )
  end

  it "applies safe defaults" do
    subject = definition

    expect(subject.name).to eq(:api)
    expect(subject.env_key).to be_nil
    expect(subject.owner).to eq(:ops)
    expect(subject.metadata).to eq({})
  end

  it "is frozen and keeps copies of mutable inputs" do
    metadata = { service: "payments" }
    subject = definition(metadata: metadata)
    metadata[:service] = "changed"

    expect(subject).to be_frozen
    expect(subject.metadata).to eq(service: "payments")
    expect(subject.metadata).to be_frozen
  end

  it "exposes a safe summary without the ENV key" do
    subject = definition(
      env_key: "STRIPE_API_KEY",
      metadata: { zone: "b", tier: "a" }
    )

    expect(subject.to_h).to eq(
      name: :api,
      owner: :ops,
      metadata_keys: %w[tier zone]
    )
    expect(subject.to_h.to_s).not_to include("STRIPE_API_KEY")
  end
end

RSpec.describe Env::Gateway::DefinitionDSL do
  subject(:dsl) { described_class.new }

  it "merges positional and keyword metadata options" do
    dsl.env_key("API_KEY")
       .metadata({ tier: "critical" }, service: "billing")
       .owner("ops")

    definition = dsl.build(:api)

    expect(definition.env_key).to eq("API_KEY")
    expect(definition.metadata).to eq(tier: "critical", service: "billing")
    expect(definition.owner).to eq(:ops)
  end

  it "merges repeated metadata declarations" do
    dsl.metadata(tier: "critical").metadata(service: "billing")

    expect(dsl.build(:api).metadata).to eq(tier: "critical", service: "billing")
  end

  it "normalizes configured ENV keys to strings" do
    dsl.env_key(:api_key).owner(:ops)

    expect(dsl.build(:api).env_key).to eq("api_key")
  end
end

# frozen_string_literal: true

RSpec.describe Env::Gateway::Definition do
  def definition(**overrides)
    described_class.new(
      **{ name: "api", provider_name: "env", owner: "ops" }.merge(overrides)
    )
  end

  it "applies safe defaults" do
    subject = definition

    expect(subject.name).to eq(:api)
    expect(subject.provider_name).to eq(:env)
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

  it "exposes a safe summary without provider options or secret-bearing fields" do
    subject = definition(
      provider_name: :aws_secrets_manager,
      provider_options: { secret_id: "prod/api", region: "us-east-1" },
      metadata: { zone: "b", tier: "a" }
    )

    expect(subject.to_h).to eq(
      name: :api,
      provider: :aws_secrets_manager,
      owner: :ops,
      metadata_keys: %w[tier zone]
    )
    expect(subject.to_h.to_s).not_to include("prod/api")
  end
end

RSpec.describe Env::Gateway::DefinitionDSL do
  subject(:dsl) { described_class.new }

  it "merges positional and keyword options for each section" do
    dsl.provider("env", { key: "API_KEY" }, region: "us-east-1")
       .metadata({ tier: "critical" }, service: "billing")
       .owner("ops")

    definition = dsl.build(:api)

    expect(definition.provider_name).to eq(:env)
    expect(definition.provider_options).to eq(key: "API_KEY", region: "us-east-1")
    expect(definition.metadata).to eq(tier: "critical", service: "billing")
    expect(definition.owner).to eq(:ops)
  end

  it "merges repeated metadata declarations" do
    dsl.provider(:env)
       .metadata(tier: "critical").metadata(service: "billing")

    definition = dsl.build(:api)

    expect(definition.metadata).to eq(tier: "critical", service: "billing")
  end

  it "ignores non-hash positional options" do
    dsl.provider("env").owner(:ops)

    expect(dsl.build(:api).provider_options).to be_empty
  end
end

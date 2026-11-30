# frozen_string_literal: true

RSpec.describe Env::Gateway::Registry do
  it "registers and fetches definitions by symbol or string" do
    definition = Env::Gateway::Definition.new(name: :stripe, owner: :deal)
    registry = described_class.new
    registry.register(definition)

    expect(registry.fetch(:stripe)).to equal(definition)
    expect(registry.fetch("stripe")).to equal(definition)
    expect(registry.names).to eq([:stripe])
  end

  it "raises a safe error for unknown credentials" do
    expect { described_class.new.fetch(:missing) }
      .to raise_error(Env::Gateway::UnknownCredentialError, /credential=missing/)
  end
end

RSpec.describe Env::Gateway::Configuration do
  let(:config) { described_class.new }

  it "builds definitions from the declarative DSL" do
    config.register(:stripe) do
      env_key "STRIPE_API_KEY"
      owner :deal
      metadata tier: "critical"
    end

    definition = config.registry.fetch(:stripe)
    expect(definition.env_key).to eq("STRIPE_API_KEY")
    expect(definition.owner).to eq(:deal)
    expect(definition.metadata).to eq(tier: "critical")
  end

  it "supports block arguments as well as instance_eval style blocks" do
    config.register(:sendgrid) do |definition|
      definition.env_key "SENDGRID_KEY"
      definition.owner :membership
    end

    definition = config.registry.fetch(:sendgrid)
    expect(definition.env_key).to eq("SENDGRID_KEY")
  end

  it "requires an owner" do
    expect {
      config.register(:no_owner) { env_key "API_KEY" }
    }.to raise_error(Env::Gateway::ConfigurationError, /owner is required/)
  end

  it "keeps the ENV key out of safe definitions" do
    config.register(:stripe) do
      env_key "STRIPE_API_KEY"
      owner :deal
    end

    summary = config.registry.fetch(:stripe).to_h
    expect(summary).not_to have_key(:env_key)
    expect(summary[:name]).to eq(:stripe)
  end
end

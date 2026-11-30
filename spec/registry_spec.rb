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

  it "registers and fetches service definitions" do
    definition = Env::Gateway::ServiceDefinition.new(
      name: :stripe, owner: :deal, metadata: {}, fields: []
    )
    registry = described_class.new
    registry.register_service(definition)

    expect(registry.fetch_service("stripe")).to equal(definition)
    expect(registry.service_names).to eq([:stripe])
    expect(registry.service_registered?(:stripe)).to be(true)
  end

  it "raises a safe error for unknown services" do
    expect { described_class.new.fetch_service(:missing) }
      .to raise_error(Env::Gateway::UnknownCredentialError, /credential=missing/)
  end

  it "clears credentials and services together" do
    registry = described_class.new
    registry.register(Env::Gateway::Definition.new(name: :api, owner: :ops))
    registry.register_service(
      Env::Gateway::ServiceDefinition.new(name: :stripe, owner: :deal, metadata: {}, fields: [])
    )

    registry.clear

    expect(registry.names).to be_empty
    expect(registry.service_names).to be_empty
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

# frozen_string_literal: true

RSpec.describe Env::Gateway::Registry do
  it "registers and fetches definitions by symbol or string" do
    definition = Env::Gateway::Definition.new(
      name: :stripe, provider_name: :env, owner: :deal
    )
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
      provider :aws_secrets_manager, secret_id: "prod/stripe", region: "us-east-1"
      owner :deal
      metadata tier: "critical"
    end

    definition = config.registry.fetch(:stripe)
    expect(definition.provider_name).to eq(:aws_secrets_manager)
    expect(definition.provider_options[:secret_id]).to eq("prod/stripe")
    expect(definition.owner).to eq(:deal)
    expect(definition.metadata).to eq(tier: "critical")
  end

  it "supports block arguments as well as instance_eval style blocks" do
    config.register(:sendgrid) do |definition|
      definition.provider :env, key: "SENDGRID_KEY"
      definition.owner :membership
    end

    definition = config.registry.fetch(:sendgrid)
    expect(definition.provider_options).to eq(key: "SENDGRID_KEY")
  end

  it "rejects unknown providers and missing owners" do
    expect {
      config.register(:bad_provider) { provider :vault; owner :ops }
    }.to raise_error(Env::Gateway::UnknownProviderError)

    expect {
      config.register(:no_owner) { provider :env }
    }.to raise_error(Env::Gateway::ConfigurationError, /owner is required/)
  end

  it "allows custom providers" do
    custom_provider = Class.new(Env::Gateway::Provider::Base)
    config.register_provider(:vault, custom_provider)

    expect {
      config.register(:db) { provider :vault; owner :ops }
    }.not_to raise_error
  end

  it "keeps provider options out of safe definitions" do
    config.register(:stripe) do
      provider :aws_secrets_manager, secret_id: "prod/stripe"
      owner :deal
    end

    summary = config.registry.fetch(:stripe).to_h
    expect(summary).not_to have_key(:provider_options)
    expect(summary[:provider]).to eq(:aws_secrets_manager)
  end
end

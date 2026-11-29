# frozen_string_literal: true

RSpec.describe Env::Gateway::Configuration do
  subject(:config) { described_class.new }

  it "starts with built-in providers" do
    expect(config.provider_factory.names).to include(:env, :aws_secrets_manager, :aws)
  end

  it "validates every registered definition on demand" do
    config.register(:valid) { provider :env; owner :ops }
    expect(config.validate!).to equal(config)

    invalid = Env::Gateway::Definition.new(name: :broken, provider_name: :env)
    config.registry.register(invalid)

    expect { config.validate! }
      .to raise_error(Env::Gateway::ConfigurationError, /owner is required/)
  end

  it "requires a registration block" do
    expect { config.register(:api) }
      .to raise_error(Env::Gateway::ConfigurationError, /registration block required/)
  end
end

RSpec.describe Env::Gateway::Provider::Factory do
  subject(:factory) { described_class.new }

  let(:provider_class) { Class.new(Env::Gateway::Provider::Base) }

  it "registers and builds providers from classes or blocks" do
    expect(factory.register(:from_class, provider_class)).to equal(factory)
    factory.register(:from_block) { |name:, **_options| provider_class.new(name: name) }

    expect(factory.build(:from_class, name: :ignored)).to be_a(provider_class)
    expect(factory.build(:from_block, name: :custom).name).to eq(:custom)
    expect(factory.names).to contain_exactly(:from_class, :from_block)
  end

  it "reports registered providers and rejects unknown ones" do
    factory.register(:env, provider_class)

    expect(factory).to be_registered("env")
    expect(factory).not_to be_registered(:missing)
    expect { factory.build(:missing) }
      .to raise_error(Env::Gateway::UnknownProviderError, /provider=missing/)
  end

  it "requires a builder" do
    expect { factory.register(:broken) }
      .to raise_error(Env::Gateway::ConfigurationError, /provider builder or class required/)
  end
end

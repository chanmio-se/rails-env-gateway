# frozen_string_literal: true

RSpec.describe Env::Gateway::Configuration do
  subject(:config) { described_class.new }

  it "validates every registered definition on demand" do
    config.register(:valid) do
      env_key "VALID_KEY"
      owner :ops
    end
    expect(config.validate!).to equal(config)

    invalid = Env::Gateway::Definition.new(name: :broken)
    config.registry.register(invalid)

    expect { config.validate! }
      .to raise_error(Env::Gateway::ConfigurationError, /owner is required/)
  end

  it "requires an explicit ENV key" do
    expect { config.register(:api) { owner :ops } }
      .to raise_error(Env::Gateway::ConfigurationError, /env_key is required/)
  end

  it "requires a registration block" do
    expect { config.register(:api) }
      .to raise_error(Env::Gateway::ConfigurationError, /registration block required/)
  end
end

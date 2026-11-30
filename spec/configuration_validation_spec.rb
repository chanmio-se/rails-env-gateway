# frozen_string_literal: true

RSpec.describe Env::Gateway::Configuration do
  subject(:config) { described_class.new }

  it "validates every registered definition on demand" do
    config.register(:valid) { owner :ops }
    expect(config.validate!).to equal(config)

    invalid = Env::Gateway::Definition.new(name: :broken)
    config.registry.register(invalid)

    expect { config.validate! }
      .to raise_error(Env::Gateway::ConfigurationError, /owner is required/)
  end

  it "requires a registration block" do
    expect { config.register(:api) }
      .to raise_error(Env::Gateway::ConfigurationError, /registration block required/)
  end
end

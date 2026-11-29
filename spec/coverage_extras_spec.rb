# frozen_string_literal: true

RSpec.describe Env::Gateway::Credential do
  def credential(**overrides)
    described_class.new(
      **{ name: :api, value: "secret", version: "v1", source: "fake" }.merge(overrides)
    )
  end

  it "rejects empty values" do
    expect { credential(value: "") }
      .to raise_error(ArgumentError, /value must not be empty/)
    expect { credential(value: nil) }
      .to raise_error(ArgumentError, /value must not be empty/)
  end

  it "redacts to_s and inspect" do
    original = credential

    expect(original.to_s).to eq(described_class::REDACTED)
    expect(original.inspect).to include("value=#{described_class::REDACTED}")
    expect(original.inspect).not_to include("secret")
  end

  it "exposes a safe summary without the value" do
    summary = credential(owner: :ops).safe_summary

    expect(summary).to eq(
      name: :api, owner: :ops, source: "fake", version: "v1", fetched_at: summary[:fetched_at]
    )
    expect(summary).not_to have_key(:value)
  end
end

RSpec.describe Env::Gateway::Registry do
  it "reports registration and can be cleared" do
    registry = described_class.new
    definition = Env::Gateway::Definition.new(
      name: :api, provider_name: :env, owner: :ops
    )
    registry.register(definition)

    expect(registry).to be_registered(:api)
    expect(registry).to be_registered("api")
    expect(registry).not_to be_registered(:missing)
    expect(registry.names).to be_frozen
    expect(registry.all).to be_frozen

    expect(registry.clear).to equal(registry)
    expect(registry.names).to be_empty
  end
end

RSpec.describe Env::Gateway::DefinitionDSL do
  it "treats a hash first argument as options for provider" do
    definition = described_class.new.provider({ key: "API_KEY" })
                                .owner(:ops)
                                .build(:api)

    expect(definition.provider_name).to eq(:env)
    expect(definition.provider_options).to eq(key: "API_KEY")
  end
end

RSpec.describe Env::Gateway do
  it "exposes the configured logger" do
    logger = SpecSupport::MemoryLogger.new
    described_class.configure do |config|
      config.logger = logger
      config.register(:api) do
        provider :env
        owner :ops
      end
    end

    expect(described_class.logger).to equal(logger)
  end
end

RSpec.describe Env::Gateway::Manager do
  it "propagates domain errors from providers without wrapping them" do
    Env::Gateway.configure do |config|
      config.register_provider(:failing) do |**_options|
        Class.new(Env::Gateway::Provider::Base) do
          def fetch(credential_name:, **_options)
            raise Env::Gateway::MissingCredentialError, "not configured"
          end
        end.new(name: :failing)
      end
      config.register(:api) do
        provider :failing
        owner :ops
      end
    end

    expect { Env::Gateway.fetch(:api) }
      .to raise_error(Env::Gateway::MissingCredentialError, /not configured/)
  end

  it "wraps unexpected provider errors" do
    Env::Gateway.configure do |config|
      config.register_provider(:broken) do |**_options|
        Class.new(Env::Gateway::Provider::Base) do
          def fetch(credential_name:, **_options)
            raise RuntimeError, "boom-secret"
          end
        end.new(name: :broken)
      end
      config.register(:api) do
        provider :broken
        owner :ops
      end
    end

    expect { Env::Gateway.fetch(:api) }
      .to raise_error(Env::Gateway::ProviderError) { |error|
        expect(error.message).to include("error_class=RuntimeError")
        expect(error.message).not_to include("boom-secret")
      }
  end
end

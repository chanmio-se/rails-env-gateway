# frozen_string_literal: true

RSpec.describe "service credentials" do
  ENV_KEYS = %w[STRIPE_KEY STRIPE_PASSWORD STRIPE_CLIENT_ID STRIPE_BASE_URL].freeze

  around do |example|
    originals = ENV_KEYS.to_h { |key| [key, ENV[key]] }
    example.run
  ensure
    originals.each do |key, value|
      value.nil? ? ENV.delete(key) : ENV[key] = value
    end
  end

  def configure_service
    Env::Gateway.configure do |config|
      config.service :stripe do
        owner :deal
        metadata runbook: "docs/runbooks/credential.md"

        credential :key, env_key: "STRIPE_KEY"
        credential :password, env_key: "STRIPE_PASSWORD"
        credential :id, env_key: "STRIPE_CLIENT_ID", secret: false
        credential :url, env_key: "STRIPE_BASE_URL", secret: false
      end
    end
  end

  def set_env
    ENV["STRIPE_KEY"] = "secret-key"
    ENV["STRIPE_PASSWORD"] = "secret-password"
    ENV["STRIPE_CLIENT_ID"] = "client-id"
    ENV["STRIPE_BASE_URL"] = "https://api.stripe.com"
  end

  describe Env::Gateway::ServiceDSL do
    it "keeps explicit ENV keys and secret flags on each field" do
      config = Env::Gateway::Configuration.new
      config.service(:stripe) do
        owner :deal
        credential :key, env_key: "STRIPE_CUSTOM_KEY"
        credential :id, env_key: "STRIPE_CLIENT_ID", secret: false
      end

      definition = config.registry.fetch_service(:stripe)
      expect(definition.fields.map(&:name)).to eq(%i[key id])
      expect(definition.field(:key).env_key).to eq("STRIPE_CUSTOM_KEY")
      expect(definition.field(:key)).to be_secret
      expect(definition.field(:id).env_key).to eq("STRIPE_CLIENT_ID")
      expect(definition.field(:id)).not_to be_secret
    end

    it "requires an explicit ENV key for every field" do
      config = Env::Gateway::Configuration.new

      expect { config.service(:stripe) { credential :key } }
        .to raise_error(Env::Gateway::ConfigurationError, /env_key is required/)
    end

    it "keeps ENV keys out of safe service summaries" do
      config = Env::Gateway::Configuration.new
      config.service(:stripe) do
        owner :deal
        credential :key, env_key: "STRIPE_PASSWORD"
      end

      expect(config.registry.fetch_service(:stripe).to_h.to_s).not_to include("STRIPE_PASSWORD")
    end

    it "requires an owner and at least one field" do
      config = Env::Gateway::Configuration.new

      expect { config.service(:stripe) { credential :key, env_key: "STRIPE_KEY" } }
        .to raise_error(Env::Gateway::ConfigurationError, /owner is required/)
      expect { config.service(:stripe) { owner :deal } }
        .to raise_error(Env::Gateway::ConfigurationError, /at least one credential field/)
    end

    it "rejects duplicate fields" do
      config = Env::Gateway::Configuration.new

      expect {
        config.service(:stripe) do
          owner :deal
          credential :key, env_key: "STRIPE_KEY"
          credential :key, env_key: "STRIPE_KEY"
        end
      }.to raise_error(Env::Gateway::ConfigurationError, /duplicate credential field/)
    end

    it "rejects field names reserved by CredentialSet" do
      config = Env::Gateway::Configuration.new

      expect {
        config.service(:stripe) do
          owner :deal
          credential :fields, env_key: "STRIPE_FIELDS"
        end
      }.to raise_error(Env::Gateway::ConfigurationError, /reserved credential field/)
    end
  end

  describe Env::Gateway::Manager do
    it "fetches every field as a CredentialSet" do
      set_env
      configure_service

      set = Env::Gateway.service(:stripe)

      expect(set).to be_a(Env::Gateway::CredentialSet)
      expect(set.fields).to eq(%i[key password id url])
      expect(set.key.value).to eq("secret-key")
      expect(set.password).to be_secret
      expect(set.id).not_to be_secret
      expect(set.key.metadata[:service_name]).to eq(:stripe)
      expect(set.key.source).to eq("env:STRIPE_KEY")
      expect(set.key.fingerprint).to match(/\A[0-9a-f]{16}\z/)
      expect(set.metadata[:runbook]).to eq("docs/runbooks/credential.md")
    end

    it "redacts secret fields but renders fields marked secret: false" do
      set_env
      configure_service
      set = Env::Gateway.service(:stripe)

      expect(set.to_s).to eq(Env::Gateway::CredentialSet::REDACTED)
      expect(set.inspect).not_to include("secret-key", "secret-password")
      expect(set.inspect).to include("client-id", "https://api.stripe.com")
      expect(set.safe_summary[:fields][:key]).not_to have_key(:value)
      expect(set.safe_summary[:fields][:id][:value]).to eq("client-id")
      expect(set.safe_summary.to_s).not_to include("secret-password")
    end

    it "fails fast with a safe error when a field is missing" do
      set_env
      ENV.delete("STRIPE_PASSWORD")
      configure_service

      expect { Env::Gateway.service(:stripe) }
        .to raise_error(Env::Gateway::MissingCredentialError) { |error|
          expect(error.message).to include("credential=password", "env_key=STRIPE_PASSWORD")
          expect(error.message).to include("service_name=stripe")
          expect(error.message).not_to include("secret-key")
        }
    end

    it "fetches a single field value with service_value" do
      set_env
      configure_service

      expect(Env::Gateway.service_value(:stripe, :id)).to eq("client-id")
      expect(Env::Gateway.service_value(:stripe, "key")).to eq("secret-key")
    end

    it "raises a safe error for an unknown field" do
      configure_service

      expect { Env::Gateway.service_value(:stripe, :missing) }
        .to raise_error(Env::Gateway::UnknownCredentialError, /credential=stripe\.missing/)
    end

    it "reports service fields in status without values" do
      set_env
      configure_service

      expect(Env::Gateway.status(:stripe)).to eq(
        name: :stripe,
        owner: :deal,
        metadata_keys: ["runbook"],
        fields: %i[key password id url]
      )
      expect(Env::Gateway.status.to_s).not_to include("secret-key", "client-id")
    end

    it "raises a safe error for unknown services" do
      expect { Env::Gateway.service(:missing) }
        .to raise_error(Env::Gateway::UnknownCredentialError, /credential=missing/)
    end

    it "rejects a name already used by a credential or a service" do
      Env::Gateway.configure do |config|
        config.register(:checkout) do
          env_key "CHECKOUT_KEY"
          owner :deal
        end
      end

      expect {
        Env::Gateway.configure do |config|
          config.service(:checkout) do
            owner :deal
            credential :key, env_key: "CHECKOUT_KEY"
          end
        end
      }.to raise_error(Env::Gateway::ConfigurationError, /already registered as a credential/)

      Env::Gateway.configure do |config|
        config.service(:payments) do
          owner :deal
          credential :key, env_key: "PAYMENTS_KEY"
        end
      end

      expect {
        Env::Gateway.configure do |config|
          config.register(:payments) do
            env_key "PAYMENTS_KEY"
            owner :deal
          end
        end
      }.to raise_error(Env::Gateway::ConfigurationError, /already registered as a service/)
    end
  end
end

# frozen_string_literal: true

RSpec.describe Env::Gateway::Error do
  it "assembles messages from safe context fields" do
    error = described_class.new(
      "provider failed", credential_name: :api, provider: :fake, error_class: "RuntimeError"
    )

    expect(error.message).to eq(
      "[Env::Gateway] credential=api provider=fake error_class=RuntimeError provider failed"
    )
    expect(error.credential_name).to eq(:api)
    expect(error.context).to eq(provider: :fake, error_class: "RuntimeError")
  end

  it "omits nil context values and works without a message" do
    error = described_class.new(credential_name: :api, provider: nil)

    expect(error.message).to eq("[Env::Gateway] credential=api")
    expect(error.context).to be_empty
  end

  it "drops non-allow-listed context and sanitizes values before interpolation" do
    error = described_class.new(
      "provider failed", credential_name: :api, provider: :fake,
      value: "top-secret", password: "also-secret", keys: "x" * 200
    )

    expect(error.message).not_to include("top-secret", "also-secret")
    expect(error.message).to eq(
      "[Env::Gateway] credential=api provider=fake keys=#{"x" * 117}... provider failed"
    )
  end

  it "provides distinct error types for lifecycle failures" do
    expect(Env::Gateway::MissingCredentialError.ancestors)
      .to include(Env::Gateway::ProviderError, described_class)
    expect(Env::Gateway::UnsupportedOperationError.ancestors)
      .to include(described_class)
    expect(described_class).to be < StandardError
  end
end

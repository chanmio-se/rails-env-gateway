# frozen_string_literal: true

RSpec.describe "secret redaction" do
  it "redacts credential objects" do
    credential = Env::Gateway::Credential.new(
      name: :api, value: "top-secret-value", fingerprint: "v1", source: "env:API"
    )

    expect(credential.inspect).not_to include("top-secret-value")
    expect(credential.to_s).to eq(Env::Gateway::Credential::REDACTED)
    expect(credential.value).to eq("top-secret-value")
  end

  it "does not interpolate values into configuration errors" do
    error = Env::Gateway::ProviderError.new(
      "provider failed", credential_name: :api, error_class: "RuntimeError"
    )

    expect(error.message).to include("credential=api")
    expect(error.message).not_to include("value=")
  end
end

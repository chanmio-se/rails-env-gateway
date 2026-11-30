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

  it "renders only fields explicitly marked secret: false" do
    credential = Env::Gateway::Credential.new(
      name: :url, value: "https://example.com", fingerprint: "v1", source: "env:URL", secret: false
    )

    expect(credential).not_to be_secret
    expect(credential.to_s).to eq("https://example.com")
    expect(credential.inspect).to include("value=https://example.com")
    expect(credential.safe_summary).to have_key(:value)
  end

  it "does not interpolate values into configuration errors" do
    error = Env::Gateway::ProviderError.new(
      "provider failed", credential_name: :api, error_class: "RuntimeError"
    )

    expect(error.message).to include("credential=api")
    expect(error.message).not_to include("value=")
  end
end

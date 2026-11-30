# frozen_string_literal: true

# Faraday に service の credential を渡す例。
# Faraday は env-gateway の依存ではありません。利用側の Gemfile に追加してください。
#   gem "faraday"

require "base64"
require "env/gateway"
require "faraday"

ENV["CHECKOUT_KEY"] = "replace-me"
ENV["CHECKOUT_PASSWORD"] = "replace-me-too"
ENV["CHECKOUT_ID"] = "public-client-id"
ENV["CHECKOUT_BASE_URL"] = "https://api.example.com"

Env::Gateway.configure do |config|
  config.service :checkout do
    owner :deal
    metadata runbook: "docs/runbooks/credential/checkout.md"

    credential :key,      env_key: "CHECKOUT_KEY"
    credential :password, env_key: "CHECKOUT_PASSWORD"
    credential :id,       env_key: "CHECKOUT_ID", secret: false
    credential :url,      env_key: "CHECKOUT_BASE_URL", secret: false
  end
end

set = Env::Gateway.service(:checkout)

# ログに出すなら値ではなく安全な表現を使う（password / key は出ない）。
puts set.inspect
puts Env::Gateway.status(:checkout).inspect

# Basic 認証に ID と PASSWORD、API キーは別ヘッダに渡す。
# URL と ID は secret: false なので表示されてもよい値だけを置くこと。
basic = Base64.strict_encode64("#{set.id.value}:#{set.password.value}")

_client = Faraday.new(url: set.url.value) do |conn|
  conn.headers["Authorization"] = "Basic #{basic}"
  conn.headers["X-API-Key"] = set.key.value
  conn.headers["Accept"] = "application/json"
  conn.adapter Faraday.default_adapter
end

# 利用側では必要に応じてリクエストする。
# _client.get("/v1/orders")

# 1 field だけ欲しい場合はショートカットも使える。
# api_key = Env::Gateway.service_value(:checkout, :key)

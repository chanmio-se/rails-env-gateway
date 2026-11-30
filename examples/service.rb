# frozen_string_literal: true

# 1サービスの URL / ID / PASSWORD / KEY をまとめて定義する例。
# 秘密値は ENV に置き、アプリからは service 名と field 名だけで参照します。

require "env/gateway"

ENV["CHECKOUT_KEY"] = "replace-me"
ENV["CHECKOUT_PASSWORD"] = "replace-me-too"
ENV["CHECKOUT_ID"] = "public-client-id"
ENV["CHECKOUT_BASE_URL"] = "https://api.example.com"

Env::Gateway.configure do |config|
  config.service :checkout do
    owner :payments
    metadata runbook: "docs/runbooks/credential/checkout.md"

    credential :key,      env_key: "CHECKOUT_KEY"
    credential :password, env_key: "CHECKOUT_PASSWORD"
    credential :id,       env_key: "CHECKOUT_ID", secret: false
    credential :url,      env_key: "CHECKOUT_BASE_URL", secret: false
  end
end

set = Env::Gateway.service(:checkout)
puts set.inspect      # => 秘密 field は [FILTERED]、secret: false の field は値が出る
puts set.safe_summary # => field ごとの fingerprint（非秘密 field は value も含む）

# 生の文字列を取得する方法は2つ。どちらも puts / ログには流さず、
# 利用側の設定に使うときだけ取得してください。
_api_key = set.key.value
_same_key = Env::Gateway.service_value(:checkout, :key) # 1 field だけ取るショートカット

# frozen_string_literal: true

# config/initializers/env/gateway.rb
#
# Rails を使う場合、Railtie がロガーと Rake タスクを自動で設定します。
# 設定は config/initializers から宣言的に行えます。

require "env/gateway/rails"

Env::Gateway.configure do |config|
  config.logger = Rails.logger

  config.register :stripe do
    env_key "STRIPE_API_KEY"
    owner :deal
    metadata service: "payments", runbook: "docs/runbooks/credential/stripe.md"
  end

  config.register :sendgrid do
    env_key "SENDGRID_API_KEY"
    owner :membership
  end

  config.service :checkout do
    owner :deal
    metadata runbook: "docs/runbooks/credential/checkout.md"

    credential :key,      env_key: "CHECKOUT_KEY"
    credential :password, env_key: "CHECKOUT_PASSWORD"
    credential :id,       env_key: "CHECKOUT_ID", secret: false
  end
end

# 利用側の例
#
# fetch_value は Credential を経由せず、生の文字列だけを返します。
# 設定先へ渡す以外には使わず、puts / ログには流さないでください。
# Stripe.api_key = Env::Gateway.fetch_value(:stripe)

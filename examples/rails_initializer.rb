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
end

# 利用側
# Stripe.api_key = Env::Gateway.fetch_value(:stripe)

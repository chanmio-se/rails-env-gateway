# frozen_string_literal: true

# 最もシンプルな導入例: ENV Provider。
# 秘密値は ENV["PAYMENTS_API_KEY"] に置き、アプリからは名前だけで参照します。

require "env_gateway"

ENV["PAYMENTS_API_KEY"] = "replace-me"

EnvGateway.configure do |config|
  config.register :payments do
    provider :env, key: "PAYMENTS_API_KEY"
    owner :payments_team
  end
end

credential = EnvGateway.fetch(:payments)
puts credential.safe_summary # => 秘密値を含まないハッシュ
puts credential.value        # => "replace-me"（明示的に要求した場合のみ）

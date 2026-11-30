# frozen_string_literal: true

# 最もシンプルな導入例: ENV からの取得。
# 秘密値は ENV["PAYMENTS_API_KEY"] に置き、アプリからは名前だけで参照します。

require "env/gateway"

ENV["PAYMENTS_API_KEY"] = "replace-me"

Env::Gateway.configure do |config|
  config.register :payments do
    env_key "PAYMENTS_API_KEY"
    owner :payments_team
  end
end

credential = Env::Gateway.fetch(:payments)
puts credential.safe_summary # => 秘密値を含まないハッシュ
puts credential.inspect      # => value=[FILTERED]（値は出ない）

# credential.value / Env::Gateway.fetch_value(:payments) は生の文字列を返します。
# ログや puts には流さず、利用側の設定に使うときだけ取得してください。

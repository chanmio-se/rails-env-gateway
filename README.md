# env-gateway

env-gateway は、アプリケーションの環境変数や Credential の取得を一元化し、設定値の取得元と利用側を分離するための Ruby Gem です。
Credential を名前付きで定義し、利用側は取得元（ENV / AWS Secrets Manager など）を意識せずに値を取得できます。
また、Credential ごとに Owner や用途などのメタデータを持たせることで、複数チームで開発するアプリケーションでも、設定の管理責任と利用目的を明確にできます。

## このGemの役割

- Credential を名前で登録し、利用側は取得元を知らずに `fetch` できます。
- Provider（取得元）を抽象化し、ENV / AWS Secrets Manager などを差し替えられます。
- owner / metadata を定義に持たせ、管理責任と用途をコードで明示できます。
- 秘密値を `to_s` / `inspect` / 例外メッセージ / status 出力に出しません。

キャッシュ、ローテーション、reload/subscribe、デプロイ反映はこの Gem の責務外です。必要に応じてデプロイメントや外部の仕組みで扱います。

## 対応バージョン

| 項目 | 対応 |
| --- | --- |
| Ruby | 3.1 以上 |
| Rails | 6.1 以上（必須依存ではありません。Railtie はオプトイン） |
| AWS SDK | `aws-sdk-secretsmanager` は AWS Provider を使う場合のみ必要（遅延ロード） |

ランタイム依存はありません。同期は `Mutex`、値からバージョンを導出する処理は `digest` を使います。

## Installation

```ruby
# Gemfile
gem "env-gateway"
```

AWS Secrets Manager を使う場合はアプリ側で SDK を追加します。

```ruby
gem "aws-sdk-secretsmanager"
```

## Configuration

```ruby
Env::Gateway.configure do |config|
  config.register :stripe do
    provider :aws_secrets_manager,
             secret_id: "prod/stripe",
             region: "ap-northeast-1"
    owner :deal
    metadata service: "payments", tier: "critical"
  end

  config.register :sendgrid do
    provider :env, key: "SENDGRID_API_KEY"
    owner :membership
  end

  config.logger = Rails.logger if defined?(Rails)
end
```

### 設定項目

| DSL | 意味 |
| --- | --- |
| `provider :name, **options` | 取得元。`env` / `aws_secrets_manager`（`aws` エイリアス）を内蔵 |
| `owner :team` | 管理責任チーム（必須） |
| `metadata **attrs` | 監査用の非秘密メタデータ |

`provider` のオプションには秘密値を書かないでください。

## Fetch

```ruby
credential = Env::Gateway.fetch(:stripe)
credential.value        # => "sk_live_..." （明示的に要求した時だけ生の値）
credential.version      # => Provider が返す version / ENV 値のハッシュ
credential.source       # => "aws-secrets-manager:prod/stripe"
credential.safe_summary # => 秘密値を含まない Hash
```

`Env::Gateway.fetch_value(:stripe)` は生の文字列を返すショートカットです。

`Credential#to_s` と `#inspect` は常に `[FILTERED]` を返します。

```ruby
puts credential         # [FILTERED]
puts credential.inspect # ... value=[FILTERED]
```

## Status

`Env::Gateway.status` は登録済み Credential の非秘密メタデータを返します。

```ruby
Env::Gateway.status(:stripe)
# => { name: :stripe, owner: :deal, provider: :aws_secrets_manager,
#      metadata_keys: ["service", "tier"] }
```

## Providers

### ENV

```ruby
config.register :sendgrid do
  provider :env, key: "SENDGRID_API_KEY"
  owner :membership
end
```

- `key` / `env_key` を省略すると `CREDENTIAL_NAME` を ENV キーとして使います。
- 値が未設定または空の場合は `MissingCredentialError` を返します。

### AWS Secrets Manager

```ruby
config.register :stripe do
  provider :aws_secrets_manager, secret_id: "prod/stripe", region: "ap-northeast-1"
  owner :deal
end
```

- `aws-sdk-secretsmanager` は遅延ロードです。`client:` を注入すればテストで AWS に接続しません。
- Provider 失敗は `ProviderError` としてラップし、元の例外メッセージは使いません（`error_class` のみ保持）。

## Security

設計上の対策と、RSpec で確認している範囲を示します。外部監査や形式的証明ではありません。

| 脅威 / 要件 | 対策 |
| --- | --- |
| 秘密値がログに出る | `Logging.log` は allow list のフィールドのみを記録 |
| 例外メッセージに秘密が混ざる | `Error` は許可された context のみをサニタイズして構築。SDK の元メッセージは使わない |
| `inspect` / `to_s` / status / Rake 出力で漏れる | `Credential` / `Response` は `[FILTERED]`。status/Rake はメタデータのみ |
| AWS への実接続がテストで発生する | `client:` 注入で fake client を使用。SDK は遅延ロード |

再現コマンド:

```sh
bundle exec rspec
bundle exec rubocop
bundle exec rake syntax gem_lint
bundle exec bundle-audit check --update
```

## Rails integration

Railtie が `Rails.logger` 統合と Rake タスク読み込みを行います。

```ruby
# config/initializers/env/gateway.rb
require "env/gateway/rails"

Env::Gateway.configure do |config|
  config.logger = Rails.logger
  # ...
end
```

Rake タスク:

```sh
bin/rails env/gateway:status
bin/rails env/gateway:fetch[stripe] # メタデータのみ表示
```

## Extension points

```ruby
class MyProvider < Env::Gateway::Provider::Base
  def fetch(credential_name:, **_options)
    Env::Gateway::Provider::Response.new(value: "...", source: "my-provider")
  end
end

Env::Gateway.configure do |config|
  config.register_provider(:my_provider, MyProvider)
  config.clock = -> { Time.current }
end
```

Provider は `#fetch(credential_name:, **_options)` を実装し、`Env::Gateway::Provider::Response` を返します。

## Development

```sh
bundle install
bundle exec rspec
bundle exec rake
bundle exec rubocop
bundle exec bundle-audit check --update
```

### ENV アクセス禁止 cop の導入

他プロジェクトに `ENV` 直接参照を禁止するカスタム cop を追加する場合、生成スクリプトを使えます。

```sh
ruby script/install_env_cop /path/to/target_project
ruby script/install_env_cop --namespace Project --allow "spec/**/*" /path/to/target_project
```

生成物と変更点:

- `lib/rubocop/cop/custom/environment_access_outside_config.rb`
- `spec/rubocop/cop/custom/environment_access_outside_config_spec.rb`
- `.rubocop.yml` に `require` と `Custom/EnvironmentAccessOutsideConfig` を追加（既存設定はなるべく保持）

既定の許可パスは `config/**/*`, `**/configuration.rb`, `**/config.rb` です。`--allow` で追加、`--force` で既存ファイルの上書き、`--namespace` で cop の名前空間を変更できます。

設計の詳細は [Architecture.md](Architecture.md) を参照してください。

## License

MIT

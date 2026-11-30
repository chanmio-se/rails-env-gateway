# env-gateway

環境変数と Credential の取得を一元化する Ruby Gem です。
Credential を名前付きで定義し、利用側は ENV を意識せず名前だけで値を取得できます。
Owner や用途などのメタデータを定義に持たせ、管理責任を明確にします。

## 特徴

- Credential を名前で登録し、`fetch` で取得
- ENV へのアクセスを gem 内に集約
- owner / metadata で管理責任と用途をコードに明示
- 秘密値を `to_s` / `inspect` / 例外メッセージ / status 出力に出さない

キャッシュ、ローテーション、reload/subscribe、デプロイ反映は対象外です。

## 対応バージョン

| 項目 | 対応 |
| --- | --- |
| Ruby | 3.1 以上 |
| Rails | 6.1 以上（任意。Railtie はオプトイン） |

ランタイム依存はありません。

## Installation

```ruby
# Gemfile
gem "env-gateway"
```

## Configuration

```ruby
Env::Gateway.configure do |config|
  config.register :stripe do
    env_key "STRIPE_API_KEY"
    owner :deal
    metadata service: "payments", tier: "critical",
             runbook: "docs/runbooks/credential/stripe.md"
  end

  config.logger = Rails.logger if defined?(Rails)
end
```

| DSL | 意味 |
| --- | --- |
| `env_key "KEY"` | 参照する ENV キー（必須。省略すると `ConfigurationError`） |
| `owner :team` | 管理責任チーム（必須） |
| `metadata **attrs` | 非秘密のメタデータ（runbook のパスなど） |
| `config.service :name` | 複数 field をまとめて定義（下記） |

`env_key` にはキー名だけを書き、秘密値は書かないでください。名前からの推測は行わないため、毎回明示します。

## Service（複数 Credential）

1 サービスに複数の値がある場合は `config.service` を使います。

```ruby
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
set.key.value            # 生の文字列
set.password.fingerprint # field ごとのローテーション確認
set.safe_summary         # fingerprint（secret: false の field は value も）
set.inspect              # 秘密 field は [FILTERED]

Env::Gateway.service_value(:checkout, :key) # 1 field の生の文字列
```

| DSL | 意味 |
| --- | --- |
| `credential :key, env_key: "KEY"` | field を追加（`env_key` 必須） |
| `credential :id, env_key: "ID", secret: false` | 非秘密として扱い、`to_s` / `inspect` / `safe_summary` に値を出す |

- field は既定で秘密です。`secret: false` は秘密が混ざらない値にだけ付けてください。
- 1 つでも未設定または空の field があれば `MissingCredentialError` です（部分成功はしません）。
- 各 field の `metadata[:service_name]` にサービス名が入ります。
- `CredentialSet#to_s` は常に `[FILTERED]` です。

Faraday の例は `examples/faraday.rb` を参照してください（Faraday は依存に含みません）。

## Fetch

```ruby
credential = Env::Gateway.fetch(:stripe)
credential.value        # => "sk_live_..."（明示的に要求した時だけ）
credential.fingerprint  # => SHA256 の先頭 16 文字
credential.source       # => "env:STRIPE_API_KEY"
credential.safe_summary # => 秘密値を含まない Hash
```

`Env::Gateway.fetch_value(:stripe)` は生の文字列だけを返すショートカットです（メタデータは捨てられます）。
生の値は `puts` やログに流さず、設定先へ渡すだけにしてください。確認には `safe_summary` / `inspect` を使います。

`Credential#to_s` は `[FILTERED]` を返します。`#inspect` は値を `[FILTERED]` にし、name / fingerprint / source / metadata_keys を出力します。

## Status

`Env::Gateway.status` は非秘密メタデータを返します。

```ruby
Env::Gateway.status(:stripe)
# => { name: :stripe, owner: :deal,
#      metadata_keys: ["runbook", "service", "tier"] }

# service は field 名も返す（値は返さない）
Env::Gateway.status(:checkout)
# => { name: :checkout, owner: :deal,
#      metadata_keys: ["runbook"], fields: [:key, :password, :id, :url] }
```

## 取得元

取得元は ENV のみです。

- 値が未設定または空なら `MissingCredentialError`。
- 想定外の失敗は `ProviderError` でラップします。元の例外メッセージは使わず、`error_class` のみ保持します。

## Security

設計上の対策と RSpec で確認している範囲です。外部監査や形式的証明ではありません。

| 脅威 | 対策 |
| --- | --- |
| ログに秘密値が出る | `Logging.log` は allow list のフィールドのみ記録 |
| 例外メッセージに秘密が混ざる | 許可された context のみサニタイズして構築。元メッセージは使わない |
| `inspect` / `to_s` / status / Rake で漏れる | 秘密 field は `[FILTERED]`。status / Rake はメタデータと field 名のみ |
| テストで外部サービスに接続する | 取得元は ENV のみ。テストでは ENV 値を書き換えて検証 |

```sh
bundle exec rspec
bundle exec rubocop
bundle exec rake syntax gem_lint
bundle exec bundle-audit check --update
```

## Rails integration

Railtie が `Rails.logger` 統合と Rake タスクの読み込みを行います。

```ruby
# config/initializers/env/gateway.rb
require "env/gateway/rails"

Env::Gateway.configure do |config|
  config.logger = Rails.logger
  # ...
end
```

```sh
bin/rails env/gateway:status
bin/rails env/gateway:fetch[stripe]      # メタデータのみ
bin/rails env/gateway:service[checkout]  # 秘密 field は fingerprint、secret: false は value
```

## Runbook

運用手順は `docs/runbooks/credential.md` に残し、変更のたびに更新します。

### 追加

1. `config/initializers/env/gateway.rb` に定義を追加。
2. デプロイ先の ENV に値を設定（秘密値は runbook に書かない）。
3. `bin/rails env/gateway:status` で登録を確認。
4. 管理表に名前・ENV キー・owner・追加日を追記してコミット。

`metadata[:runbook]` は `credential.metadata[:runbook]` で参照できます。`status` / Rake に出るのはキー名（`metadata_keys`）のみです。

### ローテーション

1. デプロイ先の ENV 値を差し替える。
2. `bin/rails runner 'puts Env::Gateway.fetch(:stripe).fingerprint'` で fingerprint の変化を確認（service は `Env::Gateway.service(:checkout).key.fingerprint`）。
3. 管理表に更新日と fingerprint の変更履歴を追記。

### 削除

1. 初期化ファイルから定義を削除。
2. デプロイ先の ENV キーを削除。
3. 管理表から行を削除し、削除日を残す。

管理表の例:

| name | env_key | owner | added | updated |
| --- | --- | --- | --- | --- |
| stripe | `STRIPE_API_KEY` | deal | 2026-11-30 | 2026-11-30 |
| checkout (key) | `CHECKOUT_KEY` | deal | 2026-11-30 | 2026-11-30 |

runbook や `docs/` には、ENV キー名・owner・fingerprint・日付などのメタデータだけを書き、秘密値は書かないでください。

## Development

```sh
bundle install
bundle exec rspec
bundle exec rake
bundle exec rubocop
bundle exec bundle-audit check --update
```

### ENV 直接参照を禁止する cop

他プロジェクトに、`ENV` の直接参照を禁止するカスタム cop を追加できます。

```sh
ruby script/install_env_cop /path/to/target_project
ruby script/install_env_cop --namespace Project --allow "spec/**/*" /path/to/target_project
```

生成・変更されるもの:

- `lib/rubocop/cop/custom/environment_access_outside_config.rb`
- `spec/rubocop/cop/custom/environment_access_outside_config_spec.rb`
- `.rubocop.yml`（`require` と `Custom/EnvironmentAccessOutsideConfig` を追加。既存設定は極力保持）

既定の許可パスは `config/**/*`, `**/configuration.rb`, `**/config.rb` です。`--allow` で追加、`--force` で上書き、`--namespace` で名前空間を変更できます。

設計の詳細は [Architecture.md](Architecture.md) を参照してください。

## License

MIT

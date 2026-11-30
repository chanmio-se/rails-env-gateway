# env-gateway

env-gateway は、アプリケーションの環境変数や Credential の取得を一元化し、設定値の取得元と利用側を分離するための Ruby Gem です。
Credential を名前付きで定義し、利用側は ENV を意識せずに名前だけで値を取得できます。
また、Credential ごとに Owner や用途などのメタデータを持たせることで、複数チームで開発するアプリケーションでも、設定の管理責任と利用目的を明確にできます。

## このGemの役割

- Credential を名前で登録し、利用側は取得元を知らずに `fetch` できます。
- ENV へのアクセスを gem 内の一箇所に閉じ込めます。
- owner / metadata を定義に持たせ、管理責任と用途をコードで明示できます。
- 秘密値を `to_s` / `inspect` / 例外メッセージ / status 出力に出しません。

キャッシュ、ローテーション、reload/subscribe、デプロイ反映はこの Gem の責務外です。必要に応じてデプロイメントや外部の仕組みで扱います。

## 対応バージョン

| 項目 | 対応 |
| --- | --- |
| Ruby | 3.1 以上 |
| Rails | 6.1 以上（必須依存ではありません。Railtie はオプトイン） |

ランタイム依存はありません。同期は `Mutex`、値からバージョンを導出する処理は `digest` を使います。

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

  config.register :sendgrid do
    env_key "SENDGRID_API_KEY"
    owner :membership
  end

  config.logger = Rails.logger if defined?(Rails)
end
```

### 設定項目

| DSL | 意味 |
| --- | --- |
| `env_key "KEY"` | 参照する ENV キー（必須。省略すると `ConfigurationError`） |
| `owner :team` | 管理責任チーム（必須） |
| `metadata **attrs` | 監査用の非秘密メタデータ。runbook のパスなどもここに置けます |
| `config.service :name` | 1サービスの複数 field をまとめて定義します（下記） |

`env_key` には ENV キー名だけを書き、秘密値そのものは書かないでください。名前からの推导は行わないので、毎回明示してください。

## Service（複数 Credential の一括管理）

URL / ID / PASSWORD / KEY のように、1つのサービスに複数の値がある場合は `config.service` を使います。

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
set.key.value            # 生の文字列（明示的に要求した時だけ）
set.password.fingerprint # field ごとのローテーション確認
set.safe_summary         # field ごとの fingerprint（secret: false の field は value も含む）
set.inspect              # 秘密 field の値は [FILTERED]

# 1 field だけ欲しい場合（CredentialSet を経由せず生の文字列だけを返す）
Env::Gateway.service_value(:checkout, :key)
```

| DSL | 意味 |
| --- | --- |
| `credential :key, env_key: "KEY"` | field を追加。`env_key` は必須（省略すると `ConfigurationError`） |
| `credential :id, env_key: "ID", secret: false` | 非秘密として扱い、`to_s` / `inspect` / `safe_summary` に値を出します |

- 既定ではすべての field が秘密として扱われます。`secret: false` はトークンや認証情報が絶対に混ざらない値にだけ付けてください
- field が1つでも未設定または空なら `MissingCredentialError` です（部分成功の set は作りません）
- 各 field の `metadata[:service_name]` にサービス名が入ります
- `CredentialSet#to_s` は常に `[FILTERED]` です（秘密 field を含むため）

Faraday に渡す例は `examples/faraday.rb` を参照してください。Faraday 自体は gem の依存ではありません。

## Fetch

```ruby
credential = Env::Gateway.fetch(:stripe)
credential.value        # => "sk_live_..." （明示的に要求した時だけ生の値）
credential.fingerprint  # => ENV 値から導出した SHA256 の先頭16文字
credential.source       # => "env:STRIPE_API_KEY"
credential.safe_summary # => 秘密値を含まない Hash
```

`Env::Gateway.fetch_value(:stripe)` は `Credential` を経由せず生の文字列だけを返すショートカットです（メタデータは捨てられます）。service の field なら `Env::Gateway.service(:checkout).key.value`、1 field だけなら `Env::Gateway.service_value(:checkout, :key)` で取得できます。どちらも生の文字列なので、`puts` やログに流さず設定先へ渡すだけにしてください。値を確認する場合は `safe_summary` / `inspect` を使います。

`Env::Gateway::Credential#to_s` は `[FILTERED]` を返します。`#inspect` は値を `[FILTERED]` にしたうえで、メタデータ（name / fingerprint / source / metadata_keys）を出力します。

```ruby
puts credential         # [FILTERED]
puts credential.inspect # ... value=[FILTERED]
```

## Status

`Env::Gateway.status` は登録済み Credential の非秘密メタデータを返します。

```ruby
Env::Gateway.status(:stripe)
# => { name: :stripe, owner: :deal,
#      metadata_keys: ["runbook", "service", "tier"] }

# service の場合は field 名も返ります（値は返しません）
Env::Gateway.status(:checkout)
# => { name: :checkout, owner: :deal,
#      metadata_keys: ["runbook"], fields: [:key, :password, :id, :url] }
```

## 取得元

### ENV

```ruby
config.register :sendgrid do
  env_key "SENDGRID_API_KEY"
  owner :membership
end
```

- `env_key` は必須です。省略すると `ConfigurationError` になります（名前からの自動推导はしません）。
- 値が未設定または空の場合は `MissingCredentialError` を返します。
- 想定外の失敗は `ProviderError` としてラップし、元の例外メッセージは使いません（`error_class` のみ保持）。

## Security

設計上の対策と、RSpec で確認している範囲を示します。外部監査や形式的証明ではありません。

| 脅威 / 要件 | 対策 |
| --- | --- |
| 秘密値がログに出る | `Logging.log` は allow list のフィールドのみを記録 |
| 例外メッセージに秘密が混ざる | `Error` は許可された context のみをサニタイズして構築。ENV 読み取り時の元メッセージは使わない（`error_class` のみ保持） |
| `inspect` / `to_s` / status / Rake 出力で漏れる | 秘密 field の値は `[FILTERED]`。`secret: false` を付けた field のみ表示。status/Rake はメタデータと field 名のみ |
| テストで外部サービスに接続する | 内蔵する取得元は ENV のみ。テストでは ENV 値を書き換えて検証します |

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
bin/rails env/gateway:fetch[stripe]      # メタデータのみ表示
bin/rails env/gateway:service[checkout]  # 秘密 field は fingerprint、secret: false は value
```

## Runbook

運用手順は `docs/runbooks/credential.md` のようなファイルに残し、変更のたびに同じファイルを更新します。以下は追加・更新・削除の runbook 例です。

### Credential を追加する

1. `config/initializers/env/gateway.rb` に定義を追加します。

   ```ruby
   config.register :stripe do
     env_key "STRIPE_API_KEY"
     owner :deal
     metadata service: "payments", runbook: "docs/runbooks/credential/stripe.md"
   end
   ```

2. デプロイ先の ENV に値を設定します。秘密値は runbook に書きません。
3. `bin/rails env/gateway:status` で登録を確認します。
4. `docs/runbooks/credential.md` の管理表に名前・ENV キー・owner・追加日を追記してコミットします。

`metadata` に `runbook` を入れておくと `credential.metadata[:runbook]` から参照できます。ただし `status` / Rake には値ではなくキー名（`metadata_keys`）しか表示されない点に注意してください。

### 値を更新する（ローテーション）

1. デプロイ先の ENV 値を差し替えます。
2. `bin/rails runner 'puts Env::Gateway.fetch(:stripe).fingerprint'` で fingerprint が変わったことを確認します。service の場合は `Env::Gateway.service(:checkout).key.fingerprint` のように field 単位で確認します。値そのものは出力しません。
3. `docs/runbooks/credential.md` に更新日と fingerprint の変更履歴を追記します。

### Credential を削除する

1. `config/initializers/env/gateway.rb` から定義を削除します。
2. デプロイ先の ENV キーを削除します。
3. `docs/runbooks/credential.md` の管理表から行を削除し、削除日を残します。

`docs/runbooks/credential.md` の管理表はたとえば次の形にします。

| name | env_key | owner | added | updated |
| --- | --- | --- | --- | --- |
| stripe | `STRIPE_API_KEY` | deal | 2026-11-30 | 2026-11-30 |
| checkout (key) | `CHECKOUT_KEY` | deal | 2026-11-30 | 2026-11-30 |

秘密値そのものは runbook や `docs/` に書かないでください。書くのは ENV キー名、owner、fingerprint、日付などのメタデータだけです。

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

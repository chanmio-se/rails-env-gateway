# Architecture

## 1. 目的とスコープ

Credential を設定値ではなく、名前付きで取得できる管理対象として扱うための最小限の Gateway を提供します。

### 目的

- 取得方法をアプリから隠蔽する（`Env::Gateway.fetch(:name)` だけを知ればよい）
- Provider を差し替え可能にする（ENV / AWS Secrets Manager / custom）
- owner / metadata によって管理責任と用途を明示する
- 秘密値をログ・例外・inspect 出力から排除する

### 非目的

- キャッシュ、TTL、stale fallback、prefetch
- Rotation / Adapter / Journal / Lock / Application verification
- Reload / subscribe / restart propagation
- 外部サービス API の発行・失効・検証
- 分散イベント配信・デプロイ制御

これらはデプロイメントや外部システムの責務です。

## 2. コンポーネント

```
Env::Gateway (Facade)
 ├─ Configuration
 │   ├─ Registry ................ Definition の登録・参照
 │   └─ Provider::Factory ....... :env / :aws_secrets_manager / custom
 └─ Manager (runtime)
     └─ Provider instances ...... credential ごとにキャッシュ
```

### Credential Registry / Definition

`Definition` は name / provider / provider_options / owner / metadata を持つ不変オブジェクトです。

- 登録時に Provider の存在と owner を検証します。
- `Definition#to_h` は provider options を含めません（秘密のヒントを出さないため）。

### Provider

共通インターフェース:

```ruby
fetch(credential_name:, **_options) -> Provider::Response
```

- `Response` は `value`, `version`, `source`, `fetched_at`, `metadata` を持ちます。
- `Response#inspect` は値を `[FILTERED]` にします。
- 失敗は `ProviderError` / `MissingCredentialError` として扱い、元の例外メッセージは再利用しません。

### Manager

- `fetch` は Provider から Credential を取得して `Credential` オブジェクトを返します。
- `fetch_value` は `Credential#value` を返します。
- `status` は非秘密メタデータのみを返します。

## 3. 秘密値の扱い

| 経路 | 対策 |
| --- | --- |
| ログ | `Logging.log` は allow list フィールドのみ使用 |
| 例外 | `Error` が許可された context のみをサニタイズしてメッセージを構築 |
| `inspect` / `to_s` | `Credential` / `Response` は `[FILTERED]` |
| Status / Rake | name / owner / provider / metadata_keys / source / version など非秘密情報のみ |

## 4. 拡張ポイント

- `config.register_provider(:name, klass_or_block)` で Provider を追加できます。
- Provider は `Env::Gateway::Provider::Base` を継承し、`#fetch` を実装します。
- AWS SDK は遅延ロードし、`client:` 注入でテスト時に外部接続を避けられます。

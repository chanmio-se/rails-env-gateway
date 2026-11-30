# Architecture

## 1. 目的とスコープ

Credential を設定値ではなく、名前付きで取得できる管理対象として扱うための最小限の Gateway を提供します。

### 目的

- ENV へのアクセスを gem 内の一箇所に閉じ込める（`Env::Gateway.fetch(:name)` だけを知ればよい）
- owner / metadata によって管理責任と用途を明示する
- 秘密値をログ・例外・inspect 出力から排除する

### 非目的

- キャッシュ、TTL、stale fallback、prefetch
- Rotation / Adapter / Journal / Lock / Application verification
- Reload / subscribe / restart propagation
- 取得元の差し替え（ENV 固定）
- 外部サービス API の発行・失効・検証
- 分散イベント配信・デプロイ制御

これらはデプロイメントや外部システムの責務です。

## 2. コンポーネント

```
Env::Gateway (Facade)
 ├─ Configuration
 │   └─ Registry ................ Definition / ServiceDefinition の登録・参照
 └─ Manager (runtime)
     ├─ ENV ..................... 値を読み Credential を組み立てる
     └─ CredentialSet ........... service の field をまとめる
```

### Credential Registry / Definition

`Definition` は name / env_key / owner / metadata を持つ不変オブジェクトです。

- 登録時に owner を検証します。
- `env_key` は必須です。名前からの自動推导は行わず、省略時は `ConfigurationError` です。
- `Definition#to_h` は env_key を含めません（ルーティング情報として扱うため）。

### Service Registry / ServiceDefinition

`ServiceDefinition` は name / owner / metadata / fields を持つ不変オブジェクトです。

- `ServiceField` は field 名、ENV キー、`secret` フラグを持ちます（既定は秘密）。
- `env_key` は field ごとに必須です。サービス名や field 名からの自動推导は行いません。
- 同じ field 名の重複登録は `ConfigurationError` です。
- `ServiceDefinition#to_h` は ENV キーを含めず、field 名だけを返します。

### ENV 値の読み取り

`Manager#fetch` が次の処理を一箇所で行います。

- `env_key` に対応する ENV 値を読み、空なら `MissingCredentialError` を返す。
- `fingerprint` は値から導出した SHA256 の先頭16文字、`source` は `env:<key>` とする。
- `metadata` は定義側の情報と `env_key` をマージする。service の field には `service_name` も加える。
- 想定外の例外は `ProviderError` としてラップし、元の例外メッセージは再利用しない。

### Manager

- `fetch` は `Credential` オブジェクトを返します。
- `fetch_value` は `Credential#value` を返します。
- `service` は各 field を読み、`CredentialSet` を返します。1つでも欠けたら失敗します。
- `service_value` は指定した field 1つだけの生の値を返します（`CredentialSet` は生成しません）。
- `status` は name / owner / metadata_keys を返します。service には加えて fields を返します。値は返しません。

## 3. 秘密値の扱い

| 経路 | 対策 |
| --- | --- |
| ログ | `Logging.log` は allow list フィールドのみ使用 |
| 例外 | `Error` が許可された context のみをサニタイズしてメッセージを構築 |
| `inspect` / `to_s` | 秘密値は `[FILTERED]`。`secret: false` の field のみ値を表示する |
| `CredentialSet` | `to_s` は常に `[FILTERED]`。`inspect` は秘密 field をマスクする |
| Status / Rake | name / owner / metadata_keys / fields / source / fingerprint など非秘密情報のみ |

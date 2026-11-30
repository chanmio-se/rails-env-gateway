# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [0.2.0] - 2026-11-30

### Added

- `DefinitionDSL#env_key` を追加しました。省略時は Credential 名を大文字にした ENV キーを使います。

### Changed

- `Manager` が ENV を直接読み、`Credential` を組み立てる構成に変更しました。
- `Credential#version` を `Credential#fingerprint` に改名しました（`safe_summary` / `inspect` / Rake の fetch 出力 / ログの allow list も同様）。値の SHA256 から導出した指紋であることを明示するための変更です。
- `status` と Rake の status 出力から `provider` フィールドを削除しました。

### Removed

- `aws_secrets_manager` / `aws` Provider と `aws-sdk-secretsmanager` の開発依存を削除しました。取得元は ENV 固定です。
- `Provider::Base` / `Provider::Response` / `Provider::Env` / `Provider::Factory`、`register_provider`、`provider` DSL、`Definition#provider_name` / `#provider_options`、`UnknownProviderError` を削除しました。

## [0.1.1] - 2026-11-30

### Changed

- Publish releases through the official `rubygems/release-gem` GitHub Action using RubyGems Trusted Publishing.



# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed

- Simplified the gem to a minimal credential Gateway. The public API is `configure`, `fetch`, `fetch_value`, `status`, and `logger`.
- `Definition`/DSL now focuses on `provider`, `owner`, and `metadata`.
- `status` returns minimal non-secret metadata (`name`, `owner`, `provider`, `metadata_keys`).

### Removed

- Cache subsystem (`Cache::Store`, `Cache::Coordinator`, TTL/fallback/prefetch/invalidation behavior).
- Rotation subsystem (`rotate`, `rotation_plan`, adapters, journals, locks, application verifiers, dual-key/manual rotation strategies).
- Reload/subscription subsystem (`subscribe`, reload modes, restart propagation, reload coordinator).
- Related public configuration and status fields for removed features.

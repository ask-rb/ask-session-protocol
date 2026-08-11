# Changelog

All notable changes to ask-session-protocol are documented here, following
the keep-a-changelog format.

## [Unreleased]

## [0.1.0] - 2026-08-11

### Added

- **Canonical event vocabulary (19 types)** — `session.created/ended`,
  `turn.started/completed/failed/aborted`, `model.streaming/thinking`,
  `tool.use/delta/result`, `approval.required/updated`,
  `plan.proposed/approved/rejected`, `todos.updated`, `file.changed`,
  `error`. Every event validates its envelope (`type`/`seq`/`payload`)
  and payload against the registry; unknown payload fields are allowed for
  forward compatibility.
- **Resolvable interactions** — `approval`, `plan`, and `user_input`
  kinds with `pending/approved/rejected/responded/expired` statuses,
  resolvable by id from any client (terminal, web console, bot).
- **Method surface (21 methods)** — handshake (`ping`, `initialize`),
  session lifecycle (`session/create|list|resume|subscribe|events|send|
  abort|close`), artifacts, interactions (`interaction/list|approve|reject|
  approve-all|reject-all|respond`), plan mode (`plan/approve|reject`), and
  `workspace/readState`; params and results validated against the registry.
- **Interop surface** — `interaction/requestPermission` and
  `interaction/requestUserInput` reverse requests, matching the external
  Codex/ZCode app-server standard.
- **Versioning** — `PROTOCOL_VERSION` (`1.0`, semver semantics: additive
  changes bump minor, breaking changes bump major) negotiated in
  `initialize`; `DELIVERY_KINDS` (`live`, `replay`,
  `web-remote-replayable`).
- **JSON Schema artifact** — `docs/ask-session-protocol.schema.json`
  (draft 2020-12) generated from the registries via `rake schema`, so
  non-Ruby clients can validate the contract without loading the gem.
- **Test suite** — 64 minitest tests covering event/interaction/method
  validation, round-trips, registry integrity, schema generation, and
  gemspec metadata.

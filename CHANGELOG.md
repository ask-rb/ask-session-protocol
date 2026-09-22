# Changelog

All notable changes to ask-session-protocol are documented here, following
the keep-a-changelog format.

## [Unreleased]

### Changed

- **`turn.failed` payload** — `turnId` is now optional: the host only
  knows a turn id once `turn.started` has fired, so a run that dies
  before the turn starts still validates against the registry (matching
  the host's emitter).

### Fixed

- **Payload key handling** — Symbol payload keys are normalized to the
  wire's String keys at the boundary (events and interactions), so
  in-process emitters no longer fail required-field checks or serialize
  ambiguous duplicate keys. Symbol/String collisions and non-String,
  non-Symbol keys raise `ArgumentError`.
- **`from_h` input checks** — `Events.from_h` and `Interactions.from_h`
  reject non-Hash input with `ArgumentError` before normalizing keys
  (previously `NoMethodError`).

### Added

- **`Events.filter_snapshot`** — consumes a replayed snapshot
  (`session/subscribe`'s `snapshot`, `session/events`' `events`):
  canonical entries rebuild as Events, host-internal or unknown entries
  are filtered out.

## [0.2.0] - 2026-08-12

### Added

- **`Client`** — NDJSON protocol client over the host's stdio or a unix
  socket: request/response correlation by id, notification queue, error
  handling, and connection-close semantics.
- **`Host`** — spawns `ask-app-server` as a subprocess (with a unique
  per-spawn socket by default) or attaches to a running host over its
  socket.

### Changed

- The client and host moved into this gem from the retired
  ask-session-client (never published): one place for the session
  protocol, matching the ask-acp/ask-mcp pattern of protocol gems
  carrying their implementations. The JSON Schema artifact remains the
  cross-language contract.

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
  app-server protocol standard.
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

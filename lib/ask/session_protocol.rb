# frozen_string_literal: true

module Ask
  # ask-session-protocol — the canonical wire contract between the ask
  # session host (ask-app-server) and every client: terminal TUI, web
  # console, bots, IDE integrations.
  #
  # This gem is a definition, not an implementation. It contains no runtime,
  # no transports, and no session logic. It is the single authoritative,
  # versioned artifact for what a session event looks like on the wire and
  # which methods a host exposes — so the host and every client evolve
  # independently against the same contract.
  module SessionProtocol
    # Wire protocol version, negotiated in the `initialize` handshake.
    # Semantic: bump the minor on additive changes (new events, new
    # methods), bump the major on breaking changes. Clients must tolerate
    # unknown event types and methods within the same major version.
    PROTOCOL_VERSION = "1.0"

    # How a subscriber receives events for a session.
    #
    #   live                — events are pushed as they happen; no replay
    #   replay              — the host replays the session's event log
    #                         from after_seq before pushing new events
    #   web-remote-replayable — replay semantics tuned for web/remote
    #                         clients (snapshot-friendly, resumable)
    DELIVERY_KINDS = %w[live replay web-remote-replayable].freeze
  end
end

require_relative "session_protocol/version"
require_relative "session_protocol/events"
require_relative "session_protocol/interactions"
require_relative "session_protocol/methods"
require_relative "session_protocol/schema"
require_relative "session_protocol/client"
require_relative "session_protocol/host"

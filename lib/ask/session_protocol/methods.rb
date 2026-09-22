# frozen_string_literal: true

module Ask
  module SessionProtocol
    # The RPC surface of the session protocol.
    #
    # Direction conventions (JSON-RPC 2.0 over the host's transport):
    #
    #   METHODS       — client → host requests (host responds with a result)
    #   NOTIFICATIONS — host → client notifications (no response expected):
    #                   session/event carries the canonical event envelope
    #   REQUESTS      — host → client reverse requests (client must respond):
    #                   interaction/requestPermission and
    #                   interaction/requestUserInput, defined for interop
    #                   with the external app-server protocol standard.
    #                   The canonical resolution path is the interaction/*
    #                   and plan/* METHODS against event-visible interactions.
    #
    # The registry below is the single source of truth for the method
    # surface; the JSON Schema artifact is generated from it, and hosts
    # and clients validate their implementations against it.
    module Methods
      # Host capabilities advertised in the `initialize` result. A client
      # may gate UI features on them.
      CAPABILITIES = %w[
        sessionManagement eventStreaming midExecutionInjection
        interactions planMode todos artifacts workspace fileEvents
      ].freeze

      # Error codes, JSON-RPC 2.0 reserved range plus session/interaction
      # application codes (matching the app-server protocol convention).
      ERROR_CODES = {
        parse_error: -32700,
        invalid_request: -32600,
        method_not_found: -32601,
        invalid_params: -32602,
        internal_error: -32603,
        session_not_found: -32004,
        session_already_exists: -32005,
        interaction_not_found: -32006,
        plan_not_found: -32007,
        workspace_error: -32008,
        not_implemented: -32009
      }.freeze

      # Client → host methods with their params and result shapes. Each
      # shape uses the same field-spec language as Events::TYPES.
      METHODS = {
        # ── Handshake ───────────────────────────────────────────────────
        "ping" => {
          description: "Liveness check.",
          params: {},
          result: {
            "status" => { type: :string, required: true },
            "version" => { type: :string, required: true, description: "Gem/host version." },
            "protocolVersion" => { type: :string, required: true, description: "Negotiated wire version." },
            "uptime" => { type: :integer, required: false, description: "Host uptime in seconds." },
            "sessions" => { type: :integer, required: false, description: "Live session count." }
          }
        },
        "initialize" => {
          description: "Handshake: negotiate protocol version and exchange capabilities.",
          params: {
            "client" => { type: :object, required: false, description: "{name, version} of the client." },
            "capabilities" => { type: :array, required: false, description: "Client capabilities (informational)." }
          },
          result: {
            "protocolVersion" => { type: :string, required: true },
            "capabilities" => { type: :array, required: true, description: "Host capabilities (see CAPABILITIES)." },
            "server" => { type: :object, required: true, description: "{name, version} of the host." }
          }
        },

        # ── Session lifecycle ────────────────────────────────────────────
        "session/create" => {
          description: "Create a session in a workspace.",
          params: {
            "workspace" => { type: :object, required: false, description: "{workspacePath} of the project." },
            "mode" => { type: :string, required: false, description: "Permission mode, e.g. on_request, full_access." },
            "model" => { type: :string, required: false, description: "Model identifier." },
            "tools" => { type: :array, required: false, description: "Tool names to enable." },
            "systemPrompt" => { type: :string, required: false, description: "System prompt override." }
          },
          result: {
            "session" => { type: :object, required: true, description: "{sessionId, model, createdAt}." }
          }
        },
        "session/list" => {
          description: "List sessions, most recent first.",
          params: {
            "limit" => { type: :integer, required: false, description: "Max sessions (default 20)." }
          },
          result: {
            "sessions" => { type: :array, required: true, description: "Session summaries." }
          }
        },
        "session/resume" => {
          description: "Resume/attach to an existing session.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "sessionId" => { type: :string, required: true },
            "running" => { type: :boolean, required: true, description: "A turn is in progress." },
            "idle" => { type: :boolean, required: true, description: "The session is ready for a prompt." },
            "createdAt" => { type: :string, required: true, description: "ISO 8601 creation time." }
          }
        },
        "session/subscribe" => {
          description: "Subscribe to a session's event stream with replay support.",
          params: {
            "sessionId" => { type: :string, required: true },
            "deliveryKind" => { type: :string, required: false, enum: DELIVERY_KINDS, description: "Default: replay." },
            "afterSeq" => { type: :integer, required: false, description: "Replay events after this seq." },
            "includeSnapshot" => { type: :boolean, required: false, description: "Include a state snapshot in the result." }
          },
          result: {
            "subscription" => { type: :object, required: true, description: "{sessionId, deliveryKind}." },
            "snapshot" => { type: :array, required: false, description: "Canonical event envelopes after afterSeq (host-internal events are filtered out), when includeSnapshot." }
          }
        },
        "session/events" => {
          description: "Poll events after a seq (for clients without a subscription).",
          params: {
            "sessionId" => { type: :string, required: true },
            "afterSeq" => { type: :integer, required: false, description: "Default 0." },
            "limit" => { type: :integer, required: false, description: "Max events to return." }
          },
          result: {
            "events" => { type: :array, required: true, description: "Canonical event envelopes." }
          }
        },
        "session/send" => {
          description: "Inject a message mid-run (barge-in) or prompt an idle session.",
          params: {
            "sessionId" => { type: :string, required: true },
            "content" => { type: :string, required: true, description: "The message text." },
            "expectedTurnId" => { type: :string, required: false, description: "Staleness guard: only steer this turn." }
          },
          result: {
            "accepted" => { type: :boolean, required: true },
            "status" => { type: :string, required: false, enum: %w[queued steered stale], description: "steered: injected now; queued: next turn; stale: turn mismatch." },
            "turnId" => { type: :string, required: false, description: "The turn the message applies to." }
          }
        },
        "session/abort" => {
          description: "Abort the running turn.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "aborted" => { type: :boolean, required: true },
            "sessionId" => { type: :string, required: true }
          }
        },
        "session/close" => {
          description: "Close the session and release its resources.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "closed" => { type: :boolean, required: true },
            "sessionId" => { type: :string, required: true }
          }
        },

        # ── Artifacts ────────────────────────────────────────────────────
        "session/artifacts" => {
          description: "List the session's tool artifacts.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "artifacts" => { type: :array, required: true, description: "Artifact summaries." }
          }
        },
        "session/artifact/get" => {
          description: "Fetch one artifact's content.",
          params: {
            "sessionId" => { type: :string, required: true },
            "artifactId" => { type: :string, required: true }
          },
          result: {
            "artifact" => { type: :object, required: true, description: "Artifact record with content or uri." }
          }
        },

        # ── Interactions (approval, user input) ──────────────────────────
        "interaction/list" => {
          description: "List pending interactions for a session.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "interactions" => { type: :array, required: true, description: "Pending interaction records." }
          }
        },
        "interaction/approve" => {
          description: "Approve a pending interaction by id (approval.required).",
          params: {
            "sessionId" => { type: :string, required: true },
            "interactionId" => { type: :string, required: true }
          },
          result: {
            "approved" => { type: :boolean, required: true },
            "interactionId" => { type: :string, required: true }
          }
        },
        "interaction/reject" => {
          description: "Reject a pending interaction by id (approval.required).",
          params: {
            "sessionId" => { type: :string, required: true },
            "interactionId" => { type: :string, required: true }
          },
          result: {
            "rejected" => { type: :boolean, required: true },
            "interactionId" => { type: :string, required: true }
          }
        },
        "interaction/approve-all" => {
          description: "Approve every pending approval interaction.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "approved" => { type: :integer, required: true, description: "Number approved." }
          }
        },
        "interaction/reject-all" => {
          description: "Reject every pending approval interaction.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "rejected" => { type: :integer, required: true, description: "Number rejected." }
          }
        },
        "interaction/respond" => {
          description: "Answer a user_input interaction by id (elicitation).",
          params: {
            "sessionId" => { type: :string, required: true },
            "interactionId" => { type: :string, required: true },
            "response" => { type: :string, required: true }
          },
          result: {
            "responded" => { type: :boolean, required: true },
            "interactionId" => { type: :string, required: true }
          }
        },

        # ── Plan mode ────────────────────────────────────────────────────
        "plan/approve" => {
          description: "Approve the pending plan proposal (plan.proposed).",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "approved" => { type: :boolean, required: true }
          }
        },
        "plan/reject" => {
          description: "Reject the pending plan proposal; the agent stays in plan mode.",
          params: {
            "sessionId" => { type: :string, required: true }
          },
          result: {
            "rejected" => { type: :boolean, required: true }
          }
        },

        # ── Workspace ────────────────────────────────────────────────────
        "workspace/readState" => {
          description: "Read the host's workspace state (path, git, mode).",
          params: {},
          result: {
            "workspace" => { type: :object, required: true, description: "{path, name, gitBranch, mode}." }
          }
        }
      }.freeze

      # Host → client notifications (fire-and-forget).
      NOTIFICATIONS = {
        "session/event" => {
          description: "A canonical session event envelope: {type, seq, payload}.",
          params: {
            "event" => { type: :object, required: true, description: "The canonical event envelope." }
          }
        }
      }.freeze

      # Host → client reverse requests (client must respond) — defined for
      # interop with the external app-server protocol standard. The
      # canonical resolution path is the interaction/* methods.
      REQUESTS = {
        "interaction/requestPermission" => {
          description: "Ask the client to resolve a tool approval (app-server interop).",
          params: {
            "requestId" => { type: :string, required: true },
            "toolName" => { type: :string, required: true },
            "input" => { type: :any, required: false },
            "riskLevel" => { type: :string, required: false, enum: %w[low medium high critical] },
            "reason" => { type: :string, required: false }
          },
          result: {
            "decision" => { type: :string, required: true, enum: %w[allow deny] }
          }
        },
        "interaction/requestUserInput" => {
          description: "Ask the client for free-form user input (app-server interop).",
          params: {
            "requestId" => { type: :string, required: true },
            "prompt" => { type: :string, required: true },
            "options" => { type: :array, required: false }
          },
          result: {
            "response" => { type: :string, required: true }
          }
        }
      }.freeze

      class << self
        # The client → host method names, in registry order.
        def method_names
          METHODS.keys
        end

        # Whether `name` is a canonical client → host method.
        def known?(name)
          METHODS.key?(name)
        end

        # Whether `name` is a host → client notification.
        def notification?(name)
          NOTIFICATIONS.key?(name)
        end

        # Whether `name` is a host → client reverse request.
        def request?(name)
          REQUESTS.key?(name)
        end

        # All method-like names across the three surfaces.
        def all_names
          METHODS.keys + NOTIFICATIONS.keys + REQUESTS.keys
        end

        # Validate a params hash against a method's params spec.
        # Raises ArgumentError on unknown methods, missing required fields,
        # or type/enum mismatches. Unknown extra fields are allowed.
        #
        # @param name [String] client → host method name
        # @param params [Hash]
        # @return [true] when valid
        def validate_params!(name, params)
          spec = METHODS[name]
          raise ArgumentError, "unknown session protocol method: #{name.inspect}" unless spec
          raise ArgumentError, "params for #{name} must be a Hash" unless params.is_a?(Hash)

          validate_shape!(name, spec[:params], params)
          true
        end

        # Validate a result hash against a method's result spec.
        #
        # @param name [String] client → host method name
        # @param result [Hash]
        # @return [true] when valid
        def validate_result!(name, result)
          spec = METHODS[name]
          raise ArgumentError, "unknown session protocol method: #{name.inspect}" unless spec
          raise ArgumentError, "result for #{name} must be a Hash" unless result.is_a?(Hash)

          validate_shape!(name, spec[:result], result)
          true
        end

        # @api private
        def validate_shape!(name, shape, value)
          shape.each do |field, field_spec|
            field_value = value[field]
            if field_spec[:required] && field_value.nil?
              raise ArgumentError, "method #{name} missing required field #{field.inspect}"
            end
            next if field_value.nil?

            Events.validate_field!(name, field, field_spec, field_value)
          end
        end
        private :validate_shape!
      end
    end
  end
end

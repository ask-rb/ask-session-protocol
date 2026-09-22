# frozen_string_literal: true

module Ask
  module SessionProtocol
    # The canonical session event vocabulary.
    #
    # Every event on the wire has the same envelope:
    #
    #   { "type" => "model.streaming", "seq" => 12, "payload" => { "delta" => "..." } }
    #
    # * type   — one of the canonical dot-names below (additive growth only;
    #            clients must tolerate unknown types within a major version)
    # * seq    — monotonically increasing per session; clients use it for
    #            ordering, dedup, and replay (ask "events after seq N")
    # * payload — the event body, string-keyed
    #
    # Events marked `interaction` (approval.required, plan.proposed) are
    # resolvable by id from ANY client through the interaction/* and
    # plan/* methods — a terminal, web console, or bot resolves the same
    # pending interaction, and the host tombstones delivery per subscriber.
    module Events
      # Payload field types accepted by the validator.
      FIELD_TYPES = %i[string integer number boolean object array any].freeze

      # The canonical event registry. Each entry describes the event and the
      # shape of its payload. This registry is the single source of truth
      # for the event vocabulary — the JSON Schema artifact is generated
      # from it, and hosts/clients validate against it.
      TYPES = {
        # ── Session lifecycle ────────────────────────────────────────────
        "session.created" => {
          description: "A session was created and is ready to receive prompts.",
          interaction: false,
          payload: {
            "sessionId" => { type: :string, required: true, description: "The session identifier." }
          }
        },
        "session.ended" => {
          description: "The session was closed and its resources released.",
          interaction: false,
          payload: {
            "sessionId" => { type: :string, required: true, description: "The session identifier." },
            "reason" => { type: :string, required: false, description: "Why the session ended: closed, aborted, error, ..." }
          }
        },

        # ── Turn lifecycle ───────────────────────────────────────────────
        "turn.started" => {
          description: "A turn (prompt → response → tool loop) began.",
          interaction: false,
          payload: {
            "turnId" => { type: :string, required: true, description: "Identifies the turn; correlates all of its events." }
          }
        },
        "turn.completed" => {
          description: "A turn finished successfully. The accumulated response text is in `response`.",
          interaction: false,
          payload: {
            "turnId" => { type: :string, required: true, description: "The turn identifier." },
            "response" => { type: :string, required: false, description: "Final assistant text for the turn." },
            "inputTokens" => { type: :integer, required: false, description: "LLM input tokens used in the turn." },
            "outputTokens" => { type: :integer, required: false, description: "LLM output tokens used in the turn." },
            "cost" => { type: :number, required: false, description: "Estimated cost of the turn in USD." }
          }
        },
        "turn.failed" => {
          description: "A turn failed; the session remains usable.",
          interaction: false,
          payload: {
            "turnId" => { type: :string, required: false, description: "The turn identifier, when the failure is attributed to a started turn." },
            "error" => { type: :string, required: true, description: "Human-readable failure reason." }
          }
        },
        "turn.aborted" => {
          description: "A turn was aborted by the user (session/abort) or the host.",
          interaction: false,
          payload: {
            "turnId" => { type: :string, required: true, description: "The turn identifier." }
          }
        },

        # ── Model output ─────────────────────────────────────────────────
        "model.streaming" => {
          description: "A delta of the assistant's response text.",
          interaction: false,
          payload: {
            "delta" => { type: :string, required: true, description: "The next chunk of text." }
          }
        },
        "model.thinking" => {
          description: "A delta of the model's reasoning/thinking text (rendered collapsibly).",
          interaction: false,
          payload: {
            "delta" => { type: :string, required: true, description: "The next chunk of thinking text." }
          }
        },

        # ── Tool execution ───────────────────────────────────────────────
        "tool.use" => {
          description: "The model requested a tool call; execution is about to start.",
          interaction: false,
          payload: {
            "id" => { type: :string, required: true, description: "Tool call identifier; correlates use/delta/result." },
            "name" => { type: :string, required: true, description: "Tool name, e.g. bash, write." },
            "args" => { type: :any, required: false, description: "Tool arguments (object or pre-serialized string)." }
          }
        },
        "tool.delta" => {
          description: "A partial result while a tool is executing.",
          interaction: false,
          payload: {
            "id" => { type: :string, required: true, description: "Tool call identifier." },
            "name" => { type: :string, required: true, description: "Tool name." },
            "partial" => { type: :string, required: true, description: "The next chunk of tool output." }
          }
        },
        "tool.result" => {
          description: "A tool finished executing.",
          interaction: false,
          payload: {
            "id" => { type: :string, required: true, description: "Tool call identifier." },
            "name" => { type: :string, required: true, description: "Tool name." },
            "output" => { type: :any, required: false, description: "Tool output (string or structured value)." },
            "isError" => { type: :boolean, required: false, description: "True when the tool failed." },
            "durationMs" => { type: :integer, required: false, description: "Execution duration in milliseconds." }
          }
        },

        # ── Interactions (resolvable by id from any client) ─────────────
        "approval.required" => {
          description: "A tool is queued for human approval. Resolve via interaction/approve or interaction/reject.",
          interaction: true,
          payload: {
            "id" => { type: :string, required: true, description: "Interaction id; used to resolve this request." },
            "toolName" => { type: :string, required: true, description: "The tool waiting for approval." },
            "args" => { type: :any, required: false, description: "Tool arguments under review." },
            "message" => { type: :string, required: false, description: "Reason the approval was requested." },
            "autoApprovable" => { type: :boolean, required: false, description: "True when a configured rule may auto-approve." }
          }
        },
        "approval.updated" => {
          description: "A pending approval was resolved.",
          interaction: false,
          payload: {
            "id" => { type: :string, required: true, description: "The interaction id from approval.required." },
            "status" => { type: :string, required: true, enum: %w[approved rejected], description: "How it was resolved." }
          }
        },
        "plan.proposed" => {
          description: "The agent proposed a plan (plan mode). Resolve via plan/approve or plan/reject.",
          interaction: true,
          payload: {
            "id" => { type: :string, required: true, description: "Interaction id; used to resolve this proposal." },
            "plan" => { type: :string, required: true, description: "The proposed plan text." }
          }
        },
        "plan.approved" => {
          description: "A proposed plan was approved and the agent may proceed.",
          interaction: false,
          payload: {
            "id" => { type: :string, required: false, description: "The interaction id from plan.proposed, when known." },
            "plan" => { type: :string, required: true, description: "The approved plan text." }
          }
        },
        "plan.rejected" => {
          description: "A proposed plan was rejected; the agent stays in plan mode.",
          interaction: false,
          payload: {
            "id" => { type: :string, required: false, description: "The interaction id from plan.proposed, when known." },
            "plan" => { type: :string, required: true, description: "The rejected plan text." }
          }
        },

        # ── Session state ────────────────────────────────────────────────
        "todos.updated" => {
          description: "The session's todo list changed. Payload carries the full list.",
          interaction: false,
          payload: {
            "todos" => { type: :array, required: true, description: "Full todo list: [{id, title, status}]." }
          }
        },
        "file.changed" => {
          description: "A file in the workspace changed (create/modify/delete).",
          interaction: false,
          payload: {
            "path" => { type: :string, required: true, description: "Workspace-relative file path." },
            "type" => { type: :string, required: true, enum: %w[created modified deleted], description: "Kind of change." },
            "patch" => { type: :string, required: false, description: "Unified diff text for created/modified files." }
          }
        },

        # ── Errors ───────────────────────────────────────────────────────
        "error" => {
          description: "A non-fatal error was emitted outside a turn (recoverable when flagged).",
          interaction: false,
          payload: {
            "error" => { type: :string, required: true, description: "Error message." },
            "recoverable" => { type: :boolean, required: false, description: "True when the host can continue." }
          }
        }
      }.freeze

      # ── Envelope ───────────────────────────────────────────────────────

      # An event on the wire. Immutable; validate on construction.
      Event = Data.define(:type, :seq, :payload) do
        # @param type [String] canonical event type (see Events::TYPES)
        # @param seq [Integer] monotonic per-session sequence number (> 0)
        # @param payload [Hash] string-keyed event body
        def initialize(type:, seq:, payload: {})
          unless Events.known?(type)
            raise ArgumentError, "unknown session event type: #{type.inspect}"
          end
          unless seq.is_a?(Integer) && seq.positive?
            raise ArgumentError, "event seq must be a positive integer, got: #{seq.inspect}"
          end
          raise ArgumentError, "event payload must be a Hash, got: #{payload.class}" unless payload.is_a?(Hash)

          super(type: type, seq: seq, payload: payload.freeze)
        end

        # Wire shape: { "type" => ..., "seq" => ..., "payload" => ... }
        def to_h
          { "type" => type, "seq" => seq, "payload" => payload }
        end
      end

      # Build and validate an event.
      #
      # @param type [String] canonical event type
      # @param seq [Integer] monotonic per-session sequence number
      # @param payload [Hash] event body; validated against the registry
      # @return [Event]
      def self.event(type:, seq:, payload: {})
        payload = normalize_payload_keys(payload, "event #{type} payload")
        validate_payload!(type, payload)
        Event.new(type: type, seq: seq, payload: payload)
      end

      # Rebuild an event from its wire shape, validating as it goes.
      #
      # @param hash [Hash] { "type" =>, "seq" =>, "payload" => }
      # @return [Event]
      def self.from_h(hash)
        raise ArgumentError, "event must be a Hash" unless hash.is_a?(Hash)

        hash = hash.transform_keys(&:to_s)
        raise ArgumentError, "event missing type" if hash["type"].nil?
        raise ArgumentError, "event missing seq" if hash["seq"].nil?

        payload = hash["payload"] || {}
        event(type: hash["type"], seq: hash["seq"], payload: payload)
      end

      # Rebuild the events of a replayed snapshot (the `snapshot` result of
      # session/subscribe, the `events` result of session/events).
      #
      # Snapshots carry canonical events only: the host filters its
      # internal detail out of the log before replaying. Entries that are
      # not canonical — host-internal rows from an older host, foreign
      # records, non-Hash junk — are dropped rather than raised, matching
      # the client rule that unknown types are tolerated within a major
      # protocol version. Entries whose type IS canonical must be
      # well-formed; a malformed canonical entry raises.
      #
      # @param entries [Array<Event, Hash>] the raw snapshot
      # @return [Array<Event>] canonical events, in order
      def self.filter_snapshot(entries)
        raise ArgumentError, "snapshot must be an Array, got: #{entries.class}" unless entries.is_a?(Array)

        entries.filter_map do |entry|
          case entry
          when Event then entry
          when Hash
            type = entry[:type] || entry["type"]
            from_h(entry) if known?(type)
          end
        end
      end

      # Whether `type` is a canonical event type.
      def self.known?(type)
        TYPES.key?(type)
      end

      # Whether an event type is a resolvable interaction.
      def self.interaction?(type)
        spec = TYPES[type]
        spec && spec[:interaction]
      end

      # The canonical event types, in registry order.
      def self.types
        TYPES.keys
      end

      # Validate a payload against the registry spec for `type`.
      # Raises ArgumentError on unknown types, missing required fields, or
      # type/enum mismatches. Unknown extra fields are allowed (forward
      # compatibility within a major protocol version).
      #
      # @param type [String] canonical event type
      # @param payload [Hash] event body
      # @return [true] when valid
      def self.validate_payload!(type, payload)
        spec = TYPES[type]
        raise ArgumentError, "unknown session event type: #{type.inspect}" unless spec
        raise ArgumentError, "payload for #{type} must be a Hash" unless payload.is_a?(Hash)

        payload = normalize_payload_keys(payload, "event #{type} payload")
        spec[:payload].each do |field, field_spec|
          value = payload[field]
          if field_spec[:required] && value.nil?
            raise ArgumentError, "event #{type} missing required payload field #{field.inspect}"
          end
          next if value.nil?

          validate_field!(type, field, field_spec, value)
        end
        true
      end

      # Normalize a payload's keys to the wire form (String). Ruby callers
      # build payloads with Symbol keys all the time; JSON would stringify
      # them on the way out anyway, so the contract accepts both at the
      # boundary and stores String keys. Keys that cannot round-trip — a
      # Symbol/String collision on the same name, or a key that is neither
      # — raise, because serializing those would silently drop or
      # duplicate data on the wire.
      #
      # @api private
      def self.normalize_payload_keys(payload, label)
        return payload unless payload.is_a?(Hash)
        return payload if payload.keys.all?(String)

        payload.each_with_object({}) do |(key, value), out|
          unless key.is_a?(String) || key.is_a?(Symbol)
            raise ArgumentError, "#{label} keys must be Strings or Symbols, got #{key.inspect}"
          end

          name = key.to_s
          if out.key?(name)
            raise ArgumentError, "#{label} has duplicate key #{name.inspect} after normalizing Symbols to Strings"
          end
          out[name] = value
        end
      end

      # Shared field validator, used by the events, interactions, and
      # methods registries. Public because sibling modules call it with an
      # explicit receiver.
      #
      # @api private
      def self.validate_field!(type, field, field_spec, value)
        kind = field_spec[:type]
        ok =
          case kind
          when :any then true
          when :string then value.is_a?(String)
          when :integer then value.is_a?(Integer)
          when :number then value.is_a?(Numeric)
          when :boolean then value == true || value == false
          when :object then value.is_a?(Hash)
          when :array then value.is_a?(Array)
          end
        unless ok
          raise ArgumentError, "event #{type} field #{field.inspect} must be a #{kind}, got #{value.class}"
        end

        if field_spec[:enum] && !field_spec[:enum].include?(value)
          raise ArgumentError,
                "event #{type} field #{field.inspect} must be one of #{field_spec[:enum].inspect}, got #{value.inspect}"
        end
      end
    end
  end
end

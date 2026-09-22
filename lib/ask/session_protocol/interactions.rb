# frozen_string_literal: true

module Ask
  module SessionProtocol
    # Resolvable interactions — the human-in-the-loop surface of the
    # protocol.
    #
    # An interaction is created by the host (emitted as an interaction
    # event: approval.required, plan.proposed) with a unique id. Any client
    # may resolve it by id through the interaction/* and plan/* methods;
    # the host routes the resolution to the session and tombstones delivery
    # so each subscriber sees it exactly once.
    #
    #   approval.required ──▶ interaction/approve | interaction/reject
    #   plan.proposed     ──▶ plan/approve        | plan/reject
    #   user input        ──▶ interaction/respond  (host → client request)
    module Interactions
      # The interaction kinds.
      KINDS = %w[approval plan user_input].freeze

      # Resolution statuses. A resolved interaction never returns to pending.
      STATUSES = %w[pending approved rejected responded expired].freeze

      # An interaction on the wire. Immutable.
      #
      #   { "id" => "act_123", "kind" => "approval",
      #     "status" => "pending", "payload" => { "toolName" => "bash", ... } }
      Interaction = Data.define(:id, :kind, :status, :payload) do
        def initialize(id:, kind:, status: "pending", payload: {})
          unless id.is_a?(String) && !id.empty?
            raise ArgumentError, "interaction id must be a non-empty String"
          end
          unless KINDS.include?(kind)
            raise ArgumentError, "unknown interaction kind: #{kind.inspect} (expected one of #{KINDS.inspect})"
          end
          unless STATUSES.include?(status)
            raise ArgumentError, "unknown interaction status: #{status.inspect} (expected one of #{STATUSES.inspect})"
          end
          raise ArgumentError, "interaction payload must be a Hash" unless payload.is_a?(Hash)

          super
        end

        def pending?
          status == "pending"
        end

        def resolved?
          status != "pending"
        end

        def to_h
          { "id" => id, "kind" => kind, "status" => status, "payload" => payload }
        end
      end

      # ── Kind payload shapes ────────────────────────────────────────────

      # Payload shape for kind "approval" (from the approval.required event).
      APPROVAL_PAYLOAD = {
        "toolName" => { type: :string, required: true },
        "args" => { type: :any, required: false },
        "message" => { type: :string, required: false },
        "autoApprovable" => { type: :boolean, required: false }
      }.freeze

      # Payload shape for kind "plan" (from the plan.proposed event).
      PLAN_PAYLOAD = {
        "plan" => { type: :string, required: true }
      }.freeze

      # Payload shape for kind "user_input" (host → client request asking
      # the human for input; resolve via interaction/respond).
      USER_INPUT_PAYLOAD = {
        "prompt" => { type: :string, required: true, description: "What the agent is asking the human." },
        "options" => { type: :array, required: false, description: "Suggested answers, when the host offers any." }
      }.freeze

      # Payload spec per kind. The single source of truth for interaction
      # payload validation and schema generation.
      PAYLOADS = {
        "approval" => APPROVAL_PAYLOAD,
        "plan" => PLAN_PAYLOAD,
        "user_input" => USER_INPUT_PAYLOAD
      }.freeze

      # Build an interaction, validating the payload against its kind.
      #
      # @param id [String] unique interaction id
      # @param kind [String] one of KINDS
      # @param status [String] one of STATUSES
      # @param payload [Hash] kind-specific body
      # @return [Interaction]
      def self.interaction(id:, kind:, status: "pending", payload: {})
        payload = Events.normalize_payload_keys(payload, "interaction #{kind} payload")
        validate_payload!(kind, payload)
        Interaction.new(id: id, kind: kind, status: status, payload: payload)
      end

      # Rebuild an interaction from its wire shape.
      #
      # @param hash [Hash] { "id" =>, "kind" =>, "status" =>, "payload" => }
      # @return [Interaction]
      def self.from_h(hash)
        raise ArgumentError, "interaction must be a Hash" unless hash.is_a?(Hash)

        hash = hash.transform_keys(&:to_s)
        interaction(
          id: hash["id"],
          kind: hash["kind"],
          status: hash["status"] || "pending",
          payload: hash["payload"] || {}
        )
      end

      # Validate a payload against its kind spec. Unknown extra fields are
      # allowed (forward compatibility).
      #
      # @param kind [String] one of KINDS
      # @param payload [Hash]
      # @return [true] when valid
      def self.validate_payload!(kind, payload)
        spec = PAYLOADS[kind]
        raise ArgumentError, "unknown interaction kind: #{kind.inspect}" unless spec
        raise ArgumentError, "payload for #{kind} must be a Hash" unless payload.is_a?(Hash)

        payload = Events.normalize_payload_keys(payload, "interaction #{kind} payload")
        spec.each do |field, field_spec|
          value = payload[field]
          if field_spec[:required] && value.nil?
            raise ArgumentError, "interaction #{kind} missing required payload field #{field.inspect}"
          end
          next if value.nil?

          Events.validate_field!(kind, field, field_spec, value)
        end
        true
      end
    end
  end
end

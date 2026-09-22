# frozen_string_literal: true

require_relative "test_helper"

class InteractionsTest < Minitest::Test
  def test_kinds_and_statuses
    assert_equal %w[approval plan user_input], Ask::SessionProtocol::Interactions::KINDS
    assert_includes Ask::SessionProtocol::Interactions::STATUSES, "pending"
    assert_includes Ask::SessionProtocol::Interactions::STATUSES, "approved"
  end

  def test_builds_approval_interaction
    interaction = Ask::SessionProtocol::Interactions.interaction(
      id: "act_1",
      kind: "approval",
      payload: { "toolName" => "bash", "args" => { "command" => "rm -rf /" }, "message" => "danger" }
    )

    assert_instance_of Ask::SessionProtocol::Interactions::Interaction, interaction
    assert_equal "act_1", interaction.id
    assert_equal "approval", interaction.kind
    assert_equal "pending", interaction.status
    assert interaction.pending?
    refute interaction.resolved?
  end

  def test_builds_plan_interaction
    interaction = Ask::SessionProtocol::Interactions.interaction(
      id: "act_2",
      kind: "plan",
      payload: { "plan" => "Step 1, Step 2" }
    )
    assert_equal "plan", interaction.kind
    assert_equal "Step 1, Step 2", interaction.payload["plan"]
  end

  def test_builds_user_input_interaction
    interaction = Ask::SessionProtocol::Interactions.interaction(
      id: "act_3",
      kind: "user_input",
      payload: { "prompt" => "Pick a branch", "options" => %w[main dev] }
    )
    assert_equal %w[main dev], interaction.payload["options"]
  end

  def test_requires_non_empty_id
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(id: "", kind: "approval", payload: { "toolName" => "bash" })
    end
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(id: nil, kind: "approval", payload: { "toolName" => "bash" })
    end
  end

  def test_rejects_unknown_kind
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(id: "a", kind: "telepathy", payload: {})
    end
  end

  def test_rejects_unknown_status
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(id: "a", kind: "approval", status: "maybe", payload: { "toolName" => "bash" })
    end
  end

  def test_validates_payload_per_kind
    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(id: "a", kind: "approval", payload: {})
    end
    assert_match(/missing required payload field/, error.message)

    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(id: "a", kind: "plan", payload: { "plan" => 42 })
    end
  end

  def test_to_h_round_trip
    interaction = Ask::SessionProtocol::Interactions.interaction(
      id: "act_1",
      kind: "approval",
      status: "approved",
      payload: { "toolName" => "bash" }
    )

    assert_equal(
      { "id" => "act_1", "kind" => "approval", "status" => "approved", "payload" => { "toolName" => "bash" } },
      interaction.to_h
    )
    assert_equal interaction, Ask::SessionProtocol::Interactions.from_h(interaction.to_h)
  end

  def test_from_h_defaults_status_to_pending
    rebuilt = Ask::SessionProtocol::Interactions.from_h(
      { "id" => "x", "kind" => "approval", "payload" => { "toolName" => "write" } }
    )
    assert rebuilt.pending?
  end

  def test_from_h_validates
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.from_h({ "id" => "x", "kind" => "approval", "payload" => {} })
    end
  end

  def test_extra_payload_fields_are_allowed
    interaction = Ask::SessionProtocol::Interactions.interaction(
      id: "a",
      kind: "approval",
      payload: { "toolName" => "bash", "future" => true }
    )
    assert_equal true, interaction.payload["future"]
  end

  def test_every_kind_has_payload_spec
    Ask::SessionProtocol::Interactions::PAYLOADS.each do |kind, spec|
      assert_kind_of Hash, spec, "#{kind} payload spec must be a Hash"
      assert_includes Ask::SessionProtocol::Interactions::KINDS, kind
    end
  end

  def test_symbol_payload_keys_normalize_to_the_wire_form
    interaction = Ask::SessionProtocol::Interactions.interaction(
      id: "act_1", kind: "approval", payload: { toolName: "bash", autoApprovable: false }
    )

    assert_equal({ "toolName" => "bash", "autoApprovable" => false }, interaction.payload)
    assert interaction.payload.keys.all?(String)
  end

  def test_symbol_and_string_payload_key_collision_is_rejected
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Interactions.interaction(
        id: "act_1", kind: "approval", payload: { "toolName" => "bash", toolName: "write" }
      )
    end
  end

  def test_from_h_rejects_non_hash_before_normalizing_keys
    error = assert_raises(ArgumentError) { Ask::SessionProtocol::Interactions.from_h(nil) }
    assert_match(/interaction must be a Hash/, error.message)
  end
end

# frozen_string_literal: true

require_relative "test_helper"

class EventsTest < Minitest::Test
  def test_canonical_vocabulary_is_populated
    assert_operator Ask::SessionProtocol::Events::TYPES.size, :>=, 15
  end

  def test_every_event_has_description_and_payload_spec
    Ask::SessionProtocol::Events::TYPES.each do |type, spec|
      refute_nil spec[:description], "#{type} missing description"
      assert_kind_of Hash, spec[:payload], "#{type} payload spec must be a Hash"
      assert spec[:payload].is_a?(Hash), "#{type} payload spec must be a Hash"
    end
  end

  def test_payload_field_specs_are_well_formed
    Ask::SessionProtocol::Events::TYPES.each do |type, spec|
      spec[:payload].each do |field, field_spec|
        assert_includes %i[string integer number boolean object array any],
                        field_spec[:type],
                        "#{type}.#{field} has invalid type #{field_spec[:type].inspect}"
        assert_includes [true, false, nil], field_spec[:required],
                        "#{type}.#{field} required must be boolean or nil"
        assert_includes [true, false, nil], field_spec[:interaction],
                        "#{type} interaction flag must be boolean or nil" if field_spec.key?(:interaction)
      end
    end
  end

  def test_event_factory_builds_valid_event
    event = Ask::SessionProtocol::Events.event(
      type: "model.streaming",
      seq: 1,
      payload: { "delta" => "hello" }
    )

    assert_instance_of Ask::SessionProtocol::Events::Event, event
    assert_equal "model.streaming", event.type
    assert_equal 1, event.seq
    assert_equal({ "delta" => "hello" }, event.payload)
  end

  def test_event_factory_validates_payload
    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(
        type: "model.streaming",
        seq: 1,
        payload: { "wrong" => "field" }
      )
    end
    assert_match(/missing required payload field/, error.message)
  end

  def test_event_rejects_unknown_type
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(type: "not.real", seq: 1)
    end
  end

  def test_event_rejects_non_positive_seq
    assert_raises(ArgumentError) { Ask::SessionProtocol::Events.event(type: "error", seq: 0) }
    assert_raises(ArgumentError) { Ask::SessionProtocol::Events.event(type: "error", seq: -1) }
    assert_raises(ArgumentError) { Ask::SessionProtocol::Events.event(type: "error", seq: "1") }
  end

  def test_event_rejects_non_hash_payload
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(type: "error", seq: 1, payload: "nope")
    end
  end

  def test_event_to_h_round_trip
    event = Ask::SessionProtocol::Events.event(
      type: "tool.use",
      seq: 5,
      payload: { "id" => "call_1", "name" => "bash", "args" => { "command" => "ls" } }
    )

    assert_equal(
      { "type" => "tool.use", "seq" => 5, "payload" => { "id" => "call_1", "name" => "bash", "args" => { "command" => "ls" } } },
      event.to_h
    )
    assert_equal event, Ask::SessionProtocol::Events.from_h(event.to_h)
  end

  def test_from_h_validates_and_normalizes
    rebuilt = Ask::SessionProtocol::Events.from_h(
      { type: "todos.updated", seq: 3, payload: { "todos" => [{ "id" => "todo_1", "title" => "x", "status" => "pending" }] } }
    )
    assert_equal "todos.updated", rebuilt.type
    assert_equal 3, rebuilt.seq

    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.from_h({ "type" => "error", "seq" => 1, "payload" => { "oops" => true } })
    end
  end

  def test_from_h_missing_fields_raises
    assert_raises(ArgumentError) { Ask::SessionProtocol::Events.from_h({ "type" => "error" }) }
    assert_raises(ArgumentError) { Ask::SessionProtocol::Events.from_h({ "seq" => 1 }) }
  end

  def test_known_and_interaction_predicates
    assert Ask::SessionProtocol::Events.known?("turn.started")
    refute Ask::SessionProtocol::Events.known?("bogus.event")

    assert Ask::SessionProtocol::Events.interaction?("approval.required")
    assert Ask::SessionProtocol::Events.interaction?("plan.proposed")
    refute Ask::SessionProtocol::Events.interaction?("model.streaming")
    refute Ask::SessionProtocol::Events.interaction?("nope")
  end

  def test_enum_validation
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(
        type: "approval.updated",
        seq: 1,
        payload: { "id" => "a1", "status" => "maybe" }
      )
    end

    event = Ask::SessionProtocol::Events.event(
      type: "approval.updated",
      seq: 1,
      payload: { "id" => "a1", "status" => "approved" }
    )
    assert_equal "approved", event.payload["status"]
  end

  def test_type_validation
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(
        type: "turn.completed",
        seq: 1,
        payload: { "turnId" => "t1", "inputTokens" => "many" }
      )
    end
  end

  def test_extra_payload_fields_are_allowed
    event = Ask::SessionProtocol::Events.event(
      type: "error",
      seq: 1,
      payload: { "error" => "boom", "futureField" => "forward compat" }
    )
    assert_equal "forward compat", event.payload["futureField"]
  end

  def test_event_is_immutable
    event = Ask::SessionProtocol::Events.event(type: "error", seq: 1, payload: { "error" => "x" })
    assert_raises(NoMethodError) { event.type = "nope" }
    assert_raises(FrozenError) { event.payload["error"] = "mutated" }
  end

  # ── Lifecycle vocabulary (matches the host's emissions) ───────────────

  def test_lifecycle_vocabulary_is_session_created_and_ended
    assert_equal %w[session.created session.ended],
                 Ask::SessionProtocol::Events.types.grep(/\Asession\./)
  end

  def test_turn_lifecycle_vocabulary_is_the_four_turn_events
    assert_equal %w[turn.started turn.completed turn.failed turn.aborted],
                 Ask::SessionProtocol::Events.types.grep(/\Aturn\./)
  end

  def test_session_created_payload_matches_host_emission
    event = Ask::SessionProtocol::Events.event(
      type: "session.created", seq: 1, payload: { "sessionId" => "s_1" }
    )

    assert_equal({ "sessionId" => "s_1" }, event.payload)
    refute Ask::SessionProtocol::Events.interaction?("session.created")
  end

  def test_session_ended_carries_the_host_reason_and_allows_omitting_it
    ended = Ask::SessionProtocol::Events.event(
      type: "session.ended", seq: 2, payload: { "sessionId" => "s_1", "reason" => "closed" }
    )
    assert_equal "closed", ended.payload["reason"]

    bare = Ask::SessionProtocol::Events.event(type: "session.ended", seq: 3, payload: { "sessionId" => "s_1" })
    assert_nil bare.payload["reason"]
  end

  # ── turn.failed ───────────────────────────────────────────────────────

  def test_turn_failed_requires_error_but_tolerates_a_missing_turn_id
    # The host only knows a turn id once turn.started has fired; a run
    # that dies before the turn starts still surfaces as turn.failed.
    unattributed = Ask::SessionProtocol::Events.event(
      type: "turn.failed", seq: 1, payload: { "error" => "connection dropped mid-stream" }
    )
    assert_nil unattributed.payload["turnId"]

    attributed = Ask::SessionProtocol::Events.event(
      type: "turn.failed", seq: 2, payload: { "turnId" => "t_1", "error" => "Max turns exceeded (50)" }
    )
    assert_equal "t_1", attributed.payload["turnId"]

    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(type: "turn.failed", seq: 3, payload: { "turnId" => "t_1" })
    end
    assert_match(/missing required payload field "error"/, error.message)
  end

  # ── Symbol / String payload keys ──────────────────────────────────────

  def test_symbol_payload_keys_normalize_to_the_wire_form
    event = Ask::SessionProtocol::Events.event(
      type: "turn.failed", seq: 1, payload: { turnId: "t_1", error: "boom" }
    )

    assert_equal({ "turnId" => "t_1", "error" => "boom" }, event.payload)
    assert event.payload.keys.all?(String)
    assert_equal event, Ask::SessionProtocol::Events.from_h(event.to_h)
  end

  def test_symbol_payload_keys_satisfy_required_fields
    event = Ask::SessionProtocol::Events.event(type: "model.streaming", seq: 1, payload: { delta: "hi" })
    assert_equal "hi", event.payload["delta"]
  end

  def test_symbol_and_string_payload_key_collision_is_rejected
    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(type: "error", seq: 1, payload: { "error" => "a", error: "b" })
    end
    assert_match(/duplicate key "error"/, error.message)
  end

  def test_non_string_symbol_payload_keys_are_rejected
    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.event(type: "model.streaming", seq: 1, payload: { 1 => "x" })
    end
    assert_match(/keys must be Strings or Symbols/, error.message)
  end

  def test_from_h_rejects_non_hash_before_normalizing_keys
    error = assert_raises(ArgumentError) { Ask::SessionProtocol::Events.from_h(nil) }
    assert_match(/event must be a Hash/, error.message)
  end

  def test_from_h_normalizes_symbol_payload_keys
    rebuilt = Ask::SessionProtocol::Events.from_h(
      { type: "turn.failed", seq: 1, payload: { error: "boom" } }
    )
    assert_equal({ "error" => "boom" }, rebuilt.payload)
  end

  # ── Snapshot filtering ────────────────────────────────────────────────

  def test_filter_snapshot_keeps_canonical_events_and_drops_internal_ones
    entries = [
      { "type" => "session.created", "seq" => 1, "payload" => { "sessionId" => "s_1" } },
      { "type" => "agent.reflection", "seq" => 2, "payload" => { "note" => "host-internal" } },
      "not-an-event",
      { "type" => "session.ended", "seq" => 3, "payload" => { "sessionId" => "s_1", "reason" => "closed" } }
    ]

    events = Ask::SessionProtocol::Events.filter_snapshot(entries)
    assert_equal %w[session.created session.ended], events.map(&:type)
    assert events.all? { |entry| entry.is_a?(Ask::SessionProtocol::Events::Event) }
  end

  def test_filter_snapshot_passes_through_event_objects
    event = Ask::SessionProtocol::Events.event(type: "turn.started", seq: 1, payload: { "turnId" => "t_1" })
    assert_equal [event], Ask::SessionProtocol::Events.filter_snapshot([event])
  end

  def test_filter_snapshot_rejects_malformed_canonical_entries
    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Events.filter_snapshot(
        [{ "type" => "turn.started", "seq" => "x", "payload" => { "turnId" => "t_1" } }]
      )
    end
    assert_match(/seq must be a positive integer/, error.message)
  end

  def test_filter_snapshot_requires_an_array
    error = assert_raises(ArgumentError) { Ask::SessionProtocol::Events.filter_snapshot({}) }
    assert_match(/snapshot must be an Array/, error.message)
  end
end

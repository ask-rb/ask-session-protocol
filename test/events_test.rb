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
end

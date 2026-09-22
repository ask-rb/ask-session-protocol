# frozen_string_literal: true

require_relative "test_helper"

class SchemaTest < Minitest::Test
  def setup
    @schema = Ask::SessionProtocol::Schema.build
  end

  def test_schema_is_valid_json_serializable
    assert JSON.generate(@schema) # raises if not serializable
  end

  def test_schema_declares_draft_2020_12
    assert_equal "https://json-schema.org/draft/2020-12/schema", @schema["$schema"]
  end

  def test_schema_announces_protocol_version
    assert_equal Ask::SessionProtocol::PROTOCOL_VERSION, @schema["protocolVersion"]
  end

  def test_schema_covers_every_event
    assert_equal Ask::SessionProtocol::Events::TYPES.keys.sort,
                 @schema["$defs"]["event"].keys.sort
  end

  def test_event_schema_has_envelope_and_const_type
    event_def = @schema["$defs"]["event"]["model.streaming"]
    assert_equal "object", event_def["type"]
    assert_equal "model.streaming", event_def["properties"]["type"]["const"]
    assert_equal %w[type seq payload], event_def["required"]
    assert_includes event_def["properties"]["payload"]["properties"].keys, "delta"
    assert_includes event_def["properties"]["payload"]["required"], "delta"
  end

  def test_interaction_events_are_marked
    event_def = @schema["$defs"]["event"]["approval.required"]
    assert_equal true, event_def["x-interaction"]
    refute @schema["$defs"]["event"]["model.streaming"].key?("x-interaction")
  end

  def test_turn_failed_payload_requires_only_error
    payload = @schema["$defs"]["event"]["turn.failed"]["properties"]["payload"]

    assert_equal ["error"], payload["required"]
    assert_includes payload["properties"].keys, "turnId"
  end

  def test_schema_covers_every_interaction_kind
    assert_equal Ask::SessionProtocol::Interactions::PAYLOADS.keys.sort,
                 @schema["$defs"]["interaction"].keys.sort
  end

  def test_schema_covers_every_method
    assert_equal Ask::SessionProtocol::Methods::METHODS.keys.sort,
                 @schema["$defs"]["method"].keys.sort
  end

  def test_method_schema_has_params
    method_def = @schema["$defs"]["method"]["session/send"]
    assert_equal "session/send", method_def["properties"]["method"]["const"]
    params = method_def["properties"]["params"]
    assert_includes params["properties"].keys, "content"
    assert_includes params["required"], "sessionId"
    assert_includes params["required"], "content"
  end

  def test_enum_fields_are_serialized
    event_def = @schema["$defs"]["event"]["approval.updated"]
    status = event_def["properties"]["payload"]["properties"]["status"]
    assert_equal %w[approved rejected], status["enum"]
  end

  def test_regenerated_artifact_matches_builder
    require "tmpdir"

    Dir.mktmpdir("ask-session-protocol-schema") do |dir|
      schema_path = File.join(dir, "ask-session-protocol.schema.json")
      File.write(schema_path, JSON.pretty_generate(@schema) + "\n")

      assert_equal JSON.parse(File.read(schema_path)), @schema
    end
  end
end

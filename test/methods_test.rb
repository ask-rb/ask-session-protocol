# frozen_string_literal: true

require_relative "test_helper"

class MethodsTest < Minitest::Test
  def test_method_surface_is_populated
    assert_operator Ask::SessionProtocol::Methods::METHODS.size, :>=, 15
  end

  def test_core_lifecycle_methods_present
    %w[
      ping initialize
      session/create session/list session/resume session/subscribe
      session/events session/send session/abort session/close
      interaction/list interaction/approve interaction/reject
      interaction/approve-all interaction/reject-all interaction/respond
      plan/approve plan/reject workspace/readState
    ].each do |method|
      assert Ask::SessionProtocol::Methods.known?(method), "missing method #{method}"
    end
  end

  def test_every_method_has_params_and_result_specs
    Ask::SessionProtocol::Methods::METHODS.each do |name, spec|
      refute_nil spec[:description], "#{name} missing description"
      assert_kind_of Hash, spec[:params], "#{name} params spec must be a Hash"
      assert_kind_of Hash, spec[:result], "#{name} result spec must be a Hash"
    end
  end

  def test_validate_params_accepts_valid
    assert Ask::SessionProtocol::Methods.validate_params!("session/send", { "sessionId" => "s1", "content" => "hi" })
  end

  def test_validate_params_rejects_missing_required
    error = assert_raises(ArgumentError) do
      Ask::SessionProtocol::Methods.validate_params!("session/send", { "sessionId" => "s1" })
    end
    assert_match(/missing required field/, error.message)
  end

  def test_validate_params_rejects_unknown_method
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Methods.validate_params!("session/explode", {})
    end
  end

  def test_validate_params_allows_extra_fields
    assert Ask::SessionProtocol::Methods.validate_params!("session/abort", { "sessionId" => "s1", "future" => 1 })
  end

  def test_validate_params_type_checks
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Methods.validate_params!("session/send", { "sessionId" => "s1", "content" => 42 })
    end
  end

  def test_validate_params_enum_checks
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Methods.validate_params!(
        "session/subscribe",
        { "sessionId" => "s1", "deliveryKind" => "teleport" }
      )
    end
  end

  def test_validate_result_accepts_valid
    assert Ask::SessionProtocol::Methods.validate_result!("session/abort", { "aborted" => true, "sessionId" => "s1" })
  end

  def test_validate_result_rejects_missing_required
    assert_raises(ArgumentError) do
      Ask::SessionProtocol::Methods.validate_result!("session/abort", { "sessionId" => "s1" })
    end
  end

  def test_notifications_surface
    assert Ask::SessionProtocol::Methods.notification?("session/event")
    refute Ask::SessionProtocol::Methods.notification?("session/send")
  end

  def test_reverse_requests_surface
    assert Ask::SessionProtocol::Methods.request?("interaction/requestPermission")
    assert Ask::SessionProtocol::Methods.request?("interaction/requestUserInput")
    refute Ask::SessionProtocol::Methods.request?("ping")
  end

  def test_all_names_are_unique
    names = Ask::SessionProtocol::Methods.all_names
    assert_equal names.uniq.size, names.size, "method names must be unique"
  end

  def test_capabilities_are_unique_and_meaningful
    caps = Ask::SessionProtocol::Methods::CAPABILITIES
    assert_equal caps.uniq.size, caps.size
    %w[sessionManagement eventStreaming interactions planMode].each do |cap|
      assert_includes caps, cap
    end
  end

  def test_error_codes_match_json_rpc_reserved_range
    codes = Ask::SessionProtocol::Methods::ERROR_CODES
    assert_equal(-32700, codes[:parse_error])
    assert_equal(-32600, codes[:invalid_request])
    assert_equal(-32601, codes[:method_not_found])
    assert_equal(-32602, codes[:invalid_params])
    assert_equal(-32603, codes[:internal_error])
    assert_equal codes.values.uniq.size, codes.values.size, "error codes must be unique"
  end

  def test_delivery_kinds_are_declared
    assert_includes Ask::SessionProtocol::DELIVERY_KINDS, "live"
    assert_includes Ask::SessionProtocol::DELIVERY_KINDS, "replay"
    assert_includes Ask::SessionProtocol::DELIVERY_KINDS, "web-remote-replayable"
  end

  def test_subscribe_snapshot_documents_canonical_only_filtering
    snapshot = Ask::SessionProtocol::Methods::METHODS.dig("session/subscribe", :result, "snapshot")

    assert_equal :array, snapshot[:type]
    assert snapshot[:description].start_with?("Canonical event envelopes after afterSeq")
    assert_match(/host-internal events are filtered out/, snapshot[:description])
  end
end

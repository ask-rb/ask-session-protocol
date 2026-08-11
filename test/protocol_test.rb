# frozen_string_literal: true

require_relative "test_helper"

class ProtocolTest < Minitest::Test
  def test_gem_version_is_declared
    assert_match(/\A\d+\.\d+\.\d+\z/, Ask::SessionProtocol::VERSION)
  end

  def test_gemspec_version_matches_version_file
    gemspec = Gem::Specification.load(File.expand_path("../ask-session-protocol.gemspec", __dir__))
    assert_equal Ask::SessionProtocol::VERSION, gemspec.version.to_s
    assert_equal "ask-session-protocol", gemspec.name
  end

  def test_gemspec_has_required_metadata
    gemspec = Gem::Specification.load(File.expand_path("../ask-session-protocol.gemspec", __dir__))
    assert_equal "MIT", gemspec.license
    assert_equal "Kaka Ruto", gemspec.authors.first
    refute_empty gemspec.summary
    refute_empty gemspec.description
    assert_equal ["lib"], gemspec.require_paths
    assert_equal Gem::Requirement.new(">= 3.2"), gemspec.required_ruby_version
  end

  def test_protocol_version_is_semver
    assert_match(/\A\d+\.\d+\z/, Ask::SessionProtocol::PROTOCOL_VERSION)
  end

  def test_entry_point_requires_everything
    require "ask/session_protocol"
    assert defined?(Ask::SessionProtocol::Events)
    assert defined?(Ask::SessionProtocol::Interactions)
    assert defined?(Ask::SessionProtocol::Methods)
    assert defined?(Ask::SessionProtocol::Schema)
  end

  def test_events_and_methods_are_frozen_registries
    assert Ask::SessionProtocol::Events::TYPES.frozen?
    assert Ask::SessionProtocol::Methods::METHODS.frozen?
    assert_raises(FrozenError) { Ask::SessionProtocol::Events::TYPES["new.type"] = {} }
  end

  def test_json_round_trip_of_event_stream
    events = [
      Ask::SessionProtocol::Events.event(type: "turn.started", seq: 1, payload: { "turnId" => "t1" }),
      Ask::SessionProtocol::Events.event(type: "model.streaming", seq: 2, payload: { "delta" => "Hi" }),
      Ask::SessionProtocol::Events.event(
        type: "approval.required",
        seq: 3,
        payload: { "id" => "act_1", "toolName" => "bash", "args" => { "command" => "ls" } }
      )
    ]

    wire = JSON.generate(events.map(&:to_h))
    rebuilt = JSON.parse(wire).map { |h| Ask::SessionProtocol::Events.from_h(h) }

    assert_equal events, rebuilt
  end
end

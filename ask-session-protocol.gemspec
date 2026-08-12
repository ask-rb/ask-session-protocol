# frozen_string_literal: true

require_relative "lib/ask/session_protocol/version"

Gem::Specification.new do |spec|
  spec.name = "ask-session-protocol"
  spec.version = Ask::SessionProtocol::VERSION
  spec.authors = ["Kaka Ruto"]
  spec.email = ["kaka@myrrlabs.com"]

  spec.summary = "The canonical wire protocol for ask agent sessions"
  spec.description = "The contract between the ask session host and every client (terminal TUI, web console, bots, IDE) — plus the shared Client and Host. " \
                     "Defines the canonical session event vocabulary, the resolvable interaction types (approvals, plan " \
                     "proposals, user input), the client-to-host method surface, protocol versioning, and generated " \
                     "JSON Schema artifacts. No runtime, no transports — just the contract."

  spec.homepage = "https://github.com/ask-rb/ask-session-protocol"
  spec.license = "MIT"

  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*", "docs/**/*", "LICENSE", "README.md", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "json"

  spec.add_development_dependency "minitest", "~> 5.25"
  spec.add_development_dependency "mocha", "~> 3.1"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "simplecov", "~> 0.22"
end

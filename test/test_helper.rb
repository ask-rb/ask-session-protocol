# frozen_string_literal: true

require "simplecov"
SimpleCov.start do
  add_filter "test/"
  add_filter "version.rb"
end

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "ask-session-protocol"
require "minitest/autorun"
require "mocha/minitest"
require "json"
require "tmpdir"

# The ask-app-server host is only needed for the client integration
# tests. Under the monorepo Gemfile it resolves via path; in a standalone
# checkout the tests skip when it is absent.
begin
  require "ask-app-server"
  ASK_APP_SERVER_AVAILABLE = true
rescue LoadError
  ASK_APP_SERVER_AVAILABLE = false
end

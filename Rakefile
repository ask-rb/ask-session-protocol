require "bundler/gem_tasks"
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test"
  t.libs << "lib"
  t.test_files = FileList["test/**/*_test.rb"]
end

# Regenerate docs/ask-session-protocol.schema.json from the contract
# registries. The schema is a static artifact: non-Ruby clients (bots,
# IDEs, herdr) validate against it without loading the gem.
desc "Regenerate the JSON Schema artifact from the contract registries"
task :schema do
  require_relative "lib/ask/session_protocol"
  require "json"

  path = File.expand_path("docs/ask-session-protocol.schema.json", __dir__)
  FileUtils.mkdir_p(File.dirname(path))
  File.write(path, JSON.pretty_generate(Ask::SessionProtocol::Schema.build) + "\n")
  puts "wrote #{path}"
end

task default: :test

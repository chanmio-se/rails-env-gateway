# frozen_string_literal: true

require_relative "lib/env_gateway/version"

Gem::Specification.new do |spec|
  spec.name = "env_gateway"
  spec.version = EnvGateway::VERSION
  spec.authors = ["Credential Lifecycle contributors"]
  spec.email = [""]
  spec.summary = "Declarative credential gateway for Ruby applications"
  spec.description = <<~DESCRIPTION
    EnvGateway provides a minimal credential gateway for Ruby applications.
    It centralizes credential definitions, resolves values through pluggable providers,
    and keeps secret values out of logs, exceptions, and inspect output.
  DESCRIPTION
  spec.homepage = "https://github.com/example/env_gateway"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.files = Dir[
    "lib/**/*.rb",
    "lib/**/*.rake",
    "examples/**/*",
    "README.md",
    "Architecture.md",
    "CHANGELOG.md",
    "LICENSE.txt"
  ].reject { |path| File.directory?(path) }
  spec.require_paths = ["lib"]

  # Runtime dependencies are intentionally empty. The AWS SDK is optional and
  # loaded lazily only when the AWS provider is used without an injected client.
  spec.add_development_dependency "aws-sdk-secretsmanager", "~> 1.0"
  spec.add_development_dependency "bundler-audit", "~> 0.9"
  spec.add_development_dependency "railties", ">= 6.1", "< 9"
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.13"
  spec.add_development_dependency "rubocop", "~> 1.0"
  spec.add_development_dependency "simplecov", "~> 0.22"
end

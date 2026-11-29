# frozen_string_literal: true

require "env_gateway"
require "rails/railtie"

module EnvGateway
  # A Railtie (not an Engine) keeps the integration optional and lightweight.
  class Railtie < ::Rails::Railtie
    initializer "env_gateway.logger", before: :load_config_initializers do |app|
      config = app.config
      EnvGateway.configuration.logger ||= config.logger if config.respond_to?(:logger)
    end

    config.after_initialize do |app|
      EnvGateway.configuration.logger ||= app.logger if app.respond_to?(:logger) && app.logger
    end

    rake_tasks do
      load ::File.expand_path("tasks/env_gateway.rake", __dir__)
    end
  end
end

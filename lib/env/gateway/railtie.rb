# frozen_string_literal: true

require "env/gateway"
require "rails/railtie"

module Env
  module Gateway
  # A Railtie (not an Engine) keeps the integration optional and lightweight.
  class Railtie < ::Rails::Railtie
    initializer "env.gateway.logger", before: :load_config_initializers do |app|
      config = app.config
      Env::Gateway.configuration.logger ||= config.logger if config.respond_to?(:logger)
    end

    config.after_initialize do |app|
      Env::Gateway.configuration.logger ||= app.logger if app.respond_to?(:logger) && app.logger
    end

    rake_tasks do
      load ::File.expand_path("tasks/gateway.rake", __dir__)
    end
  end
  end
end

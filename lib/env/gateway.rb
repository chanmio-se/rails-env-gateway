# frozen_string_literal: true

require "env_gateway/version"
require "env_gateway/errors"
require "env_gateway/logging"
require "env_gateway/credential"
require "env_gateway/provider/base"
require "env_gateway/provider/env"
require "env_gateway/provider/aws_secrets_manager"
require "env_gateway/definition"
require "env_gateway/registry"
require "env_gateway/configuration"
require "env_gateway/manager"

module EnvGateway
  @config_mutex = Mutex.new
  @manager_mutex = Mutex.new

  class << self
    def configure
      yield configuration if block_given?
      reset_manager!
      configuration
    end

    def configuration
      @config_mutex.synchronize { @configuration ||= Configuration.new }
    end

    def reset!
      reset_manager!
      @config_mutex.synchronize { @configuration = nil }
      self
    end

    def fetch(name, **options)
      manager.fetch(name, **options)
    end

    def fetch_value(name, **options)
      manager.fetch_value(name, **options)
    end

    def status(name = nil)
      manager.status(name)
    end

    def logger
      configuration.logger
    end

    private

    def manager
      config = configuration
      @manager_mutex.synchronize { @manager ||= Manager.new(config) }
    end

    def reset_manager!
      @manager_mutex.synchronize { @manager = nil }
    end
  end
end

require "env_gateway/railtie" if defined?(::Rails::Railtie)

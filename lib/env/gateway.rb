# frozen_string_literal: true

require "env/gateway/version"
require "env/gateway/errors"
require "env/gateway/logging"
require "env/gateway/credential"
require "env/gateway/credential_set"
require "env/gateway/definition"
require "env/gateway/service_definition"
require "env/gateway/registry"
require "env/gateway/configuration"
require "env/gateway/manager"

module Env
  module Gateway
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

      def service(name)
        manager.service(name)
      end

      def service_value(name, field)
        manager.service_value(name, field)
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
end

require "env/gateway/railtie" if defined?(::Rails::Railtie)

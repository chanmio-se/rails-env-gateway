# frozen_string_literal: true

module SpecSupport
  # Simple provider returning queued responses.
  class FakeProvider < Env::Gateway::Provider::Base
    attr_reader :fetch_count

    def initialize(responses:, error: nil, delay: 0)
      super(name: :fake)
      @responses = responses.dup
      @error = error
      @delay = delay
      @lock = Mutex.new
      @fetch_count = 0
    end

    def fetch(credential_name:, **_options)
      @lock.synchronize { @fetch_count += 1 }
      sleep(@delay) if @delay.positive?
      raise @error if @error

      response = @lock.synchronize do
        item = @responses.length > 1 ? @responses.shift : @responses.first
        item.respond_to?(:call) ? item.call : item
      end
      return response if response.is_a?(Env::Gateway::Provider::Response)

      Env::Gateway::Provider::Response.new(
        value: response[:value],
        version: response[:version],
        source: "fake:#{credential_name}",
        metadata: response[:metadata] || {}
      )
    end
  end
end

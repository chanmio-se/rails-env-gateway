# frozen_string_literal: true

RSpec.describe Env::Gateway::Logging do
  describe described_class::Null do
    subject(:logger) { described_class.new }

    it "silently accepts every level and logger configuration call" do
      expect {
        logger.debug("secret")
        logger.info("secret")
        logger.warn("secret")
        logger.error("secret")
        logger.fatal("secret")
        logger.level = :debug
        logger.formatter = Object.new
      }.not_to raise_error

      expect(logger.level).to be_nil
    end
  end

  describe ".log" do
    let(:logger) { SpecSupport::MemoryLogger.new }

    it "forwards only allow-listed fields" do
      described_class.log(
        logger, :warn, "credential.fetch_failed",
        credential: :api, provider: :fake, error_class: "RuntimeError",
        value: "top-secret", password: "also-secret"
      )

      message = logger.lines.last.last
      expect(message).to include("credential.fetch_failed", "credential=api", "provider=fake")
      expect(message).not_to include("top-secret", "also-secret", "value=", "password=")
    end

    it "resolves callable loggers lazily" do
      resolved = false
      callable = lambda do
        resolved = true
        logger
      end

      described_class.log(callable, :info, "credential.updated", credential: :api)

      expect(resolved).to be(true)
      expect(logger.to_s).to include("credential.updated")
    end

    it "ignores missing loggers and unsupported levels" do
      expect { described_class.log(nil, :info, "ignored") }.not_to raise_error
      expect { described_class.log(Object.new, :info, "ignored") }.not_to raise_error
      expect { described_class.log(logger, :trace, "ignored") }.not_to raise_error
      expect(logger.lines).to be_empty
    end

    it "never lets a failing logger break the caller" do
      failing = Object.new
      def failing.info(_message)
        raise "logger failed"
      end

      expect { described_class.log(failing, :info, "safe") }.not_to raise_error
    end
  end

  describe ".sanitize" do
    it "formats scalar values" do
      expect(described_class.sanitize(:api)).to eq("api")
      expect(described_class.sanitize(42)).to eq("42")
      expect(described_class.sanitize(true)).to eq("true")
      expect(described_class.sanitize(nil)).to eq("")
      expect(described_class.sanitize(Time.at(0))).to eq(Time.at(0).to_s)
    end

    it "truncates long strings" do
      long = "x" * 200

      expect(described_class.sanitize(long)).to end_with("...")
      expect(described_class.sanitize(long).length).to eq(120)
      expect(described_class.sanitize("short")).to eq("short")
    end

    it "reduces hashes and arrays to safe shapes" do
      expect(described_class.sanitize(zone: "b", tier: "a")).to eq("tier,zone")
      expect(described_class.sanitize(%w[one two])).to eq("[2 items]")
    end

    it "falls back to the class name for other objects" do
      expect(described_class.sanitize(Object.new)).to eq("Object")
    end
  end
end

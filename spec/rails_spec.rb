# frozen_string_literal: true

require "rails"
require "rake"
require "env/gateway/rails"

RSpec.describe "Rails integration" do
  it "provides an optional Railtie rather than an Engine" do
    expect(Env::Gateway::Railtie.superclass).to eq(::Rails::Railtie)
    expect(Env::Gateway::Railtie.ancestors).not_to include(::Rails::Engine)
  end
end

RSpec.describe "credential lifecycle rake tasks" do
  let(:output) { StringIO.new }
  let(:original_stdout) { $stdout }
  let(:original_application) { Rake.application }

  around do |example|
    originals = { "SENDGRID_KEY" => ENV["SENDGRID_KEY"], "SENDGRID_ID" => ENV["SENDGRID_ID"] }
    example.run
  ensure
    originals.each do |key, value|
      value.nil? ? ENV.delete(key) : ENV[key] = value
    end
  end

  before do
    Rake.application = Rake::Application.new
    Rake::Task.define_task(:environment)
    load File.expand_path("../lib/env/gateway/tasks/gateway.rake", __dir__)
  end

  after do
    Rake.application = original_application
    $stdout = original_stdout
  end

  def task(name)
    Rake::Task["env:gateway:#{name}"]
  end

  def capture_stdout
    $stdout = output
    yield
    output.string
  ensure
    $stdout = original_stdout
  end

  def register_credential
    ENV["SENDGRID_KEY"] = "manual-secret"
    Env::Gateway.configure do |config|
      config.register(:sendgrid) do
        env_key "SENDGRID_KEY"
        owner :membership
      end
    end
  end

  def register_service
    ENV["SENDGRID_KEY"] = "manual-secret"
    ENV["SENDGRID_ID"] = "public-id"
    Env::Gateway.configure do |config|
      config.service :sendgrid_service do
        owner :membership
        credential :key, env_key: "SENDGRID_KEY"
        credential :id, env_key: "SENDGRID_ID", secret: false
      end
    end
  end

  it "ships supported lifecycle tasks" do
    expect(task(:status)).to be_a(Rake::Task)
    expect(task(:fetch)).to be_a(Rake::Task)
    expect(task(:service)).to be_a(Rake::Task)
  end

  it "reports an empty registry without printing secrets" do
    expect(capture_stdout { task(:status).invoke }).to include("No credentials registered.")
  end

  it "prints status without values" do
    register_credential

    status = capture_stdout { task(:status).reenable; task(:status).invoke }
    expect(status).to include("sendgrid", "owner=membership")
    expect(status).not_to include("manual-secret")
  end

  it "prints metadata-only fetch output" do
    register_credential

    result = capture_stdout { task(:fetch).invoke(:sendgrid) }

    expect(result).to include("name=sendgrid", "source=env:SENDGRID_KEY")
    expect(result).not_to include("manual-secret")
  end

  it "requires a credential name for fetch" do
    expect { task(:fetch).invoke }.to raise_error(ArgumentError, /NAME is required/)
  end

  it "prints service fields without secret values" do
    register_service

    result = capture_stdout { task(:service).invoke(:sendgrid_service) }

    expect(result).to include("fields=key,id", "value=public-id")
    expect(result).not_to include("manual-secret")
  end

  it "prints service status fields without values" do
    register_service

    result = capture_stdout { task(:status).invoke }

    expect(result).to include("fields=key,id")
    expect(result).not_to include("manual-secret", "public-id")
  end

  it "requires a service name" do
    expect { task(:service).invoke }.to raise_error(ArgumentError, /NAME is required/)
  end
end

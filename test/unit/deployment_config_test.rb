ENV["RAILS_ENV"] ||= "test"
require_relative "../../config/environment"
require "minitest/autorun"
require "yaml"
require "erb"
require "active_record/database_configurations"

class DeploymentConfigTest < Minitest::Test
  def test_render_blueprint_provisions_only_one_free_web_service
    config = YAML.safe_load(Rails.root.join("render.yaml").read)
    assert_nil config["databases"]
    assert_equal 1, config.fetch("services").size
    service = config.fetch("services").first
    assert_equal "free", service.fetch("plan")
    assert_equal "web", service.fetch("type")
    assert_equal "docker", service.fetch("runtime")
    assert_equal "frankfurt", service.fetch("region")
    assert_nil service["disk"]
    assert_nil service["preDeployCommand"]
    variables = service.fetch("envVars").index_by { |entry| entry.fetch("key") }
    assert_equal false, variables.fetch("DATABASE_URL").fetch("sync")
    assert_nil variables.fetch("DATABASE_URL")["value"]
    assert_equal true, variables.fetch("SECRET_KEY_BASE").fetch("generateValue")
  end

  def test_production_uses_the_neon_database_and_tls_without_inheriting_local_credentials
    previous = ENV["DATABASE_URL"]
    ENV["DATABASE_URL"] = "postgresql://test_role:test_password@ep-example.eu-central-1.aws.neon.tech/neondb?sslmode=require"
    parsed = YAML.safe_load(ERB.new(Rails.root.join("config/database.yml").read).result, aliases: true)
    configs = ActiveRecord::DatabaseConfigurations.new(parsed)
    production = configs.configs_for(env_name: "production").first.configuration_hash
    assert_equal "neondb", production.fetch(:database)
    assert_equal "ep-example.eu-central-1.aws.neon.tech", production.fetch(:host)
    assert_equal "test_role", production.fetch(:username)
    assert_equal "require", production.fetch(:sslmode)
    assert_equal 10, production.fetch(:connect_timeout)
    assert_equal "tests_pdr_development", parsed.fetch("development").fetch("database")
  ensure
    ENV["DATABASE_URL"] = previous
  end
end

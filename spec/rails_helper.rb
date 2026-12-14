require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  # Despite the name, this has nothing to do with fixtures: every example runs
  # inside a database transaction that is rolled back afterwards.
  config.use_transactional_fixtures = true

  config.filter_rails_from_backtrace!

  # Allows `create(:book)` instead of `FactoryBot.create(:book)`.
  config.include FactoryBot::Syntax::Methods

  # freeze_time / travel_to, for exact expectations on timestamps.
  config.include ActiveSupport::Testing::TimeHelpers
end

source "https://rubygems.org"

gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"

# Background jobs and their schedule, stored in the app database.
gem "solid_queue", "~> 1.7"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Templates (the reminder mails) in HAML.
gem "haml", "~> 7.5"

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "rspec-rails"
  gem "factory_bot_rails"
end

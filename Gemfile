source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4", ">= 8.1.4.1"

# The original asset pipeline for Rails [https://github.com/rails/sprockets-rails]
gem "cssbundling-rails"

# Use sqlite3 as the database for Active Record
gem "sqlite3", ">= 2.1"

# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"

# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"

# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Use Redis adapter to run Action Cable in production
# gem "redis", ">= 4.0.1"

# Use Kredis to get higher-level data types in Redis [https://github.com/rails/kredis]
# gem "kredis"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"
gem "connection_pool", "~> 2.4"
# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "propshaft"
gem "bootsnap", require: false
gem 'cancancan'
gem 'dotenv-rails'
gem 'caxlsx' # 엑셀 출력
gem 'tiny_tds', '~> 3.4' # 지점마다 있는 출입통제(IST) MSSQL 접속
gem 'kaminari'
gem 'carrierwave', '~> 2.0'
gem 'rmagick'
gem 'sitemap_generator'
gem 'meta-tags'
gem 'gretel'
gem 'nokogiri', '>= 1.18.9'
gem 'acts-as-taggable-on'
gem 'acts_as_commentable_with_threading'
gem 'acts_as_votable'
gem 'globalize'
gem 'carrierwave-base64'

gem 'omniauth'
gem 'oauth2'
gem 'omniauth-oauth2'
gem 'omniauth-rails_csrf_protection'
gem 'omniauth-facebook'
gem 'omniauth-naver'
gem 'omniauth-google-oauth2'
gem 'omniauth-apple'
gem 'omniauth-twitter'
gem 'omniauth-github'

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
# gem "image_processing", "~> 1.2"

# 매일 도는 휴회 처리(config/schedule.yml)
gem "sidekiq", "~> 8.0.0"
gem "sidekiq-cron", "~> 2.4"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ]
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Add speed badges [https://github.com/MiniProfiler/rack-mini-profiler]
  # gem "rack-mini-profiler"

  # Speed up commands on slow machines / big apps [https://github.com/rails/spring]
  # gem "spring"

  # Capistrano
  gem 'capistrano'
  gem 'capistrano-rbenv'
  gem 'capistrano-bundler'
  gem 'capistrano-passenger'
  gem 'capistrano-rails'
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver"
end

group :production do
  gem 'asset_sync'
  gem 'fog-azure-rm', git: 'https://github.com/sleepinglion/fog-azure-rm'
  gem 'mysql2'
  gem "redis", "~> 5.0" # Redis client for Ruby
  gem "redis-actionpack", "~> 5.3" # Redis session store for ActionPack
end

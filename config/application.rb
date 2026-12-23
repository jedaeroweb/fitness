require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

# impressionist 2.0.0은 Rails 8에서 오토로더가 준비되기 전에 ImpressionistController를 참조해
# 부팅이 실패하므로 미리 로드한다. impressionist를 제거하면 이 줄도 함께 지운다.
require File.join(Gem.loaded_specs.fetch("impressionist").full_gem_path, "app/controllers/impressionist_controller")

module Fitness
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Rails 8.1부터 컨트롤러가 없는 라우트(/check_ins, /admin/webcam 등)가 500이 되므로 이전처럼 404로 응답한다.
    config.action_dispatch.rescue_responses["ActionDispatch::MissingController"] = :not_found

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w(assets tasks))

    # The default locale is :en and all translations from config/locales/*.rb,yml are auto loaded.
    #config.i18n.load_path += Dir[Rails.root.join('locales', '*.{rb,yml}').to_s]

    config.i18n.available_locales = [:ko, :en, :'zh-CN']

    config.i18n.default_locale = :ko
    config.i18n.fallbacks = [:ko]

    config.i18n.enforce_available_locales = true

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    config.time_zone = 'Seoul'
    # config.eager_load_paths << Rails.root.join("extras")
  end
end

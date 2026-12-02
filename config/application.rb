# frozen_string_literal: true

require_relative 'boot'

require 'active_record/railtie'
require 'active_storage/engine'
require 'action_controller/railtie'
require 'action_view/railtie'
require 'action_mailer/railtie'
require 'active_job/railtie'
require 'rails/health_controller'

require_relative '../lib/api_path_consider_json_middleware'
require_relative '../lib/normalize_client_ip_middleware'

Bundler.require(*Rails.groups)

module DocuSeal
  class Application < Rails::Application
    config.load_defaults 8.1

    config.active_support.message_serializer = :json

    config.autoload_lib(ignore: %w[assets tasks puma])

    config.active_storage.routes_prefix = ''

    config.active_storage.draw_routes = false

    config.active_storage.analyzers = []

    config.active_storage.previewers = []

    config.active_storage.variant_processor = :disabled

    config.active_storage.content_types_to_serve_as_binary += %w[
      application/javascript
      text/javascript
      application/ecmascript
      text/ecmascript
      application/x-javascript
      application/x-ecmascript
      text/x-javascript
      text/x-ecmascript
      text/jscript
      text/livescript
      text/javascript1.0
      text/javascript1.1
      text/javascript1.2
      text/javascript1.3
      text/javascript1.4
      text/javascript1.5
      application/wasm
    ]

    config.i18n.available_locales = %i[en en-US en-GB es-ES fr-FR pt-PT de-DE it-IT nl-NL
                                       es it de fr nl pl uk cs pt he ar ko ja ht]
    # Sapir fork: Haitian Creole falls back to French, then English.
    config.i18n.fallbacks = [:en, { ht: %i[fr en] }]

    config.exceptions_app = ->(env) { ErrorsController.action(:show).call(env) }

    config.content_security_policy_nonce_generator = ->(_) { SecureRandom.base64(16) }
    config.content_security_policy_nonce_directives = %w[script-src]

    config.action_view.frozen_string_literal = true

    config.middleware.insert_before ActionDispatch::Static, Rack::Deflater
    config.middleware.insert_before ActionDispatch::Static, NormalizeClientIpMiddleware
    config.middleware.insert_before ActionDispatch::Static, ApiPathConsiderJsonMiddleware

    config.generators.system_tests = nil

    autoloaders.once.do_not_eager_load("#{Turbo::Engine.root}/app/channels") # https://github.com/hotwired/turbo-rails/issues/512

    ActiveSupport.run_load_hooks(:application_config, self)
  end
end

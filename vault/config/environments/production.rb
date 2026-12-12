require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # Only believe X-Forwarded-For entries added by proxies we know about. Rails
  # trusts every private address by default, which lets anyone on the local
  # network pick their own client IP and so dodge the login rate limit.
  # Thruster runs in the same container (loopback); list any reverse proxy in
  # front of it in TRUSTED_PROXIES, as comma-separated IPs or CIDR ranges.
  config.action_dispatch.trusted_proxies =
    %w[127.0.0.0/8 ::1].concat(ENV.fetch("TRUSTED_PROXIES", "").split(",").map(&:strip).reject(&:empty?))
                       .map { |range| IPAddr.new(range) }

  # Set DECK_VAULT_HTTPS=true when a reverse proxy or tunnel in front of the app
  # terminates HTTPS. Every request is then treated as HTTPS: cookies are marked
  # Secure and Strict-Transport-Security is sent. Leave it unset for plain HTTP
  # on a home network, where Secure cookies would never reach the app.
  if ENV["DECK_VAULT_HTTPS"] == "true"
    config.assume_ssl = true
    config.force_ssl = true
  end

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # config.cache_store = :mem_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :sidekiq

  # Configure Redis connection for Sidekiq
  redis_url = ENV.fetch("REDIS_URL", "redis://localhost:6379/0")
  Sidekiq.configure_server { |config| config.redis = { url: redis_url } }
  Sidekiq.configure_client { |config| config.redis = { url: redis_url } }

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  # Set host to be used by links generated in mailer templates.
  config.action_mailer.default_url_options = { host: "example.com" }

  # Specify outgoing SMTP server. Remember to add smtp/* credentials via bin/rails credentials:edit.
  # config.action_mailer.smtp_settings = {
  #   user_name: Rails.application.credentials.dig(:smtp, :user_name),
  #   password: Rails.application.credentials.dig(:smtp, :password),
  #   address: "smtp.example.com",
  #   port: 587,
  #   authentication: :plain
  # }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # DECK_VAULT_HOSTS is a comma-separated list of the host names (or IP
  # addresses) the app is reached by, for example "vault.home,192.168.1.20".
  # Requests for any other Host are refused, which stops DNS rebinding: a web
  # page elsewhere making a visitor's browser talk to this app under its own
  # domain. Unset, every Host is accepted.
  allowed_hosts = ENV.fetch("DECK_VAULT_HOSTS", "").split(",").map(&:strip).reject(&:empty?)
  if allowed_hosts.any?
    config.hosts = allowed_hosts
    # The container health check calls /up on localhost
    config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
  end
end

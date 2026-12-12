# frozen_string_literal: true

# Where LoginThrottle keeps its counters
Rails.application.config.x.login_throttle_store =
  if Rails.env.production?
    ActiveSupport::Cache::RedisCacheStore.new(
      url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0"),
      namespace: "deck_vault:login_throttle"
    )
  else
    ActiveSupport::Cache::MemoryStore.new
  end

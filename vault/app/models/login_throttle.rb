# frozen_string_literal: true

# Counts failed logins per client address and locks that address out for a
# while after too many. The counters live in a cache store: Redis in
# production, so they survive restarts and are shared by every process.
class LoginThrottle
  MAX_ATTEMPTS = 5
  LOCKOUT = 15.minutes

  def initialize(client_ip, store: Rails.configuration.x.login_throttle_store)
    @key = "failed_logins:#{client_ip}"
    @store = store
  end

  def locked?
    attempts >= MAX_ATTEMPTS
  end

  # The lockout window starts with the first failure and is not extended by later ones
  def record_failure
    @store.increment(@key, 1, expires_in: LOCKOUT)
  end

  def reset
    @store.delete(@key)
  end

  private

  def attempts
    @store.read(@key, raw: true).to_i
  end
end

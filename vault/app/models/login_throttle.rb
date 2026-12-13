# frozen_string_literal: true

# Counts failed logins per client and locks that client out for a while
# after too many. A client is one IPv4 address or one IPv6 /64 network,
# because a single IPv6 user usually controls a whole /64. The counters live in a cache store: Redis in
# production, so they survive restarts and are shared by every process.
class LoginThrottle
  MAX_ATTEMPTS = 5
  LOCKOUT = 15.minutes
  IPV6_CLIENT_PREFIX = 64

  def initialize(client_ip, store: Rails.configuration.x.login_throttle_store)
    @key = "failed_logins:#{client_id(client_ip)}"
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

  def client_id(client_ip)
    address = IPAddr.new(client_ip.to_s).native
    address = address.mask(IPV6_CLIENT_PREFIX) if address.ipv6?
    address.to_s
  rescue IPAddr::Error
    client_ip.to_s
  end

  def attempts
    @store.read(@key, raw: true).to_i
  end
end

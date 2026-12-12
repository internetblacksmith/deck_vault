# frozen_string_literal: true

# Failed logins are counted per client address; start every scenario at zero
Before do
  Rails.configuration.x.login_throttle_store.clear
end

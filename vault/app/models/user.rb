# frozen_string_literal: true

class User < ApplicationRecord
  has_secure_password

  # Stored in the session cookie next to the user id. Logging out replaces it,
  # which invalidates every cookie issued before, including copied ones.
  has_secure_token :session_token

  validates :username, presence: true, uniqueness: true, length: { minimum: 3, maximum: 30 },
                       format: { with: /\A[a-zA-Z0-9_]+\z/, message: "only allows letters, numbers, and underscores" }

  # The user a session belongs to, or nil when the id or token does not match.
  # Used for web requests and for the Action Cable connection.
  def self.from_session(user_id, session_token)
    return unless user_id && session_token.is_a?(String)

    user = find_by(id: user_id)
    user if user && ActiveSupport::SecurityUtils.secure_compare(session_token, user.session_token)
  end

  SIGN_UP_ENV_VAR = "ALLOW_SIGN_UP"
  SIGN_UP_TOKEN_ENV_VAR = "DECK_VAULT_SIGN_UP_TOKEN"

  # When set, creating an account needs this token as well, so the first
  # visitor to a fresh install cannot simply take the only account.
  def self.sign_up_token
    ENV[SIGN_UP_TOKEN_ENV_VAR].presence
  end

  # Every account sees the same collection, so new accounts are only accepted
  # for the first user, or while ALLOW_SIGN_UP=true is set.
  def self.sign_up_open?
    none? || ENV[SIGN_UP_ENV_VAR] == "true"
  end
end

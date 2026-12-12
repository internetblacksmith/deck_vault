class User < ApplicationRecord
  has_secure_password

  validates :username, presence: true, uniqueness: true, length: { minimum: 3, maximum: 30 },
                       format: { with: /\A[a-zA-Z0-9_]+\z/, message: "only allows letters, numbers, and underscores" }

  SIGN_UP_ENV_VAR = "ALLOW_SIGN_UP"

  # Every account sees the same collection, so new accounts are only accepted
  # for the first user, or while ALLOW_SIGN_UP=true is set.
  def self.sign_up_open?
    none? || ENV[SIGN_UP_ENV_VAR] == "true"
  end
end

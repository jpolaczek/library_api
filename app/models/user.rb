# A library member. Not an account: the API has no authentication.
class User < ApplicationRecord
  # Mirrors the users_card_number_format CHECK constraint in the database.
  CARD_NUMBER_FORMAT = /\A[0-9]{6}\z/

  # Applied on assignment and in finders, so "Anna@Example.com" and
  # "anna@example.com" are the same address for validations and the unique index.
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :card_number,
            presence: true,
            format: { with: CARD_NUMBER_FORMAT, message: "must be exactly 6 digits", allow_blank: true },
            uniqueness: true
  validates :name, presence: true
  validates :email,
            presence: true,
            format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true },
            uniqueness: true
end

class Book < ApplicationRecord
  # Mirrors the books_serial_number_format CHECK constraint in the database.
  SERIAL_NUMBER_FORMAT = /\A[0-9]{6}\z/

  validates :serial_number,
            presence: true,
            format: { with: SERIAL_NUMBER_FORMAT, message: "must be exactly 6 digits", allow_blank: true },
            uniqueness: true
  validates :title, :author, presence: true
end

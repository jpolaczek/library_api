class Book < ApplicationRecord
  # Mirrors the books_serial_number_format CHECK constraint in the database.
  SERIAL_NUMBER_FORMAT = /\A[0-9]{6}\z/

  # Every loan of the book, returned or not: its borrowing history.
  has_many :loans

  # The loan of a book that is out; nil when the book is available.
  # At most one, guaranteed by a partial unique index on loans.
  has_one :current_loan, -> { not_returned }, class_name: "Loan"

  validates :serial_number,
            presence: true,
            format: { with: SERIAL_NUMBER_FORMAT, message: "must be exactly 6 digits", allow_blank: true },
            uniqueness: true
  validates :title, :author, presence: true

  # Soft delete: the row stays, so the book's history is kept and its
  # serial number is never reused.
  scope :not_deleted, -> { where(deleted_at: nil) }

  def soft_delete!
    update!(deleted_at: Time.current)
  end
end

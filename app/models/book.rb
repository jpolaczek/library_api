class Book < ApplicationRecord
  # Raised when the book's loan state does not allow the operation, e.g.
  # borrowing a book that is out. The API responds with 409 Conflict.
  class Conflict < StandardError; end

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
  # Mirrors the varchar(255) columns.
  MAX_TEXT_LENGTH = 255

  # Applied on assignment, before validation: "  Solaris " is saved as
  # "Solaris", and a title of spaces only is blank.
  normalizes :title, :author, with: ->(value) { value.strip }

  validates :title, :author, presence: true, length: { maximum: MAX_TEXT_LENGTH }

  # Soft delete: the row stays, so the book's history is kept and its
  # serial number is never reused.
  scope :not_deleted, -> { where(deleted_at: nil) }

  # Deleting, borrowing and returning lock the book's row (SELECT ... FOR
  # UPDATE), so concurrent requests for the same book run one after another
  # and each one checks the state the previous one left.
  def soft_delete!
    with_lock do
      raise Conflict, "Book is borrowed and cannot be deleted" if loans.not_returned.exists?

      update!(deleted_at: Time.current)
    end
  end

  def borrow!(by:)
    with_lock do
      raise Conflict, "Book is deleted" if deleted_at
      raise Conflict, "Book is already borrowed" if loans.not_returned.exists?

      now = Time.current
      loans.create!(user: by, borrowed_at: now, due_at: now + Loan::DURATION)
    end
  end

  def return_book!
    with_lock do
      loan = loans.not_returned.first
      raise Conflict, "Book is not borrowed" unless loan

      loan.update!(returned_at: Time.current)
      loan
    end
  end
end

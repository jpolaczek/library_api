class Loan < ApplicationRecord
  # How long a book may be kept: the due date is this long after borrowing.
  DURATION = 30.days

  belongs_to :book
  belongs_to :user

  # Loans whose book has not been given back yet.
  scope :not_returned, -> { where(returned_at: nil) }

  validates :borrowed_at, :due_at, presence: true
  # Mirrors the loans_returned_after_borrowed CHECK constraint.
  validates :returned_at,
            comparison: { greater_than_or_equal_to: :borrowed_at, message: "can't be before borrowed_at" },
            allow_nil: true,
            if: :borrowed_at?
  # Mirrors the index_loans_on_book_id_not_returned partial unique index.
  validates :book,
            uniqueness: { conditions: -> { not_returned }, message: "is already borrowed" },
            unless: :returned_at?
end

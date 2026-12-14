class Loan < ApplicationRecord
  # How long a book may be kept: the due date is this long after borrowing.
  DURATION = 30.days

  belongs_to :book
  belongs_to :user

  # The due-soon reminder goes out this many days before the due date.
  DUE_SOON_REMINDER_DAYS = 3

  # Loans whose book has not been given back yet.
  scope :not_returned, -> { where(returned_at: nil) }

  # Reminders count in calendar days (UTC): a loan is "due in 3 days" from
  # midnight to midnight, whatever the hour of its due_at.

  # Current loans due within the next 3 days, without a due-soon reminder yet:
  # normally reminded 3 days ahead, or later if a daily run was missed.
  scope :due_soon_reminder_pending, -> {
    today = Date.current
    not_returned
      .where(due_soon_reminder_sent_at: nil)
      .where(due_at: today.tomorrow.beginning_of_day..(today + DUE_SOON_REMINDER_DAYS).end_of_day)
  }

  # Current loans due today, without a due-today reminder yet.
  scope :due_today_reminder_pending, -> {
    not_returned.where(due_today_reminder_sent_at: nil, due_at: Date.current.all_day)
  }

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

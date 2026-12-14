# Previews of the reminders: http://localhost:3000/rails/mailers/loan_mailer
# Built from unsaved sample records, so they work on an empty database.
class LoanMailerPreview < ActionMailer::Preview
  def due_soon
    LoanMailer.due_soon(sample_loan(due_at: 3.days.from_now))
  end

  def due_today
    LoanMailer.due_today(sample_loan(due_at: Time.current))
  end

  private

  def sample_loan(due_at:)
    Loan.new(
      book: Book.new(title: "Solaris", author: "Stanisław Lem"),
      user: User.new(name: "Anna Kowalska", email: "anna.kowalska@example.com"),
      borrowed_at: due_at - Loan::DURATION,
      due_at:
    )
  end
end

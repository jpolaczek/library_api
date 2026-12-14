# Reminders of a loan's due date, sent to the reader who borrowed the book.
class LoanMailer < ApplicationMailer
  # Sent 3 days before the due date.
  def due_soon(loan)
    @loan = loan
    mail to: loan.user.email, subject: %(Reminder: "#{loan.book.title}" is due on #{loan.due_at.to_date.to_fs(:long)})
  end

  # Sent on the due date.
  def due_today(loan)
    @loan = loan
    mail to: loan.user.email, subject: %(Reminder: "#{loan.book.title}" is due today)
  end
end

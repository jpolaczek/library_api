# Queues the due-date reminders; meant to run once a day.
#
# Each reminder is recorded on the loan right after it is queued, so another
# run sends nothing twice. If recording fails, the next run queues the
# reminder again: a reader may get a duplicate, but never misses one.
class SendLoanRemindersJob < ApplicationJob
  def perform
    Loan.due_soon_reminder_pending.find_each do |loan|
      LoanMailer.due_soon(loan).deliver_later
      loan.update!(due_soon_reminder_sent_at: Time.current)
    end

    Loan.due_today_reminder_pending.find_each do |loan|
      LoanMailer.due_today(loan).deliver_later
      loan.update!(due_today_reminder_sent_at: Time.current)
    end
  end
end

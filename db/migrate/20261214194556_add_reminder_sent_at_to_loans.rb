class AddReminderSentAtToLoans < ActiveRecord::Migration[8.1]
  def change
    # When each reminder was sent, nil until then: a loan gets each reminder
    # once, however many times the reminders job runs.
    add_column :loans, :due_soon_reminder_sent_at, :datetime
    add_column :loans, :due_today_reminder_sent_at, :datetime

    # The reminders job looks up current loans by due date; without this
    # index it would read the whole borrowing history every day.
    add_index :loans, :due_at, where: "returned_at IS NULL", name: "index_loans_on_due_at_not_returned"
  end
end

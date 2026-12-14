require "rails_helper"

RSpec.describe SendLoanRemindersJob do
  subject(:send_reminders) { described_class.perform_now }

  # Today is December 14, 2026 (UTC). Due dates count in calendar days, not hours.
  around { |example| travel_to(Time.utc(2026, 12, 14, 8)) { example.run } }

  let!(:loan) do
    create(:loan, borrowed_at: due_at - Loan::DURATION, due_at:, returned_at:,
                  due_soon_reminder_sent_at:, due_today_reminder_sent_at:)
  end
  # In 3 days, though almost 4 days away in hours.
  let(:due_at) { Time.utc(2026, 12, 17, 23, 30) }
  let(:returned_at) { nil }
  let(:due_soon_reminder_sent_at) { nil }
  let(:due_today_reminder_sent_at) { nil }

  shared_examples "sends no reminder" do
    it "queues no mail and records nothing", :aggregate_failures do
      expect { send_reminders }.not_to have_enqueued_job
      expect(loan.reload).to have_attributes(
        due_soon_reminder_sent_at:, due_today_reminder_sent_at:
      )
    end
  end

  it "queues the due-soon reminder, and only it, and records when", :aggregate_failures do
    expect { send_reminders }
      .to have_enqueued_mail(LoanMailer, :due_soon).with(loan)
      .and have_enqueued_job.exactly(:once)
    expect(loan.reload).to have_attributes(due_soon_reminder_sent_at: Time.current, due_today_reminder_sent_at: nil)
  end

  it "does not queue it again when run again" do
    described_class.perform_now

    expect { send_reminders }.not_to have_enqueued_job
  end

  context "when the book is due in 4 days, though less than 4 days away in hours" do
    let(:due_at) { Time.utc(2026, 12, 18, 0, 30) }

    it_behaves_like "sends no reminder"
  end

  context "when the book is due tomorrow and has had no due-soon reminder, as a daily run was missed" do
    let(:due_at) { Time.utc(2026, 12, 15, 10) }

    it "queues the due-soon reminder" do
      expect { send_reminders }.to have_enqueued_mail(LoanMailer, :due_soon).with(loan)
    end
  end

  context "when the due-soon reminder was sent" do
    let(:due_soon_reminder_sent_at) { Time.utc(2026, 12, 14, 7) }

    it_behaves_like "sends no reminder"
  end

  context "when the book is due today" do
    let(:due_at) { Time.utc(2026, 12, 14, 23, 30) }
    let(:due_soon_reminder_sent_at) { Time.utc(2026, 12, 11, 8) }

    it "queues the due-today reminder and records when", :aggregate_failures do
      expect { send_reminders }
        .to have_enqueued_mail(LoanMailer, :due_today).with(loan)
        .and have_enqueued_job.exactly(:once)
      expect(loan.reload.due_today_reminder_sent_at).to eq(Time.current)
    end

    context "and had no due-soon reminder" do
      let(:due_soon_reminder_sent_at) { nil }

      it "queues only the due-today reminder, as the due-soon one would come too late" do
        expect { send_reminders }
          .to have_enqueued_mail(LoanMailer, :due_today).with(loan)
          .and have_enqueued_job.exactly(:once)
      end
    end

    context "and the due-today reminder was sent" do
      let(:due_today_reminder_sent_at) { Time.utc(2026, 12, 14, 7) }

      it_behaves_like "sends no reminder"
    end

    context "and has been returned" do
      let(:returned_at) { Time.utc(2026, 12, 13, 10) }

      it_behaves_like "sends no reminder"
    end
  end

  context "when the book was due yesterday" do
    let(:due_at) { Time.utc(2026, 12, 13, 23, 30) }

    it_behaves_like "sends no reminder"
  end

  context "when the book has been returned" do
    let(:returned_at) { Time.utc(2026, 12, 13, 10) }

    it_behaves_like "sends no reminder"
  end
end

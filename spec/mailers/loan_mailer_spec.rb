require "rails_helper"

RSpec.describe LoanMailer do
  let(:loan) { build(:loan, book:, user:, borrowed_at:, due_at:) }
  let(:book) { build(:book, title: "Solaris", author: "Stanisław Lem") }
  let(:user) { build(:user, name: "Anna Kowalska", email: "anna.kowalska@example.com") }
  let(:borrowed_at) { Time.utc(2026, 11, 17, 10) }
  let(:due_at) { Time.utc(2026, 12, 17, 10) }

  describe "#due_soon" do
    subject(:mail) { described_class.due_soon(loan) }

    it "tells the reader when the book is due", :aggregate_failures do
      expect(mail.to).to eq(["anna.kowalska@example.com"])
      expect(mail.from).to eq(["library@example.com"])
      expect(mail.subject).to eq('Reminder: "Solaris" is due on December 17, 2026')
      expect(mail.body.to_s).to eq(<<~TEXT)
        Hello Anna Kowalska,

        "Solaris" by Stanisław Lem, which you borrowed on November 17, 2026, is due back on December 17, 2026.

        Please return it to the library by then.
      TEXT
    end

    context "with characters special in HTML in the reader's name and the title" do
      let(:user) { build(:user, name: "Seán O'Brien") }
      let(:book) { build(:book, title: %(Pride & "Prejudice" <1813>), author: "Jane Austen") }

      it "keeps them as they are, as the mail is plain text", :aggregate_failures do
        expect(mail.subject).to eq(%(Reminder: "Pride & "Prejudice" <1813>" is due on December 17, 2026))
        expect(mail.body.to_s).to include("Hello Seán O'Brien,", %("Pride & "Prejudice" <1813>" by Jane Austen,))
      end
    end
  end

  describe "#due_today" do
    subject(:mail) { described_class.due_today(loan) }

    it "tells the reader the book is due today", :aggregate_failures do
      expect(mail.to).to eq(["anna.kowalska@example.com"])
      expect(mail.from).to eq(["library@example.com"])
      expect(mail.subject).to eq('Reminder: "Solaris" is due today')
      expect(mail.body.to_s).to eq(<<~TEXT)
        Hello Anna Kowalska,

        "Solaris" by Stanisław Lem, which you borrowed on November 17, 2026, is due back today, December 17, 2026.

        Please return it to the library today.
      TEXT
    end

    context "with characters special in HTML in the reader's name and the title" do
      let(:user) { build(:user, name: "Seán O'Brien") }
      let(:book) { build(:book, title: %(Pride & "Prejudice" <1813>), author: "Jane Austen") }

      it "keeps them as they are, as the mail is plain text", :aggregate_failures do
        expect(mail.subject).to eq(%(Reminder: "Pride & "Prejudice" <1813>" is due today))
        expect(mail.body.to_s).to include("Hello Seán O'Brien,", %("Pride & "Prejudice" <1813>" by Jane Austen,))
      end
    end
  end
end

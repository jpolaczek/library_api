require "rails_helper"

RSpec.describe Book, type: :model do
  it "has a valid factory" do
    expect(build(:book)).to be_valid
  end

  describe "validations" do
    subject(:book) { build(:book, serial_number:, title:, author:) }

    let(:serial_number) { "004521" }
    let(:title) { "Solaris" }
    let(:author) { "Stanisław Lem" }

    it { is_expected.to be_valid }

    %i[serial_number title author].each do |attribute|
      context "without #{attribute}" do
        let(attribute) { " " }

        it "is invalid", :aggregate_failures do
          expect(book).not_to be_valid
          expect(book.errors[attribute]).to eq(["can't be blank"])
        end
      end
    end

    context "with a title and author of #{Book::MAX_TEXT_LENGTH} characters, not all of them ASCII" do
      let(:title) { "ł" * Book::MAX_TEXT_LENGTH }
      let(:author) { "ł" * Book::MAX_TEXT_LENGTH }

      it "is valid, and the database accepts it as well" do
        expect(book.save).to be(true)
      end
    end

    %i[title author].each do |attribute|
      context "with a #{attribute} longer than #{Book::MAX_TEXT_LENGTH} characters" do
        let(attribute) { "a" * (Book::MAX_TEXT_LENGTH + 1) }

        it "is invalid", :aggregate_failures do
          expect(book).not_to be_valid
          expect(book.errors[attribute]).to eq(["is too long (maximum is 255 characters)"])
        end
      end

      context "with spaces around the #{attribute}" do
        let(attribute) { " \tSolaris \n" }

        it "keeps the #{attribute} without them" do
          expect(book.public_send(attribute)).to eq("Solaris")
        end
      end
    end

    %w[000001 999999].each do |boundary|
      context "with serial_number #{boundary}" do
        let(:serial_number) { boundary }

        it { is_expected.to be_valid }
      end
    end

    ["12345", "1234567", "12a456", "-12345", " 004521"].each do |malformed|
      context "with serial_number #{malformed.inspect}" do
        let(:serial_number) { malformed }

        it "is invalid", :aggregate_failures do
          expect(book).not_to be_valid
          expect(book.errors[:serial_number]).to eq(["must be exactly 6 digits"])
        end
      end
    end

    context "when another book has the same serial_number" do
      let!(:other_book) { create(:book, serial_number:, deleted_at: other_book_deleted_at) }
      let(:other_book_deleted_at) { nil }

      it "is invalid", :aggregate_failures do
        expect(book).not_to be_valid
        expect(book.errors[:serial_number]).to eq(["has already been taken"])
      end

      context "and that book is deleted" do
        let(:other_book_deleted_at) { 1.day.ago }

        it "is still invalid, as serial numbers are never reused", :aggregate_failures do
          expect(book).not_to be_valid
          expect(book.errors[:serial_number]).to eq(["has already been taken"])
        end
      end
    end
  end

  describe ".not_deleted" do
    subject(:not_deleted_books) { Book.not_deleted }

    let!(:book) { create(:book) }
    let!(:deleted_book) { create(:book, :deleted) }

    it "returns only books that have not been soft-deleted" do
      expect(not_deleted_books).to eq([book])
    end
  end

  describe "#soft_delete!" do
    subject(:soft_delete) { book.soft_delete! }

    let(:book) { create(:book) }

    it "marks the book as deleted and keeps the record", :aggregate_failures do
      soft_delete

      expect(book.reload.deleted_at).to be_within(1.second).of(Time.current)
      expect(Book.not_deleted).to be_empty
    end

    context "when the book is out" do
      let!(:loan) { create(:loan, book:) }

      it "raises a conflict and keeps the book in the catalogue", :aggregate_failures do
        expect { soft_delete }.to raise_error(Book::Conflict, "Book is borrowed and cannot be deleted")
        expect(book.reload.deleted_at).to be_nil
      end
    end
  end

  describe "#current_loan" do
    subject(:current_loan) { book.current_loan }

    let(:book) { create(:book) }
    let!(:returned_loan) { create(:loan, :returned, book:) }

    context "when every loan has been returned" do
      it { is_expected.to be_nil }
    end

    context "when the book is out" do
      let!(:loan) { create(:loan, book:, borrowed_at: 1.hour.ago) }

      it "is the loan that has not been returned yet" do
        expect(current_loan).to eq(loan)
      end
    end
  end

  describe "#borrow!" do
    subject(:borrow) { book.borrow!(by: user) }

    let(:book) { create(:book, deleted_at:) }
    let(:deleted_at) { nil }
    let(:user) { create(:user) }

    around { |example| freeze_time { example.run } }

    context "when the book is available" do
      it "lends it to the user from now for 30 days", :aggregate_failures do
        loan = borrow

        expect(loan).to be_persisted
        expect(loan).to have_attributes(
          book:, user:, borrowed_at: Time.current, due_at: 30.days.from_now, returned_at: nil
        )
        expect(book.current_loan).to eq(loan)
      end
    end

    context "when the book is already borrowed" do
      let!(:current_loan) { create(:loan, book:) }

      it "raises a conflict and lends nothing", :aggregate_failures do
        expect { borrow }.to raise_error(Book::Conflict, "Book is already borrowed")
        expect(book.loans.reload).to eq([current_loan])
      end
    end

    context "when the book has been deleted" do
      let(:deleted_at) { 1.minute.ago }

      it "raises a conflict and lends nothing", :aggregate_failures do
        expect { borrow }.to raise_error(Book::Conflict, "Book is deleted")
        expect(book.loans.reload).to be_empty
      end
    end
  end

  describe "#return_book!" do
    subject(:return_book) { book.return_book! }

    let(:book) { create(:book) }

    around { |example| freeze_time { example.run } }

    context "when the book is out" do
      let!(:loan) { create(:loan, book:) }

      it "closes its current loan now", :aggregate_failures do
        expect(return_book).to eq(loan)
        expect(loan.reload.returned_at).to eq(Time.current)
        expect(book.current_loan).to be_nil
      end
    end

    context "when the book is not borrowed" do
      let!(:returned_loan) { create(:loan, :returned, book:) }

      it "raises a conflict" do
        expect { return_book }.to raise_error(Book::Conflict, "Book is not borrowed")
      end
    end
  end
end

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
end

require "rails_helper"

RSpec.describe Book, type: :model do
  it "has a valid factory" do
    expect(build(:book)).to be_valid
  end

  describe "presence" do
    %i[serial_number title author].each do |attribute|
      it "requires #{attribute}", :aggregate_failures do
        book = build(:book, attribute => " ")

        expect(book).not_to be_valid
        expect(book.errors[attribute]).to eq(["can't be blank"])
      end
    end
  end

  describe "serial_number format" do
    %w[000001 004521 999999].each do |serial_number|
      it "accepts #{serial_number}" do
        expect(build(:book, serial_number:)).to be_valid
      end
    end

    ["12345", "1234567", "12a456", "-12345", " 004521"].each do |serial_number|
      it "rejects #{serial_number.inspect}", :aggregate_failures do
        book = build(:book, serial_number:)

        expect(book).not_to be_valid
        expect(book.errors[:serial_number]).to eq(["must be exactly 6 digits"])
      end
    end
  end

  describe "serial_number uniqueness" do
    it "rejects a number used by another book", :aggregate_failures do
      create(:book, serial_number: "004521")
      book = build(:book, serial_number: "004521")

      expect(book).not_to be_valid
      expect(book.errors[:serial_number]).to eq(["has already been taken"])
    end

    it "rejects the number of a soft-deleted book, as numbers are never reused", :aggregate_failures do
      create(:book, :deleted, serial_number: "004521")
      book = build(:book, serial_number: "004521")

      expect(book).not_to be_valid
      expect(book.errors[:serial_number]).to eq(["has already been taken"])
    end
  end

  describe ".not_deleted" do
    it "returns only books that have not been soft-deleted" do
      book = create(:book)
      create(:book, :deleted)

      expect(Book.not_deleted).to eq([book])
    end
  end

  describe "#soft_delete!" do
    it "marks the book as deleted and keeps the record", :aggregate_failures do
      book = create(:book)

      book.soft_delete!

      expect(book.reload.deleted_at).to be_within(1.second).of(Time.current)
      expect(Book.not_deleted).to be_empty
    end
  end

  describe "#current_loan" do
    let(:book) { create(:book) }

    it "is the loan that has not been returned yet" do
      create(:loan, :returned, book:)
      loan = create(:loan, book:, borrowed_at: 1.hour.ago)

      expect(book.current_loan).to eq(loan)
    end

    it "is nil when every loan has been returned" do
      create(:loan, :returned, book:)

      expect(book.current_loan).to be_nil
    end
  end
end

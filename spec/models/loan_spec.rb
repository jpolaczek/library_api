require "rails_helper"

RSpec.describe Loan, type: :model do
  it "has a valid factory" do
    expect(build(:loan)).to be_valid
  end

  describe "required fields" do
    %i[book user].each do |association|
      it "requires #{association}", :aggregate_failures do
        loan = build(:loan, association => nil)

        expect(loan).not_to be_valid
        expect(loan.errors[association]).to eq(["must exist"])
      end
    end

    it "requires borrowed_at", :aggregate_failures do
      loan = build(:loan, borrowed_at: nil)

      expect(loan).not_to be_valid
      expect(loan.errors[:borrowed_at]).to eq(["can't be blank"])
    end
  end

  describe "returned_at" do
    it "accepts the moment the book was borrowed" do
      time = Time.current

      expect(build(:loan, borrowed_at: time, returned_at: time)).to be_valid
    end

    it "rejects a moment before the book was borrowed", :aggregate_failures do
      loan = build(:loan, borrowed_at: 1.day.ago, returned_at: 2.days.ago)

      expect(loan).not_to be_valid
      expect(loan.errors[:returned_at]).to eq(["can't be before borrowed_at"])
    end
  end

  describe "one user at a time" do
    let(:book) { create(:book) }

    it "rejects a second not-returned loan of the same book", :aggregate_failures do
      create(:loan, book:)
      loan = build(:loan, book:)

      expect(loan).not_to be_valid
      expect(loan.errors[:book]).to eq(["is already borrowed"])
    end

    it "allows borrowing a book again after it was returned" do
      create(:loan, :returned, book:)

      expect(build(:loan, book:)).to be_valid
    end

    it "does not limit returned loans, which are history" do
      create(:loan, book:, borrowed_at: 1.hour.ago)

      expect(build(:loan, :returned, book:)).to be_valid
    end
  end

  describe ".not_returned" do
    it "returns only loans whose book is still out" do
      loan = create(:loan)
      create(:loan, :returned)

      expect(Loan.not_returned).to eq([loan])
    end
  end
end

require "rails_helper"

RSpec.describe Loan, type: :model do
  it "has a valid factory" do
    expect(build(:loan)).to be_valid
  end

  describe "validations" do
    subject(:loan) { build(:loan, book:, user:, borrowed_at:, due_at:, returned_at:) }

    let(:book) { create(:book) }
    let(:user) { create(:user) }
    let(:borrowed_at) { 2.days.ago }
    let(:due_at) { 28.days.from_now }
    let(:returned_at) { nil }

    it { is_expected.to be_valid }

    { book: "must exist", user: "must exist", borrowed_at: "can't be blank", due_at: "can't be blank" }.each do |attribute, message|
      context "without #{attribute}" do
        let(attribute) { nil }

        it "is invalid", :aggregate_failures do
          expect(loan).not_to be_valid
          expect(loan.errors[attribute]).to eq([message])
        end
      end
    end

    context "when returned the moment it was borrowed" do
      let(:returned_at) { borrowed_at }

      it { is_expected.to be_valid }
    end

    context "when returned before it was borrowed" do
      let(:returned_at) { borrowed_at - 1.second }

      it "is invalid", :aggregate_failures do
        expect(loan).not_to be_valid
        expect(loan.errors[:returned_at]).to eq(["can't be before borrowed_at"])
      end
    end

    context "when the book has another loan" do
      let!(:other_loan) { create(:loan, book:, borrowed_at: 10.days.ago, returned_at: other_loan_returned_at) }

      context "that is not returned" do
        let(:other_loan_returned_at) { nil }

        it "is invalid, as a book is out with one user at a time", :aggregate_failures do
          expect(loan).not_to be_valid
          expect(loan.errors[:book]).to eq(["is already borrowed"])
        end

        context "and this loan was returned before that one started, as history" do
          let(:borrowed_at) { 20.days.ago }
          let(:returned_at) { 15.days.ago }

          it { is_expected.to be_valid }
        end
      end

      context "that has been returned" do
        let(:other_loan_returned_at) { 5.days.ago }

        it { is_expected.to be_valid }
      end
    end
  end

  describe ".not_returned" do
    subject(:not_returned_loans) { Loan.not_returned }

    let!(:loan) { create(:loan) }
    let!(:returned_loan) { create(:loan, :returned) }

    it "returns only loans whose book is still out" do
      expect(not_returned_loans).to eq([loan])
    end
  end
end

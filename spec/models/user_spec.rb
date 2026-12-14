require "rails_helper"

RSpec.describe User, type: :model do
  it "has a valid factory" do
    expect(build(:user)).to be_valid
  end

  describe "presence" do
    %i[card_number name email].each do |attribute|
      it "requires #{attribute}", :aggregate_failures do
        user = build(:user, attribute => " ")

        expect(user).not_to be_valid
        expect(user.errors[attribute]).to eq(["can't be blank"])
      end
    end
  end

  describe "card_number format" do
    it "accepts six digits, including leading zeros" do
      expect(build(:user, card_number: "000123")).to be_valid
    end

    ["12345", "1234567", "12a456"].each do |card_number|
      it "rejects #{card_number.inspect}", :aggregate_failures do
        user = build(:user, card_number:)

        expect(user).not_to be_valid
        expect(user.errors[:card_number]).to eq(["must be exactly 6 digits"])
      end
    end
  end

  describe "card_number uniqueness" do
    it "rejects a number used by another user", :aggregate_failures do
      create(:user, card_number: "000123")
      user = build(:user, card_number: "000123")

      expect(user).not_to be_valid
      expect(user.errors[:card_number]).to eq(["has already been taken"])
    end
  end

  describe "email" do
    it "is stored stripped and lowercased" do
      user = create(:user, email: "  Anna.Kowalska@Example.COM ")

      expect(user.reload.email).to eq("anna.kowalska@example.com")
    end

    ["anna", "anna@", "@example.com", "anna kowalska@example.com"].each do |email|
      it "rejects #{email.inspect}", :aggregate_failures do
        user = build(:user, email:)

        expect(user).not_to be_valid
        expect(user.errors[:email]).to eq(["is invalid"])
      end
    end

    it "rejects an address used by another user, regardless of case", :aggregate_failures do
      create(:user, email: "anna@example.com")
      user = build(:user, email: "ANNA@example.com")

      expect(user).not_to be_valid
      expect(user.errors[:email]).to eq(["has already been taken"])
    end
  end
end

require "rails_helper"

RSpec.describe User, type: :model do
  it "has a valid factory" do
    expect(build(:user)).to be_valid
  end

  describe "validations" do
    subject(:user) { build(:user, card_number:, name:, email:) }

    let(:card_number) { "000123" }
    let(:name) { "Anna Kowalska" }
    let(:email) { "anna@example.com" }

    it { is_expected.to be_valid }

    %i[card_number name email].each do |attribute|
      context "without #{attribute}" do
        let(attribute) { " " }

        it "is invalid", :aggregate_failures do
          expect(user).not_to be_valid
          expect(user.errors[attribute]).to eq(["can't be blank"])
        end
      end
    end

    ["12345", "1234567", "12a456"].each do |malformed|
      context "with card_number #{malformed.inspect}" do
        let(:card_number) { malformed }

        it "is invalid", :aggregate_failures do
          expect(user).not_to be_valid
          expect(user.errors[:card_number]).to eq(["must be exactly 6 digits"])
        end
      end
    end

    context "when another user has the same card_number" do
      let!(:other_user) { create(:user, card_number:) }

      it "is invalid", :aggregate_failures do
        expect(user).not_to be_valid
        expect(user.errors[:card_number]).to eq(["has already been taken"])
      end
    end

    ["anna", "anna@", "@example.com", "anna kowalska@example.com"].each do |malformed|
      context "with email #{malformed.inspect}" do
        let(:email) { malformed }

        it "is invalid", :aggregate_failures do
          expect(user).not_to be_valid
          expect(user.errors[:email]).to eq(["is invalid"])
        end
      end
    end

    context "when another user has the same email in a different case" do
      let(:email) { "ANNA@Example.com" }
      let!(:other_user) { create(:user, email: "anna@example.com") }

      it "is invalid", :aggregate_failures do
        expect(user).not_to be_valid
        expect(user.errors[:email]).to eq(["has already been taken"])
      end
    end
  end

  describe "email normalization" do
    subject(:user) { create(:user, email:) }

    let(:email) { "  Anna.Kowalska@Example.COM " }

    it "stores the email stripped and lowercased" do
      expect(user.reload.email).to eq("anna.kowalska@example.com")
    end
  end
end

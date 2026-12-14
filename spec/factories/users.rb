FactoryBot.define do
  factory :user do
    sequence(:card_number) { |n| format("%06d", n) }
    name { "Anna Kowalska" }
    sequence(:email) { |n| "user#{n}@example.com" }
  end
end

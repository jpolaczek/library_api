FactoryBot.define do
  factory :user do
    # From 100000 up, so generated numbers never clash with the low numbers
    # written out in specs (e.g. "000123").
    sequence(:card_number, 100_000, &:to_s)
    name { "Anna Kowalska" }
    sequence(:email) { |n| "user#{n}@example.com" }
  end
end

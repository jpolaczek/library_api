FactoryBot.define do
  factory :book do
    # From 100000 up, so generated numbers never clash with the low numbers
    # written out in specs (e.g. "004521").
    sequence(:serial_number, 100_000, &:to_s)
    title { "Solaris" }
    author { "Stanisław Lem" }

    trait :deleted do
      deleted_at { 1.day.ago }
    end
  end
end

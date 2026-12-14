FactoryBot.define do
  factory :book do
    sequence(:serial_number) { |n| format("%06d", n) }
    title { "Solaris" }
    author { "Stanisław Lem" }

    trait :deleted do
      deleted_at { 1.day.ago }
    end
  end
end

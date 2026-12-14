FactoryBot.define do
  factory :loan do
    book
    user
    borrowed_at { 2.days.ago }

    trait :returned do
      returned_at { 1.day.ago }
    end
  end
end

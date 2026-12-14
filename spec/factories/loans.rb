FactoryBot.define do
  factory :loan do
    book
    user
    borrowed_at { 2.days.ago }
    due_at { borrowed_at + Loan::DURATION }

    trait :returned do
      returned_at { 1.day.ago }
    end
  end
end

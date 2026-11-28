FactoryBot.define do
  factory :employee do
    first_name { "Asha" }
    last_name { "Rao" }
    sequence(:email) { |n| "asha.rao.#{n}@example.com" }
    job_title { "Software Engineer" }
    country_code { "IN" }
    salary { "2400000.00" }
    employment_type { "full_time" }
    hire_date { Date.new(2021, 4, 12) }

    trait :terminated do
      status { "terminated" }
      terminated_on { Date.new(2024, 1, 31) }
    end
  end
end

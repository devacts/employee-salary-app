require "rails_helper"

RSpec.describe "POST /api/v1/employees", type: :request do
  around { |example| travel_to(Time.utc(2026, 11, 28, 8, 30)) { example.run } }

  # The request body from api.md §3.3.
  let(:attributes) do
    {
      first_name: "Asha",
      last_name: "Rao",
      email: "Asha.Rao@Example.com",
      job_title: "Senior Software Engineer",
      country_code: "IN",
      salary: "2400000.50",
      employment_type: "full_time",
      hire_date: "2021-04-12"
    }
  end

  def post_employee(body)
    post "/api/v1/employees", params: body, as: :json
  end

  def expect_validation_failed(details)
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq(
      "error" => {
        "code" => "validation_failed",
        "message" => "Employee could not be saved",
        "details" => details
      }
    )
  end

  # api.md §1: `details` is present only for field-level errors.
  def expect_bad_request
    expect(response).to have_http_status(:bad_request)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to match(
      "error" => { "code" => "bad_request", "message" => a_string_matching(/\S/) }
    )
  end

  describe "with valid attributes" do
    it "EMP-CREATE-01: creates the employee and responds 201 with its representation and location" do
      expect { post_employee(employee: attributes) }.to change(Employee, :count).by(1)

      employee = Employee.sole
      expect(response).to have_http_status(:created)
      expect(response.media_type).to eq("application/json")
      expect(response.headers["Location"]).to eq("/api/v1/employees/#{employee.id}")
      expect(response.parsed_body).to eq(
        "data" => {
          "id" => employee.id,
          "first_name" => "Asha",
          "last_name" => "Rao",
          "full_name" => "Asha Rao",
          "email" => "asha.rao@example.com",
          "job_title" => "Senior Software Engineer",
          "department" => "Engineering",
          "country_code" => "IN",
          "salary" => { "amount" => "2400000.50", "currency" => "INR" },
          "employment_type" => "full_time",
          "hire_date" => "2021-04-12",
          "status" => "active",
          "terminated_on" => nil,
          "created_at" => "2026-11-28T08:30:00Z",
          "updated_at" => "2026-11-28T08:30:00Z"
        }
      )
      expect(employee).to have_attributes(
        email: "asha.rao@example.com",
        department: "Engineering",
        salary_minor: 240_000_050,
        status: "active"
      )
    end

    it "EMP-CREATE-01: ignores read-only attributes, so the new employee is active" do
      read_only = {
        id: 999_999,
        status: "terminated",
        terminated_on: "2024-01-31",
        department: "Sales",
        salary_minor: 1,
        created_at: "2000-01-01T00:00:00Z"
      }

      expect { post_employee(employee: attributes.merge(read_only)) }.to change(Employee, :count).by(1)

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.fetch("data")).to include(
        "status" => "active",
        "terminated_on" => nil,
        "department" => "Engineering",
        "salary" => { "amount" => "2400000.50", "currency" => "INR" },
        "created_at" => "2026-11-28T08:30:00Z"
      )
      expect(Employee.sole.id).not_to eq(999_999)
    end
  end

  describe "with invalid attributes" do
    it "EMP-CREATE-02: reports every missing required field" do
      blank = attributes.transform_values { "" }

      expect { post_employee(employee: blank) }.not_to change(Employee, :count)

      expect_validation_failed(attributes.keys.to_h { |field| [ field.to_s, [ "can't be blank" ] ] })
    end

    it "EMP-CREATE-03, EMP-CREATE-04, EMP-CREATE-06: reports every invalid field together" do
      create(:employee, email: "asha.rao@example.com")
      invalid = attributes.merge(email: "ASHA.RAO@example.com", salary: "2400000.505", hire_date: "2026-11-29")

      expect { post_employee(employee: invalid) }.not_to change(Employee, :count)

      expect_validation_failed(
        "email" => [ "has already been taken" ],
        "salary" => [ "must have at most 2 decimal places" ],
        "hire_date" => [ "can't be in the future" ]
      )
    end

    [ 2_400_000.5, 2_400_000 ].each do |number|
      it "EMP-CREATE-03: rejects the salary #{number} sent as a JSON number" do
        expect { post_employee(employee: attributes.merge(salary: number)) }.not_to change(Employee, :count)

        expect_validation_failed("salary" => [ "must be a decimal string" ])
      end
    end

    it "api.md §3.3: reports only the country when the salary can't be checked against a currency" do
      invalid = attributes.merge(country_code: "ZZ", salary: "abc")

      expect { post_employee(employee: invalid) }.not_to change(Employee, :count)

      expect_validation_failed("country_code" => [ "is not included in the list" ])
    end

    # Two simultaneous creates can both pass the uniqueness validation; the unique index stops one.
    it "EMP-CREATE-04: reports the email as taken when the unique index rejects the insert" do
      allow_any_instance_of(Employee).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique)

      post_employee(employee: attributes)

      expect_validation_failed("email" => [ "has already been taken" ])
    end
  end

  describe "with a bad request body" do
    it "api.md §3.3: responds 400 when the employee root key is missing" do
      expect { post_employee(attributes) }.not_to change(Employee, :count)

      expect_bad_request
    end

    it "api.md §3.3: responds 400 when employee is not an object" do
      expect { post_employee(employee: "Asha Rao") }.not_to change(Employee, :count)

      expect_bad_request
    end

    it "api.md §1: responds 400 for malformed JSON" do
      malformed = -> { post "/api/v1/employees", params: '{"employee": {', headers: { "CONTENT_TYPE" => "application/json" } }

      expect(&malformed).not_to change(Employee, :count)

      expect_bad_request
    end
  end
end

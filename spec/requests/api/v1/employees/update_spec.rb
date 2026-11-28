require "rails_helper"

RSpec.describe "PATCH /api/v1/employees/:id", type: :request do
  around { |example| travel_to(Time.utc(2026, 11, 28, 8, 30)) { example.run } }

  let!(:employee) do
    create(
      :employee,
      first_name: "Asha",
      last_name: "Rao",
      email: "asha.rao@example.com",
      job_title: "Software Engineer",
      country_code: "IN",
      salary: "2400000.00",
      created_at: Time.utc(2026, 11, 1, 9, 0),
      updated_at: Time.utc(2026, 11, 1, 9, 0)
    )
  end

  def patch_employee(body, id = employee.id)
    patch "/api/v1/employees/#{id}", params: body, as: :json
  end

  # Every stored attribute, including updated_at.
  def expect_no_change(&request)
    expect(&request).not_to change { employee.reload.attributes }
  end

  describe "an active employee" do
    it "EMP-UPDATE-01: changes only the attributes sent and responds 200 with the employee" do
      patch_employee(employee: { job_title: "Product Designer", salary: "2750000.50" })

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(response.parsed_body).to eq(
        "data" => {
          "id" => employee.id,
          "first_name" => "Asha",
          "last_name" => "Rao",
          "full_name" => "Asha Rao",
          "email" => "asha.rao@example.com",
          "job_title" => "Product Designer",
          "department" => "Design",
          "country_code" => "IN",
          "salary" => { "amount" => "2750000.50", "currency" => "INR" },
          "employment_type" => "full_time",
          "hire_date" => "2021-04-12",
          "status" => "active",
          "terminated_on" => nil,
          "created_at" => "2026-11-01T09:00:00Z",
          "updated_at" => "2026-11-28T08:30:00Z"
        }
      )
      expect(employee.reload).to have_attributes(
        job_title: "Product Designer",
        department: "Design",
        salary_minor: 275_000_050,
        updated_at: Time.utc(2026, 11, 28, 8, 30)
      )
    end

    it "EMP-UPDATE-01: accepts PUT as an alias for PATCH" do
      put "/api/v1/employees/#{employee.id}", params: { employee: { first_name: "Anika" } }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("data")).to include("first_name" => "Anika", "last_name" => "Rao")
      expect(employee.reload.first_name).to eq("Anika")
    end

    it "EMP-UPDATE-02: reports blank and null values per field" do
      expect_no_change { patch_employee(employee: { first_name: "", salary: nil }) }

      expect_employee_validation_failed(
        "first_name" => [ "can't be blank" ],
        "salary" => [ "can't be blank" ]
      )
    end

    it "EMP-UPDATE-02: reports every invalid field together" do
      create(:employee, email: "ben.rao@example.com")
      invalid = { email: "BEN.RAO@example.com", salary: "2400000.505", hire_date: "2026-11-29" }

      expect_no_change { patch_employee(employee: invalid) }

      expect_employee_validation_failed(
        "email" => [ "has already been taken" ],
        "salary" => [ "must have at most 2 decimal places" ],
        "hire_date" => [ "can't be in the future" ]
      )
    end

    it "EMP-UPDATE-02: rejects a salary sent as a JSON number" do
      expect_no_change { patch_employee(employee: { salary: 2_750_000.5 }) }

      expect_employee_validation_failed("salary" => [ "must be a decimal string" ])
    end

    it "EMP-UPDATE-02: parses a salary sent alone in the employee's current currency" do
      employee.update!(country_code: "JP", salary: "5000000")

      expect_no_change { patch_employee(employee: { salary: "6000000.5" }) }

      expect_employee_validation_failed("salary" => [ "must have at most 0 decimal places" ])
    end

    it "EMP-UPDATE-02: accepts the employee's own email re-sent in another case" do
      patch_employee(employee: { email: "Asha.Rao@Example.com" })

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig("data", "email")).to eq("asha.rao@example.com")
    end

    # Two simultaneous requests can both pass the uniqueness validation; the unique index stops one.
    it "EMP-UPDATE-02: reports the email as taken when the unique index rejects the update" do
      allow_any_instance_of(Employee).to receive(:update!).and_raise(ActiveRecord::RecordNotUnique)

      patch_employee(employee: { email: "ben.rao@example.com" })

      expect_employee_validation_failed("email" => [ "has already been taken" ])
    end

    it "EMP-UPDATE-04: ignores status, terminated_on and department" do
      patch_employee(
        employee: { first_name: "Anika", status: "terminated", terminated_on: "2026-11-28", department: "Sales" }
      )

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("data")).to include(
        "first_name" => "Anika",
        "status" => "active",
        "terminated_on" => nil,
        "department" => "Engineering"
      )
      expect(employee.reload).to have_attributes(status: "active", terminated_on: nil, department: "Engineering")
    end

    it "EMP-UPDATE-04: responds 400 when only read-only attributes are sent" do
      expect_no_change { patch_employee(employee: { status: "terminated", terminated_on: "2026-11-28" }) }

      expect_error_envelope(:bad_request, "bad_request")
    end

    it "EMP-UPDATE-05: rejects a country change without a salary" do
      expect_no_change { patch_employee(employee: { country_code: "US" }) }

      expect_employee_validation_failed("salary" => [ "must be provided when country changes" ])
    end

    it "EMP-UPDATE-05: changes country when a salary is sent, parsed in the new currency" do
      patch_employee(employee: { country_code: "JP", salary: "5000000" })

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("data")).to include(
        "country_code" => "JP",
        "salary" => { "amount" => "5000000", "currency" => "JPY" }
      )
      expect(employee.reload).to have_attributes(country_code: "JP", salary_minor: 5_000_000)
    end
  end

  describe "a terminated employee" do
    before { employee.update!(status: "terminated", terminated_on: Date.new(2024, 1, 31)) }

    it "EMP-UPDATE-03: responds 422 employee_terminated and changes nothing" do
      expect_no_change { patch_employee(employee: { first_name: "Anika", salary: "2750000.00" }) }

      expect_error_envelope(:unprocessable_content, "employee_terminated")
    end

    it "EMP-UPDATE-03: responds employee_terminated even when the attributes are invalid" do
      expect_no_change { patch_employee(employee: { email: "not-an-email", salary: "abc" }) }

      expect_error_envelope(:unprocessable_content, "employee_terminated")
    end
  end

  describe "a bad request" do
    it "api.md §3.4: responds 400 for an empty employee object" do
      expect_no_change { patch_employee(employee: {}) }

      expect_error_envelope(:bad_request, "bad_request")
    end

    it "api.md §3.4: responds 400 when the employee root key is missing" do
      expect_no_change { patch_employee(first_name: "Anika") }

      expect_error_envelope(:bad_request, "bad_request")
    end

    it "api.md §3.4: responds 404 not_found for an unknown id" do
      expect_no_change { patch_employee({ employee: { first_name: "Anika" } }, employee.id + 1) }

      expect_error_envelope(:not_found, "not_found")
    end
  end
end

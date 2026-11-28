require "rails_helper"

RSpec.describe "GET /api/v1/employees/:id", type: :request do
  # api.md §1: `details` is present only for field-level errors.
  def expect_not_found_envelope
    expect(response).to have_http_status(:not_found)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to match(
      "error" => { "code" => "not_found", "message" => a_string_matching(/\S/) }
    )
  end

  it "EMP-VIEW-01: returns every field of the employee, with salary as a decimal string" do
    employee = create(
      :employee,
      first_name: "Asha",
      last_name: "Rao",
      email: "asha.rao.42@example.com",
      job_title: "Senior Software Engineer",
      country_code: "IN",
      salary: "2400000.50",
      employment_type: "full_time",
      hire_date: Date.new(2021, 4, 12),
      created_at: Time.utc(2026, 11, 27, 8, 30, 0, 123_456),
      updated_at: Time.utc(2026, 11, 28, 17, 5, 9, 987_654)
    )

    get "/api/v1/employees/#{employee.id}"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq(
      "data" => {
        "id" => employee.id,
        "first_name" => "Asha",
        "last_name" => "Rao",
        "full_name" => "Asha Rao",
        "email" => "asha.rao.42@example.com",
        "job_title" => "Senior Software Engineer",
        "department" => "Engineering",
        "country_code" => "IN",
        "salary" => { "amount" => "2400000.50", "currency" => "INR" },
        "employment_type" => "full_time",
        "hire_date" => "2021-04-12",
        "status" => "active",
        "terminated_on" => nil,
        "created_at" => "2026-11-27T08:30:00Z",
        "updated_at" => "2026-11-28T17:05:09Z"
      }
    )
  end

  it "EMP-VIEW-01: formats the salary with the currency's exponent (JPY has no decimals)" do
    employee = create(:employee, country_code: "JP", salary: "1500000")

    get "/api/v1/employees/#{employee.id}"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig("data", "salary")).to eq("amount" => "1500000", "currency" => "JPY")
  end

  it "EMP-VIEW-01: returns a terminated employee with its termination date" do
    employee = create(:employee, :terminated)

    get "/api/v1/employees/#{employee.id}"

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("data")).to include(
      "id" => employee.id,
      "status" => "terminated",
      "terminated_on" => "2024-01-31"
    )
  end

  it "EMP-VIEW-02: responds 404 not_found for an unknown id" do
    employee = create(:employee)

    get "/api/v1/employees/#{employee.id + 1}"

    expect_not_found_envelope
  end

  it "EMP-VIEW-02: responds 404 not_found for a non-numeric id" do
    get "/api/v1/employees/abc"

    expect_not_found_envelope
  end

  it "EMP-VIEW-02: responds 404 not_found for an existing id followed by other characters" do
    employee = create(:employee)

    get "/api/v1/employees/#{employee.id}abc"

    expect_not_found_envelope
  end
end

require "rails_helper"

RSpec.describe "DELETE /api/v1/employees/:id", type: :request do
  around { |example| travel_to(Time.utc(2026, 11, 28, 23, 59, 30)) { example.run } }

  let!(:employee) do
    create(
      :employee,
      first_name: "Asha",
      last_name: "Rao",
      email: "asha.rao@example.com",
      job_title: "Software Engineer",
      country_code: "IN",
      salary: "2400000.00",
      employment_type: "full_time",
      hire_date: Date.new(2021, 4, 12),
      created_at: Time.utc(2026, 11, 1, 9, 0),
      updated_at: Time.utc(2026, 11, 1, 9, 0)
    )
  end

  def terminate(id = employee.id)
    delete "/api/v1/employees/#{id}"
  end

  # Every stored attribute, including terminated_on and updated_at.
  def expect_no_change(&request)
    expect(&request).not_to change { employee.reload.attributes }
  end

  it "EMP-TERM-02: terminates the employee today, keeps the record and responds 200 with it" do
    expect { terminate }.not_to change(Employee, :count)

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq(
      "data" => {
        "id" => employee.id,
        "first_name" => "Asha",
        "last_name" => "Rao",
        "full_name" => "Asha Rao",
        "email" => "asha.rao@example.com",
        "job_title" => "Software Engineer",
        "department" => "Engineering",
        "country_code" => "IN",
        "salary" => { "amount" => "2400000.00", "currency" => "INR" },
        "employment_type" => "full_time",
        "hire_date" => "2021-04-12",
        "status" => "terminated",
        "terminated_on" => "2026-11-28",
        "created_at" => "2026-11-01T09:00:00Z",
        "updated_at" => "2026-11-28T23:59:30Z"
      }
    )
    expect(employee.reload).to have_attributes(status: "terminated", terminated_on: Date.new(2026, 11, 28))
  end

  it "EMP-TERM-03: responds 422 already_terminated and keeps the original termination date" do
    employee.update!(status: "terminated", terminated_on: Date.new(2024, 1, 31))

    expect_no_change { terminate }

    expect_error_envelope(:unprocessable_content, "already_terminated")
    expect(employee.reload.terminated_on).to eq(Date.new(2024, 1, 31))
  end

  it "EMP-TERM-05: responds 422 validation_failed when today is before the hire date" do
    employee.update_columns(hire_date: Date.new(2026, 12, 1)) # bad data, bypassing validations

    expect_no_change { terminate }

    expect_error_envelope(:unprocessable_content, "validation_failed", details: be_present)
  end

  it "api.md §3.5: responds 404 not_found for an unknown id" do
    expect_no_change { terminate(employee.id + 1) }

    expect_error_envelope(:not_found, "not_found")
  end
end

require "rails_helper"

RSpec.describe "GET /api/v1/employees", type: :request do
  def list(params = {})
    get "/api/v1/employees", params: params
  end

  def listed_ids
    expect(response).to have_http_status(:ok)
    response.parsed_body.fetch("data").pluck("id")
  end

  def meta
    response.parsed_body.fetch("meta")
  end

  it "EMP-LIST-01: returns the first 25 of 30 active employees by name, with two pages" do
    # Created in reverse, so id order can't pass for name order.
    30.downto(1) { |n| create(:employee, first_name: "Asha", last_name: format("Rao%02d", n)) }

    list

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("data").pluck("last_name")).to eq((1..25).map { |n| format("Rao%02d", n) })
    expect(meta).to eq("page" => 1, "per_page" => 25, "total_count" => 30, "total_pages" => 2)
  end

  it "EMP-LIST-01: returns each employee in the full representation" do
    employee = create(
      :employee,
      first_name: "Asha",
      last_name: "Rao",
      email: "asha.rao@example.com",
      job_title: "Software Engineer",
      country_code: "IN",
      salary: "2400000.50",
      employment_type: "full_time",
      hire_date: Date.new(2021, 4, 12),
      created_at: Time.utc(2026, 11, 27, 8, 30),
      updated_at: Time.utc(2026, 11, 28, 9, 45)
    )

    list

    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq(
      "data" => [
        {
          "id" => employee.id,
          "first_name" => "Asha",
          "last_name" => "Rao",
          "full_name" => "Asha Rao",
          "email" => "asha.rao@example.com",
          "job_title" => "Software Engineer",
          "department" => "Engineering",
          "country_code" => "IN",
          "salary" => { "amount" => "2400000.50", "currency" => "INR" },
          "employment_type" => "full_time",
          "hire_date" => "2021-04-12",
          "status" => "active",
          "terminated_on" => nil,
          "created_at" => "2026-11-27T08:30:00Z",
          "updated_at" => "2026-11-28T09:45:00Z"
        }
      ],
      "meta" => { "page" => 1, "per_page" => 25, "total_count" => 1, "total_pages" => 1 }
    )
  end

  it "EMP-LIST-01: returns empty data and valid meta when there are no employees" do
    list

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq(
      "data" => [],
      "meta" => { "page" => 1, "per_page" => 25, "total_count" => 0, "total_pages" => 0 }
    )
  end

  it "EMP-LIST-02: searches by name, ignoring case" do
    asha = create(:employee, first_name: "Asha", last_name: "Rao", email: "asha@example.com")
    create(:employee, first_name: "Ben", last_name: "Rao", email: "ben@example.com")

    list(q: "asha")

    expect(listed_ids).to eq([ asha.id ])
    expect(meta).to include("total_count" => 1)
  end

  it "EMP-LIST-03: filters by country" do
    indian = create(:employee, country_code: "IN")
    create(:employee, country_code: "US")

    list(country_code: "IN")

    expect(listed_ids).to eq([ indian.id ])
  end

  it "EMP-LIST-04: applies the country and job title filters together" do
    match = create(:employee, country_code: "IN", job_title: "QA Engineer")
    create(:employee, country_code: "US", job_title: "QA Engineer")
    create(:employee, country_code: "IN", job_title: "Product Manager")

    list(country_code: "IN", job_title: "QA Engineer")

    expect(listed_ids).to eq([ match.id ])
  end

  it "EMP-LIST-05: shows active employees by default and terminated ones on request" do
    active = create(:employee)
    terminated = create(:employee, :terminated)

    list
    expect(listed_ids).to eq([ active.id ])

    list(status: "terminated")
    expect(listed_ids).to eq([ terminated.id ])
  end

  it "EMP-LIST-06: returns at most 100 employees for per_page=500" do
    create_list(:employee, 101)

    list(per_page: "500")

    expect(listed_ids.size).to eq(100)
    expect(meta).to eq("page" => 1, "per_page" => 100, "total_count" => 101, "total_pages" => 2)
  end

  it "EMP-LIST-09: sorts by salary when a country is given" do
    low = create(:employee, salary: "900.00")
    high = create(:employee, salary: "25000.00")

    list(sort: "-salary", country_code: "IN")

    expect(listed_ids).to eq([ high.id, low.id ])
  end

  it "EMP-LIST-09: responds 400 invalid_param to a salary sort without a country" do
    list(sort: "salary")

    expect_error_envelope(:bad_request, "invalid_param", details: { "sort" => be_present })
  end

  it "api.md §3.1: ignores unknown query parameters" do
    employee = create(:employee)

    list(department: "Sales", salary_minor: "1", unknown: [ "x" ])

    expect(listed_ids).to eq([ employee.id ])
  end

  {
    "country_code" => "ZZ",
    "job_title" => "CEO",
    "status" => "on_leave",
    "page" => "0",
    "per_page" => "0",
    "sort" => "email",
    "q" => [ "asha" ]
  }.each do |name, value|
    it "api.md §3.1: responds 400 invalid_param for #{name}=#{value.inspect}" do
      list(name => value)

      expect_error_envelope(:bad_request, "invalid_param", details: { name => be_present })
    end
  end
end

require "rails_helper"

RSpec.describe "GET /api/v1/insights/countries/:country_code", type: :request do
  def country_summary(country_code = "IN")
    get "/api/v1/insights/countries/#{country_code}"
  end

  def hire(salary, job_title: "Software Engineer", country_code: "IN")
    create(:employee, salary: salary, job_title: job_title, country_code: country_code)
  end

  def terminate_via_api(employee)
    delete "/api/v1/employees/#{employee.id}"
    expect(response).to have_http_status(:ok)
  end

  def money(amount, currency = "INR")
    { "amount" => amount, "currency" => currency }
  end

  # A job title's three figures; the country summary adds a median.
  def figures(min, max, average, currency: "INR")
    { "min" => money(min, currency), "max" => money(max, currency), "average" => money(average, currency) }
  end

  def country_figures(min, max, average, median, currency: "INR")
    figures(min, max, average, currency: currency).merge("median" => money(median, currency))
  end

  def title_row(job_title, department, headcount, salary)
    { "job_title" => job_title, "department" => department, "headcount" => headcount, "salary" => salary }
  end

  def india(headcount:, salary:, job_titles:)
    {
      "country_code" => "IN",
      "country_name" => "India",
      "currency" => "INR",
      "headcount" => headcount,
      "salary" => salary,
      "job_titles" => job_titles
    }
  end

  def empty_india
    india(
      headcount: 0,
      salary: { "min" => nil, "max" => nil, "average" => nil, "median" => nil },
      job_titles: []
    )
  end

  def expect_summary(data)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq("data" => data)
  end

  # Three active IN employees in two titles, hired out of title and salary order.
  # The Software Engineer average, 1500000.005, is a rounding tie.
  def staff_india
    {
      top_engineer: hire("2000000.01"),
      account_executive: hire("600000.50", job_title: "Account Executive"),
      engineer: hire("1000000.00")
    }
  end

  def staffed_india_summary
    india(
      headcount: 3,
      salary: country_figures("600000.50", "2000000.01", "1200000.17", "1000000.00"),
      job_titles: [
        title_row("Account Executive", "Sales", 1, figures("600000.50", "600000.50", "600000.50")),
        title_row("Software Engineer", "Engineering", 2, figures("1000000.00", "2000000.01", "1500000.00"))
      ]
    )
  end

  it "INS-CTRY-01: returns the country figures and each job title with its department" do
    staff_india
    create(:employee, :terminated, salary: "1.00", job_title: "QA Engineer")
    hire("90000.00", country_code: "US")

    country_summary

    expect_summary(staffed_india_summary)
  end

  it "INS-CTRY-01: returns JPY amounts with no decimals" do
    hire("1500001", country_code: "JP")
    hire("1500000", country_code: "JP")

    country_summary("JP")

    expect_summary(
      "country_code" => "JP",
      "country_name" => "Japan",
      "currency" => "JPY",
      "headcount" => 2,
      "salary" => country_figures("1500000", "1500001", "1500000", "1500000", currency: "JPY"),
      "job_titles" => [
        title_row("Software Engineer", "Engineering", 2,
                  figures("1500000", "1500001", "1500000", currency: "JPY"))
      ]
    )
  end

  %w[in iN].each do |country_code|
    it "api.md §4.2: accepts the country code #{country_code} case-insensitively" do
      staff_india

      country_summary(country_code)

      expect_summary(staffed_india_summary)
    end
  end

  it "INS-CTRY-04: returns headcount 0, null figures and no job titles for a country with no employees" do
    hire("90000.00", country_code: "US")

    country_summary

    expect_summary(empty_india)
  end

  it "INS-CTRY-04: returns the same empty summary when everyone in the country is terminated" do
    create(:employee, :terminated)

    country_summary

    expect_summary(empty_india)
  end

  %w[ZZ zz IND].each do |country_code|
    it "INS-CTRY-06: responds 404 country_not_supported for #{country_code}" do
      country_summary(country_code)

      expect_error_envelope(:not_found, "country_not_supported")
    end
  end

  it "INS-TITLE-03: omits titles with no active employees in the country" do
    hire("1000000.00")
    create(:employee, :terminated, job_title: "Product Designer")
    hire("90000.00", job_title: "QA Engineer", country_code: "US")

    country_summary

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig("data", "job_titles")).to eq([
      title_row("Software Engineer", "Engineering", 1, figures("1000000.00", "1000000.00", "1000000.00"))
    ])
  end

  it "EMP-TERM-04: drops an employee from every country and title figure once terminated via the API" do
    travel_to Time.utc(2026, 11, 30, 12)
    staff = staff_india

    country_summary
    expect_summary(staffed_india_summary)

    terminate_via_api(staff[:top_engineer])
    country_summary

    expect_summary(
      india(
        headcount: 2,
        salary: country_figures("600000.50", "1000000.00", "800000.25", "800000.25"),
        job_titles: [
          title_row("Account Executive", "Sales", 1, figures("600000.50", "600000.50", "600000.50")),
          title_row("Software Engineer", "Engineering", 1, figures("1000000.00", "1000000.00", "1000000.00"))
        ]
      )
    )
  end

  it "EMP-TERM-04: omits an emptied title, then shows an empty country, as the last employees are terminated" do
    travel_to Time.utc(2026, 11, 30, 12)
    staff = staff_india

    terminate_via_api(staff[:account_executive])
    country_summary

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig("data", "headcount")).to eq(2)
    expect(response.parsed_body.dig("data", "job_titles").pluck("job_title")).to eq([ "Software Engineer" ])

    terminate_via_api(staff[:top_engineer])
    terminate_via_api(staff[:engineer])
    country_summary

    expect_summary(empty_india)
  end
end

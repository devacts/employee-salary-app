require "rails_helper"

RSpec.describe "GET /api/v1/insights/countries", type: :request do
  def headcount_overview
    get "/api/v1/insights/countries"
  end

  def hire(count, country_code)
    create_list(:employee, count, country_code: country_code)
  end

  def row(country_code, country_name, currency, headcount)
    {
      "country_code" => country_code,
      "country_name" => country_name,
      "currency" => currency,
      "headcount" => headcount
    }
  end

  def expect_overview(rows, total_headcount:)
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq("data" => rows, "meta" => { "total_headcount" => total_headcount })
  end

  it "INS-HC-01: lists every supported country by active headcount descending, then code, with the total" do
    hire(1, "GB")
    hire(3, "US")
    hire(1, "DE")
    create(:employee, :terminated, country_code: "GB")
    create(:employee, :terminated, country_code: "IN")

    headcount_overview

    expect_overview(
      [
        row("US", "United States", "USD", 3),
        row("DE", "Germany", "EUR", 1),
        row("GB", "United Kingdom", "GBP", 1),
        row("AE", "United Arab Emirates", "AED", 0),
        row("AU", "Australia", "AUD", 0),
        row("CA", "Canada", "CAD", 0),
        row("IN", "India", "INR", 0),
        row("JP", "Japan", "JPY", 0),
        row("SG", "Singapore", "SGD", 0)
      ],
      total_headcount: 5
    )
  end

  it "INS-HC-01: lists every supported country with zero when there are no employees" do
    headcount_overview

    expect_overview(
      [
        row("AE", "United Arab Emirates", "AED", 0),
        row("AU", "Australia", "AUD", 0),
        row("CA", "Canada", "CAD", 0),
        row("DE", "Germany", "EUR", 0),
        row("GB", "United Kingdom", "GBP", 0),
        row("IN", "India", "INR", 0),
        row("JP", "Japan", "JPY", 0),
        row("SG", "Singapore", "SGD", 0),
        row("US", "United States", "USD", 0)
      ],
      total_headcount: 0
    )
  end

  it "EMP-TERM-04: lowers the headcount and total, and reorders, after an employee is terminated via the API" do
    travel_to Time.utc(2026, 11, 30, 12)
    leaver, _ = hire(2, "US")
    hire(1, "IN")

    headcount_overview

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("data").first(2))
      .to eq([ row("US", "United States", "USD", 2), row("IN", "India", "INR", 1) ])
    expect(response.parsed_body.fetch("meta")).to eq("total_headcount" => 3)

    delete "/api/v1/employees/#{leaver.id}"
    expect(response).to have_http_status(:ok)

    headcount_overview

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("data").first(2))
      .to eq([ row("IN", "India", "INR", 1), row("US", "United States", "USD", 1) ])
    expect(response.parsed_body.fetch("meta")).to eq("total_headcount" => 2)
  end
end

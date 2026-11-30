require "rails_helper"

RSpec.describe "GET /api/v1/meta", type: :request do
  let(:data) { response.parsed_body.fetch("data") }

  before { get "/api/v1/meta" }

  def country(code, name, currency, exponent)
    { "code" => code, "name" => name, "currency" => currency, "exponent" => exponent }
  end

  def job_title(title, department)
    { "title" => title, "department" => department }
  end

  it "api.md §5: responds with the reference data in the success envelope" do
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body.keys).to eq([ "data" ])
    expect(data.keys).to contain_exactly(
      "countries", "job_titles", "departments", "employment_types", "statuses"
    )
  end

  it "api.md §5: lists every supported country with its code, name, currency and exponent only" do
    expect(data["countries"]).to contain_exactly(
      country("IN", "India", "INR", 2),
      country("US", "United States", "USD", 2),
      country("GB", "United Kingdom", "GBP", 2),
      country("DE", "Germany", "EUR", 2),
      country("CA", "Canada", "CAD", 2),
      country("AU", "Australia", "AUD", 2),
      country("SG", "Singapore", "SGD", 2),
      country("AE", "United Arab Emirates", "AED", 2),
      country("JP", "Japan", "JPY", 0)
    )
  end

  it "api.md §5: lists every job title with its department only" do
    expect(data["job_titles"]).to contain_exactly(
      job_title("Software Engineer", "Engineering"),
      job_title("Senior Software Engineer", "Engineering"),
      job_title("Staff Software Engineer", "Engineering"),
      job_title("Engineering Manager", "Engineering"),
      job_title("QA Engineer", "Engineering"),
      job_title("Product Manager", "Product"),
      job_title("Senior Product Manager", "Product"),
      job_title("Product Designer", "Design"),
      job_title("Account Executive", "Sales"),
      job_title("Sales Manager", "Sales"),
      job_title("HR Business Partner", "HR"),
      job_title("Financial Analyst", "Finance")
    )
  end

  it "api.md §5: lists each department once, in alphabetical order" do
    expect(data["departments"]).to eq(%w[Design Engineering Finance HR Product Sales])
  end

  it "api.md §5: lists the employment types" do
    expect(data["employment_types"]).to eq(%w[full_time part_time contract])
  end

  it "api.md §5: lists the employee statuses" do
    expect(data["statuses"]).to eq(%w[active terminated])
  end
end

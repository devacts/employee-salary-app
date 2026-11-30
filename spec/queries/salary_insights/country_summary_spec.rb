require "rails_helper"

RSpec.describe "SalaryInsights::CountrySummary" do
  def summary(country_code = "IN")
    SalaryInsights::CountrySummary.new(country_code).call
  end

  # Inserted in the order given, which the examples keep unsorted.
  def pay(*salaries, **attributes)
    salaries.map { |minor| create_paid(minor, **attributes) }
  end

  def expect_figures(result, headcount:, min:, max:, average:, median:)
    expect(result).to have_attributes(headcount:, min:, max:, average:, median:)
  end

  def expect_no_figures(result)
    expect_figures(result, headcount: 0, min: nil, max: nil, average: nil, median: nil)
  end

  it "INS-CTRY-01: returns headcount, min, max, average and median" do
    pay(600, 100, 200)

    expect_figures(summary, headcount: 3, min: 100, max: 600, average: 300, median: 200)
  end

  it "INS-CTRY-01: returns the average and median as integer minor units" do
    pay(600, 100, 200)

    result = summary

    expect([ result.average, result.median ]).to all(be_an(Integer))
  end

  it "INS-CTRY-01: averages from SUM and COUNT, never SQL AVG" do
    pay(600, 100, 200)

    sql = capture_sql { summary }.pluck(:sql).join("\n")

    expect(sql).to match(/\bSUM\(/i).and match(/\bCOUNT\(/i)
    expect(sql).not_to match(/\bAVG\(/i)
  end

  it "INS-CTRY-02: takes the mean of the two middle salaries for an even count" do
    pay(400, 100, 300, 200)

    expect_figures(summary, headcount: 4, min: 100, max: 400, average: 250, median: 250)
  end

  it "INS-CTRY-02: returns all five figures as Integers for an even count" do
    pay(400, 100, 300, 200)

    result = summary

    figures = [ result.headcount, result.min, result.max, result.average, result.median ]
    expect(figures).to all(be_an(Integer))
  end

  it "INS-CTRY-03: reports a single salary as min, max, average and median" do
    pay(500)

    expect_figures(summary, headcount: 1, min: 500, max: 500, average: 500, median: 500)
  end

  it "INS-CTRY-04: returns headcount 0 and nil metrics for a country with no employees" do
    pay(100, 200, country_code: "US")

    expect_no_figures(summary)
  end

  it "INS-CTRY-04: returns headcount 0 and nil metrics when everyone is terminated" do
    create_paid(100, :terminated)
    create_paid(200, :terminated)

    expect_no_figures(summary)
  end

  it "INS-CTRY-05: excludes terminated employees and other countries" do
    pay(600, 100, 200)
    create_paid(1, :terminated)
    create_paid(9000, :terminated)
    pay(5, 8000, country_code: "US")

    expect_figures(summary, headcount: 3, min: 100, max: 600, average: 300, median: 200)
  end

  it "INS-CTRY-08: rounds an average of 100.5 down to the even 100" do
    pay(101, 100)

    expect(summary.average).to eq(100)
  end

  it "INS-CTRY-08: rounds an average of 101.5 up to the even 102" do
    pay(102, 101)

    expect(summary.average).to eq(102)
  end

  it "INS-CTRY-09: rounds a median of 150.5 down to the even 150" do
    pay(300, 101, 100, 200)

    expect(summary).to have_attributes(median: 150, average: 175)
  end

  it "INS-CTRY-09: rounds a median of 151.5 up to the even 152" do
    pay(300, 103, 100, 200)

    expect(summary).to have_attributes(median: 152, average: 176)
  end

  it "INS-CTRY-10: rounds an average of 100.33 down to 100" do
    pay(101, 100, 100)

    expect(summary.average).to eq(100)
  end

  it "INS-CTRY-10: rounds an average of 100.67 up to 101" do
    pay(101, 100, 101)

    expect(summary.average).to eq(101)
  end

  it "EMP-TERM-04: drops an employee from every figure once terminated" do
    travel_to Time.zone.local(2026, 11, 30, 12)
    _, _, leaver = pay(200, 100, 600)

    expect_figures(summary, headcount: 3, min: 100, max: 600, average: 300, median: 200)

    leaver.terminate!

    expect_figures(summary, headcount: 2, min: 100, max: 200, average: 150, median: 150)
  end
end

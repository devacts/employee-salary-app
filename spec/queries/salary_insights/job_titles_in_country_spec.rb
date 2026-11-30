require "rails_helper"

RSpec.describe "SalaryInsights::JobTitlesInCountry" do
  def breakdown(country_code = "IN")
    SalaryInsights::JobTitlesInCountry.new(country_code).call
  end

  # One [job_title, headcount, min, max, average] row per title, in the order returned.
  def rows(country_code = "IN")
    breakdown(country_code).map { |row| [ row.job_title, row.headcount, row.min, row.max, row.average ] }
  end

  def pay(job_title, *salaries, **attributes)
    salaries.map { |minor| create_paid(minor, job_title: job_title, **attributes) }
  end

  it "INS-TITLE-01: returns headcount, min, max and average per title, sorted by title" do
    pay("Software Engineer", 300, 100)
    pay("Product Designer", 900)

    expect(rows).to eq([
      [ "Product Designer", 1, 900, 900, 900 ],
      [ "Software Engineer", 2, 100, 300, 200 ]
    ])
  end

  it "INS-TITLE-01: rounds each title's average half to even" do
    pay("QA Engineer", 101, 100)
    pay("Software Engineer", 102, 101)

    expect(breakdown.map { |row| [ row.job_title, row.average ] })
      .to eq([ [ "QA Engineer", 100 ], [ "Software Engineer", 102 ] ])
  end

  it "INS-TITLE-01: rounds a non-tie average to the nearest integer minor unit" do
    pay("Software Engineer", 101, 100, 101)

    average = breakdown.sole.average

    expect(average).to eq(101)
    expect(average).to be_an(Integer)
  end

  it "INS-TITLE-01: reads every title with one GROUP BY query, never SQL AVG" do
    pay("Software Engineer", 300, 100)
    pay("Product Designer", 900)
    pay("QA Engineer", 500)

    queries = capture_sql { breakdown }

    expect(queries.size).to eq(1)
    expect(queries.sole[:sql]).to match(/\bGROUP BY\b/i).and match(/\bSUM\(/i)
    expect(queries.sole[:sql]).not_to match(/\bAVG\(/i)
  end

  it "INS-TITLE-02: ignores the same title in another country" do
    pay("Software Engineer", 300, 100)
    pay("Software Engineer", 5, 10_000, country_code: "US")

    expect(rows).to eq([ [ "Software Engineer", 2, 100, 300, 200 ] ])
  end

  it "INS-TITLE-03: omits a title whose employees are all terminated" do
    pay("Software Engineer", 100)
    create_paid(900, :terminated, job_title: "Product Designer")

    expect(rows).to eq([ [ "Software Engineer", 1, 100, 100, 100 ] ])
  end

  it "INS-TITLE-03: omits a title held only in another country" do
    pay("Software Engineer", 100)
    pay("Product Designer", 900, country_code: "US")

    expect(rows).to eq([ [ "Software Engineer", 1, 100, 100, 100 ] ])
  end

  it "INS-TITLE-03: returns no titles for a country with no active employees" do
    create_paid(100, :terminated)
    pay("Software Engineer", 200, country_code: "US")

    expect(breakdown).to eq([])
  end

  it "EMP-TERM-04: drops a terminated employee from the title figures, then the emptied title" do
    travel_to Time.zone.local(2026, 11, 30, 12)
    first, second = pay("Software Engineer", 100, 300)
    pay("Product Designer", 900)

    second.terminate!

    expect(rows).to eq([
      [ "Product Designer", 1, 900, 900, 900 ],
      [ "Software Engineer", 1, 100, 100, 100 ]
    ])

    first.terminate!

    expect(rows).to eq([ [ "Product Designer", 1, 900, 900, 900 ] ])
  end
end

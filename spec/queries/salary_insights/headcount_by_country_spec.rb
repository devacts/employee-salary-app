require "rails_helper"

RSpec.describe "SalaryInsights::HeadcountByCountry" do
  # One [country_code, headcount] row per country, in the order returned.
  def rows
    SalaryInsights::HeadcountByCountry.new.call.map { |row| [ row.country_code, row.headcount ] }
  end

  def hire(count, country_code)
    Array.new(count) { create_paid(100, country_code: country_code) }
  end

  def with_no_employees(*codes)
    codes.map { |code| [ code, 0 ] }
  end

  it "INS-HC-01: lists every supported country by headcount descending, then code" do
    hire(1, "GB")
    hire(3, "US")
    hire(1, "DE")

    expect(rows).to eq([
      [ "US", 3 ], [ "DE", 1 ], [ "GB", 1 ],
      *with_no_employees("AE", "AU", "CA", "IN", "JP", "SG")
    ])
  end

  it "INS-HC-01: lists every supported country with zero when there are no employees" do
    expect(rows).to eq(with_no_employees("AE", "AU", "CA", "DE", "GB", "IN", "JP", "SG", "US"))
  end

  it "INS-HC-01: does not count terminated employees" do
    hire(1, "IN")
    create_paid(100, :terminated, country_code: "IN")
    create_paid(100, :terminated, country_code: "US")

    expect(rows).to eq([
      [ "IN", 1 ],
      *with_no_employees("AE", "AU", "CA", "DE", "GB", "JP", "SG", "US")
    ])
  end

  it "EMP-TERM-04: lowers the headcount and reorders once an employee is terminated" do
    travel_to Time.zone.local(2026, 11, 30, 12)
    leaver, _ = hire(2, "US")
    hire(1, "IN")

    expect(rows.first(2)).to eq([ [ "US", 2 ], [ "IN", 1 ] ])

    leaver.terminate!

    expect(rows.first(2)).to eq([ [ "IN", 1 ], [ "US", 1 ] ])
  end
end

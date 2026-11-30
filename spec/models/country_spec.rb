require "rails_helper"

RSpec.describe "Country" do
  describe ".all" do
    it "ADR-0009: lists exactly the v1 countries with code, name, currency and exponent" do
      rows = Country.all.map { |c| [ c.code, c.name, c.currency, c.exponent ] }

      expect(rows).to contain_exactly(
        [ "IN", "India", "INR", 2 ],
        [ "US", "United States", "USD", 2 ],
        [ "GB", "United Kingdom", "GBP", 2 ],
        [ "DE", "Germany", "EUR", 2 ],
        [ "CA", "Canada", "CAD", 2 ],
        [ "AU", "Australia", "AUD", 2 ],
        [ "SG", "Singapore", "SGD", 2 ],
        [ "AE", "United Arab Emirates", "AED", 2 ],
        [ "JP", "Japan", "JPY", 0 ]
      )
    end
  end

  describe "seed settings" do
    it "ADR-0009: weights headcount by country as listed" do
      weights = Country.all.to_h { |country| [ country.code, country.headcount_weight ] }

      expect(weights).to eq(
        "IN" => 35, "US" => 20, "GB" => 10, "DE" => 8, "CA" => 7, "AU" => 6, "SG" => 6, "AE" => 5, "JP" => 3
      )
    end

    it "ADR-0003: has a positive, exact (never Float) salary multiplier for every country" do
      multipliers = Country.all.map(&:salary_multiplier)

      expect(multipliers).to all(be_a(Numeric).and(be_positive))
      expect(multipliers.grep(Float)).to eq([])
    end
  end

  describe ".find" do
    it "ADR-0009: finds a country by code" do
      expect(Country.find("IN")).to have_attributes(code: "IN", name: "India", currency: "INR", exponent: 2)
    end

    it "ADR-0009: returns nil for an unsupported code" do
      expect(Country.find("ZZ")).to be_nil
      expect(Country.find(nil)).to be_nil
    end
  end

  describe ".exponent_for" do
    it "MONEY-01: INR has exponent 2" do
      expect(Country.exponent_for("INR")).to eq(2)
    end

    it "MONEY-04: JPY has exponent 0" do
      expect(Country.exponent_for("JPY")).to eq(0)
    end

    it "ADR-0003: raises for an unsupported currency instead of assuming 2" do
      expect { Country.exponent_for("XXX") }.to raise_error(KeyError)
    end
  end
end

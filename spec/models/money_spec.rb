require "rails_helper"

RSpec.describe "Money" do
  def parse(amount, currency = "INR")
    Money.parse(amount, currency: currency)
  end

  def format_minor(minor, currency)
    Money.new(minor: minor, currency: currency).amount
  end

  def expect_rejected(input, currency = "INR")
    expect { parse(input, currency) }
      .to raise_error(Money::InvalidAmount), "expected #{input.inspect} #{currency} to be rejected"
  end

  describe ".parse" do
    it "MONEY-01: parses an INR decimal string into integer minor units" do
      money = parse("2400000.50")

      expect(money).to have_attributes(minor: 240_000_050, currency: "INR")
      expect(money.minor).to be_an(Integer)
    end

    it "MONEY-02: accepts a missing fraction" do
      expect(parse("2400000").minor).to eq(240_000_000)
    end

    it "MONEY-02: accepts fewer fractional digits than the exponent" do
      expect(parse("2400000.5").minor).to eq(240_000_050)
    end

    it "MONEY-02: accepts leading zeros" do
      expect(parse("007", "JPY").minor).to eq(7)
      expect(parse("007", "INR").minor).to eq(700)
    end

    it "MONEY-03: rejects more fractional digits than the exponent" do
      expect_rejected("2400000.505")
    end

    it "MONEY-03: rejects extra fractional digits even when they are zero" do
      expect_rejected("2400000.500")
    end

    it "MONEY-04: parses a JPY whole amount without scaling" do
      expect(parse("1500000", "JPY")).to have_attributes(minor: 1_500_000, currency: "JPY")
    end

    it "MONEY-04: rejects any fraction for JPY" do
      expect_rejected("1500000.5", "JPY")
      expect_rejected("1500000.0", "JPY")
    end

    it "MONEY-06: rejects non-numeric input" do
      [ "abc", "12abc", "1,000", "1e5", "+5", ".5", "5.", " 5", "5\n" ].each do |input|
        expect_rejected(input)
      end
    end

    it "MONEY-06: rejects negative amounts" do
      expect_rejected("-5")
      expect_rejected("-0.01")
    end

    it "MONEY-06: rejects empty and blank input" do
      expect_rejected("")
      expect_rejected("   ")
    end

    it "MONEY-06: rejects JSON numbers and other non-string input" do
      [ 2_400_000, 2_400_000.5, BigDecimal("2400000.50"), nil ].each do |input|
        expect_rejected(input)
      end
    end
  end

  describe "#amount" do
    it "MONEY-05: formats INR with two fractional digits" do
      expect(format_minor(240_000_050, "INR")).to eq("2400000.50")
    end

    it "MONEY-05: formats JPY without a decimal point" do
      expect(format_minor(1_500_000, "JPY")).to eq("1500000")
    end

    it "MONEY-05: zero-pads amounts smaller than one major unit" do
      expect(format_minor(5, "INR")).to eq("0.05")
      expect(format_minor(0, "INR")).to eq("0.00")
    end
  end

  describe ".round_minor" do
    it "MONEY-07: rounds half to even, to a whole number of minor units" do
      {
        Rational(1005, 10) => 100,
        Rational(1015, 10) => 102,
        Rational(1004, 10) => 100,
        Rational(1006, 10) => 101
      }.each do |exact, expected|
        result = Money.round_minor(exact)

        expect(result).to eq(expected), "expected #{exact} to round to #{expected}, got #{result}"
        expect(result).to be_an(Integer)
      end
    end

    it "MONEY-07: rejects a Float so inexact values never enter the money path" do
      expect { Money.round_minor(100.5) }.to raise_error(ArgumentError)
    end
  end
end

# An amount in integer minor units of a currency (ADR 0003). Never involves floats.
class Money < Data.define(:minor, :currency)
  class InvalidAmount < StandardError; end

  DECIMAL_STRING = /\A(?<whole>\d+)(?:\.(?<fraction>\d+))?\z/

  # Parses a non-negative decimal string with at most the currency's exponent of fraction digits.
  def self.parse(amount, currency:)
    exponent = Country.exponent_for(currency)
    match = amount.is_a?(String) && DECIMAL_STRING.match(amount)
    raise InvalidAmount, "must be a decimal string" unless match

    fraction = match[:fraction].to_s
    raise InvalidAmount, "must have at most #{exponent} decimal places" if fraction.length > exponent

    new(minor: Integer(match[:whole] + fraction.ljust(exponent, "0"), 10), currency: currency)
  end

  # Rounds an exact number of minor units (e.g. an average) half to even.
  def self.round_minor(exact)
    raise ArgumentError, "Float is not exact; pass a Rational or BigDecimal" if exact.is_a?(Float)

    exact.to_r.round(half: :even)
  end

  # The amount as a decimal string with exactly the currency's exponent of fraction digits.
  def amount
    exponent = Country.exponent_for(currency)
    return minor.to_s if exponent.zero?

    whole, fraction = minor.divmod(10**exponent)
    "#{whole}.#{fraction.to_s.rjust(exponent, "0")}"
  end
end

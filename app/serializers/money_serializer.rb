# An amount in minor units as the API's money object (api.md §1). A missing amount,
# such as the average of no salaries, stays nil.
class MoneySerializer
  def initialize(minor, currency:)
    @minor = minor
    @currency = currency
  end

  def as_json(*)
    return if minor.nil?

    money = Money.new(minor: minor, currency: currency)

    { amount: money.amount, currency: money.currency }
  end

  private

  attr_reader :minor, :currency
end

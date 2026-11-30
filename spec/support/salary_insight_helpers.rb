# Fixtures and SQL capture for the salary insight query specs.
module SalaryInsightHelpers
  # An employee paid `minor` minor units, matching the INS-* examples in product.md.
  def create_paid(minor, *traits, country_code: "IN", **attributes)
    currency = Country.find(country_code).currency
    salary = Money.new(minor: minor, currency: currency).amount

    create(:employee, *traits, country_code: country_code, salary: salary, **attributes)
  end

  # The notification payloads (including :sql) of the data queries run by the block.
  def capture_sql
    queries = []
    record = ->(*, payload) { queries << payload unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(record, "sql.active_record") { yield }
    queries
  end
end

RSpec.configure do |config|
  config.include SalaryInsightHelpers
end

# The headcount overview, with its total (api.md §4.1).
class HeadcountOverviewSerializer
  def initialize(rows)
    @rows = rows
  end

  def as_json(*)
    {
      data: rows.map { |row| country_headcount(row) },
      meta: { total_headcount: rows.sum(&:headcount) }
    }
  end

  private

  attr_reader :rows

  def country_headcount(row)
    country = Country.find(row.country_code)

    {
      country_code: country.code,
      country_name: country.name,
      currency: country.currency,
      headcount: row.headcount
    }
  end
end

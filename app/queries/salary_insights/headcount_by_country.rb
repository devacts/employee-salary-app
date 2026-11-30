module SalaryInsights
  # Active headcount for every supported country, including those with none, sorted by
  # headcount descending, then country code (api.md §4.1).
  class HeadcountByCountry
    Row = Data.define(:country_code, :headcount)

    def call
      counts = Employee.active.group(:country_code).count

      Country.all
             .map { |country| Row.new(country_code: country.code, headcount: counts.fetch(country.code, 0)) }
             .sort_by { |row| [ -row.headcount, row.country_code ] }
    end
  end
end

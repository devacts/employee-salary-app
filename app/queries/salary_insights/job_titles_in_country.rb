module SalaryInsights
  # Pay figures per job title for one country's active employees, in minor units, sorted
  # by title (ADR 0007). Titles with no active employees are omitted.
  class JobTitlesInCountry
    Row = Data.define(:job_title, :headcount, :min, :max, :average)

    def initialize(country_code)
      @country_code = country_code
    end

    def call
      salary = Employee.arel_table[:salary_minor]

      Employee.active.where(country_code: country_code)
              .group(:job_title)
              .order(:job_title)
              .pluck(:job_title, Arel.star.count, salary.minimum, salary.maximum, salary.sum)
              .map do |job_title, headcount, min, max, sum|
                Row.new(job_title:, headcount:, min:, max:, average: Money.round_minor(Rational(sum, headcount)))
              end
    end

    private

    attr_reader :country_code
  end
end

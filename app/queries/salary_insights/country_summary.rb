module SalaryInsights
  # Pay figures for one country's active employees, in minor units (ADR 0007, 0008).
  # With no employees the headcount is 0 and every other figure is nil.
  class CountrySummary
    Result = Data.define(:headcount, :min, :max, :average, :median)

    def initialize(country_code)
      @employees = Employee.active.where(country_code: country_code)
    end

    def call
      salary = Employee.arel_table[:salary_minor]
      headcount, min, max, sum = employees.pick(Arel.star.count, salary.minimum, salary.maximum, salary.sum)
      return Result.new(headcount: 0, min: nil, max: nil, average: nil, median: nil) if headcount.zero?

      Result.new(headcount:, min:, max:, average: Money.round_minor(Rational(sum, headcount)),
                 median: median(headcount))
    end

    private

    attr_reader :employees

    # The middle salary by position, or the mean of the two middle ones for an even count.
    def median(headcount)
      middle = employees.order(:salary_minor)
                        .offset((headcount - 1) / 2)
                        .limit(headcount.even? ? 2 : 1)
                        .pluck(:salary_minor)
      # Employees can be terminated between the count and median queries, so guard against dividing by zero.
      return nil if middle.empty?

      Money.round_minor(Rational(middle.sum, middle.size))
    end
  end
end

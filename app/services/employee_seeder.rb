# Replaces all employees with a generated dataset (ADR 0009). The same random seed and
# reference date always give the same rows, apart from ids and timestamps.
#
# Salaries use integer and Rational arithmetic only (ADR 0003).
class EmployeeSeeder
  class ProductionRefused < StandardError; end

  DEFAULT_COUNT = 10_000
  BATCH_SIZE = 1_000
  FIRST_NAMES_PATH = Rails.root.join("db/seeds/data/first_names.txt")
  LAST_NAMES_PATH = Rails.root.join("db/seeds/data/last_names.txt")

  TERMINATED_PERCENT = 5
  HIRING_YEARS = 10
  EMPLOYMENT_TYPE_WEIGHTS = { "full_time" => 85, "contract" => 8, "part_time" => 7 }.freeze
  # Salaries are rounded to a multiple of this many whole units of the local currency.
  SALARY_STEP = 1_000

  # `random` must be a fresh Random for a run to be repeatable.
  def initialize(random:, reference_date:, count: DEFAULT_COUNT,
                 first_names_path: FIRST_NAMES_PATH, last_names_path: LAST_NAMES_PATH, force: false)
    @random = random
    @reference_date = reference_date
    @count = count
    @first_names_path = first_names_path
    @last_names_path = last_names_path
    @force = force
  end

  def call
    refuse_production
    rows = build_rows

    Employee.transaction do
      Employee.delete_all
      # The bang version raises on a duplicate; insert_all would silently skip the row.
      rows.each_slice(BATCH_SIZE) { |batch| Employee.insert_all!(batch) }
    end
  end

  private

  attr_reader :random, :reference_date, :count, :first_names_path, :last_names_path, :force

  def refuse_production
    return if force || !Rails.env.production?

    raise ProductionRefused, "Seeding deletes every employee. Set FORCE_SEED=1 to run it in production."
  end

  def build_rows
    first_names = File.readlines(first_names_path, chomp: true)
    last_names = File.readlines(last_names_path, chomp: true)
    terminated = terminated_indexes
    now = Time.current

    Array.new(count) do |index|
      first_name = first_names.sample(random: random)
      last_name = last_names.sample(random: random)
      country = weighted_pick(Country.all, &:headcount_weight)
      job_title = weighted_pick(JobTitle.all, &:headcount_weight)
      hire_date = date_between(reference_date.prev_year(HIRING_YEARS), reference_date)
      terminated_on = date_between(hire_date, reference_date) if terminated.include?(index)

      {
        first_name: first_name,
        last_name: last_name,
        email: "#{first_name}.#{last_name}.#{index + 1}@example.com".downcase,
        job_title: job_title.title,
        department: job_title.department,
        country_code: country.code,
        salary_minor: salary_minor(job_title, country),
        employment_type: weighted_pick(EMPLOYMENT_TYPE_WEIGHTS.keys) { EMPLOYMENT_TYPE_WEIGHTS.fetch(_1) },
        hire_date: hire_date,
        status: terminated_on ? "terminated" : "active",
        terminated_on: terminated_on,
        created_at: now,
        updated_at: now
      }
    end
  end

  def terminated_indexes
    number = Rational(count * TERMINATED_PERCENT, 100).round(half: :even)

    (0...count).to_a.sample(number, random: random).to_set
  end

  # Picks an item with probability proportional to the integer weight the block returns.
  def weighted_pick(items, &weight)
    ticket = random.rand(items.sum(&weight))

    items.find { |item| (ticket -= weight.call(item)).negative? }
  end

  def date_between(first, last)
    first + random.rand(0..(last - first).to_i)
  end

  # A point in the title's band × the country multiplier, rounded half to even to the
  # nearest SALARY_STEP units of the local currency, in minor units.
  def salary_minor(job_title, country)
    point = job_title.salary_min + low_leaning_offset(job_title.salary_max - job_title.salary_min)
    steps = (point * country.salary_multiplier.to_r / SALARY_STEP).round(half: :even)

    steps * SALARY_STEP * 10**country.exponent
  end

  # An integer from 0 to width, leaning mildly low: half the draws are uniform and half
  # take the lower of two uniform draws.
  def low_leaning_offset(width)
    offset = random.rand(0..width)
    return offset if random.rand(2).zero?

    [ offset, random.rand(0..width) ].min
  end
end

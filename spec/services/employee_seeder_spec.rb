require "rails_helper"

# Small counts keep these fast; the full 10,000 run is in spec/db/seeds_spec.rb.
RSpec.describe "EmployeeSeeder" do
  let(:reference_date) { Date.new(2026, 6, 15) }

  before { travel_to Time.utc(2026, 6, 15, 12) }

  def seed(count: 200, random_seed: 42, as_of: reference_date, **options)
    EmployeeSeeder.new(count: count, random: Random.new(random_seed), reference_date: as_of, **options).call
  end

  # The columns SEED-03 names.
  def fingerprint
    Employee.order(:email).pluck(:email, :country_code, :job_title, :salary_minor, :hire_date, :status)
  end

  # Every column except ids and timestamps.
  def full_dataset
    Employee.order(:email).pluck(*(Employee.column_names - %w[id created_at updated_at]))
  end

  # The title band × country multiplier, both ends rounded to the nearest 1,000 local units (ADR 0009).
  def local_range(country_code, job_title)
    country = Country.find(country_code)
    title = JobTitle.find(job_title)
    low, high = [ title.salary_min, title.salary_max ].map do |amount|
      (amount * country.salary_multiplier.to_r / 1000).round(half: :even) * 1000
    end

    low..high
  end

  def minor_range(country_code, job_title)
    factor = 10**Country.find(country_code).exponent
    range = local_range(country_code, job_title)

    (range.min * factor)..(range.max * factor)
  end

  def salary_rows
    Employee.pluck(:country_code, :job_title, :salary_minor)
  end

  describe "names" do
    def name_file(name)
      Rails.root.join("db/seeds/data", name).readlines(chomp: true)
    end

    it "SEED-02: takes every first and last name from the name files" do
      seed

      expect(Employee.distinct.pluck(:first_name) - name_file("first_names.txt")).to eq([])
      expect(Employee.distinct.pluck(:last_name) - name_file("last_names.txt")).to eq([])
    end

    it "SEED-02: uses injected name files as the only source of names" do
      Dir.mktmpdir do |dir|
        first_names = File.join(dir, "first.txt")
        last_names = File.join(dir, "last.txt")
        File.write(first_names, "Zed\nQuin\n")
        File.write(last_names, "Alpha\nBravo\n")

        seed(first_names_path: first_names, last_names_path: last_names)
      end

      expect(Employee.distinct.pluck(:first_name)).to contain_exactly("Zed", "Quin")
      expect(Employee.distinct.pluck(:last_name)).to contain_exactly("Alpha", "Bravo")
    end
  end

  describe "determinism" do
    it "SEED-03: gives the same fingerprint for the same random seed and reference date" do
      seed
      first_run = fingerprint
      seed

      expect(first_run.size).to eq(200)
      expect(fingerprint).to eq(first_run)
    end

    it "SEED-03: gives a different fingerprint for a different random seed" do
      seed(random_seed: 42)
      first_run = fingerprint
      seed(random_seed: 43)

      expect(fingerprint).not_to eq(first_run)
    end

    it "SEED-03: depends only on the injected seed and date, not the clock or global randomness" do
      original_global_seed = Kernel.srand(1)
      seed
      first_run = full_dataset

      Kernel.srand(2)
      travel_to Time.utc(2031, 1, 1, 12)
      seed

      expect(full_dataset).to eq(first_run)
    ensure
      Kernel.srand(original_global_seed)
    end
  end

  describe "re-running" do
    it "SEED-04: leaves the requested count, not double, when run twice" do
      seed
      seed

      expect(Employee.count).to eq(200)
    end

    it "SEED-04: replaces employees that already existed" do
      existing = create(:employee, email: "existing@example.com")

      seed

      expect(Employee.where(id: existing.id)).not_to exist
      expect(Employee.count).to eq(200)
    end

    it "ADR-0009: sets both timestamps to the current time" do
      seed

      expect(Employee.distinct.pluck(:created_at, :updated_at)).to eq([ [ Time.current, Time.current ] ])
    end
  end

  describe "row integrity" do
    it "SEED-05: creates the requested number of employees with unique emails" do
      seed

      expect(Employee.count).to eq(200)
      expect(Employee.distinct.count(:email)).to eq(200)
    end

    it "SEED-05: builds each email from the name and a sequence number" do
      seed

      sequence_numbers = Employee.pluck(:first_name, :last_name, :email).map do |first_name, last_name, email|
        prefix = Regexp.escape("#{first_name}.#{last_name}.".downcase)
        expect(email).to match(/\A#{prefix}\d+@example\.com\z/)
        email[/(\d+)@/, 1].to_i
      end

      expect(sequence_numbers.sort).to eq((1..200).to_a)
    end

    it "SEED-05: generates rows that are valid at the model level" do
      seed

      sample = Employee.order(:id).each_slice(10).map(&:first) | Employee.terminated.to_a
      failures = sample.reject(&:valid?).map { |employee| [ employee.email, employee.errors.full_messages ] }

      expect(sample.size).to be >= 20
      expect(failures).to eq([])
    end

    it "SEED-05: gives every employee the department of their job title" do
      seed

      pairs = Employee.distinct.pluck(:job_title, :department)

      expect(pairs).not_to be_empty
      expect(pairs).to all(satisfy { |title, department| JobTitle.find(title)&.department == department })
    end
  end

  describe "distribution" do
    it "SEED-06: represents every supported country" do
      seed

      expect(Employee.distinct.pluck(:country_code)).to match_array(Country.all.map(&:code))
    end

    it "SEED-06: represents every job title" do
      seed

      expect(Employee.distinct.pluck(:job_title)).to match_array(JobTitle.all.map(&:title))
    end

    it "SEED-06: terminates 5% of employees" do
      seed

      expect(Employee.terminated.count).to eq(10)
      expect(Employee.active.count).to eq(190)
    end

    it "SEED-06: terminates between the hire date and the reference date" do
      seed

      dates = Employee.terminated.pluck(:hire_date, :terminated_on)

      expect(dates).not_to be_empty
      expect(dates).to all(satisfy { |hired, left| hired <= left && left <= reference_date })
      expect(Employee.active.where.not(terminated_on: nil)).not_to exist
    end

    it "SEED-06: hires within the 10 years up to the reference date, never after it" do
      past_date = Date.new(2020, 2, 29)

      seed(as_of: past_date)

      earliest, latest = Employee.pick(Arel.sql("MIN(hire_date)"), Arel.sql("MAX(hire_date)")).map(&:to_date)
      expect(earliest).to be_between(past_date.prev_year(10), past_date.prev_year(9))
      expect(latest).to be_between(past_date.prev_year(1), past_date)
      expect(Employee.where("terminated_on > ?", past_date)).not_to exist
    end

    it "ADR-0009: uses every employment type, mostly full-time" do
      seed

      counts = Employee.group(:employment_type).count

      expect(counts.keys).to match_array(Employee::EMPLOYMENT_TYPES)
      expect(counts["full_time"]).to be > 100
    end

    it "ADR-0009: puts more people in heavier-weighted countries and job titles" do
      seed

      countries = Employee.group(:country_code).count
      titles = Employee.group(:job_title).count

      expect(countries.fetch("IN")).to be > countries.fetch("JP")
      expect(titles.fetch("Software Engineer")).to be > titles.fetch("Engineering Manager")
    end
  end

  describe "salaries" do
    it "SEED-07: keeps every salary inside the band for its title and country" do
      seed

      outside = salary_rows.reject { |country, title, salary| minor_range(country, title).cover?(salary) }

      expect(Employee.count).to eq(200)
      expect(outside).to eq([])
    end

    it "SEED-07: stores yen as whole units, not multiplied by 100" do
      seed

      japan = salary_rows.select { |country, _, _| country == "JP" }

      expect(Country.find("JP").exponent).to eq(0)
      expect(japan).not_to be_empty
      expect(japan).to all(satisfy { |country, title, salary| local_range(country, title).cover?(salary) })
    end

    it "SEED-07: varies salaries within the same title and country" do
      seed

      salaries = Employee.where(country_code: "IN", job_title: "Software Engineer").pluck(:salary_minor)

      expect(salaries.uniq.size).to be > 5
    end

    it "ADR-0009: rounds salaries to the nearest 1,000 units of the local currency" do
      seed

      unrounded = salary_rows.reject do |country, _, salary|
        (salary % (1000 * 10**Country.find(country).exponent)).zero?
      end

      expect(Employee.count).to eq(200)
      expect(unrounded).to eq([])
    end

    it "ADR-0009: leans salaries mildly toward the lower end of the band" do
      seed

      # 0 is the bottom of the band and 1 the top; an unskewed draw averages 0.5.
      positions = salary_rows.map do |country, title, salary|
        range = minor_range(country, title)
        Rational(salary - range.min, range.max - range.min)
      end

      expect(positions.size).to eq(200)
      expect(positions.sum / positions.size).to be_between(Rational("0.30"), Rational("0.47"))
    end
  end

  describe "production guard" do
    before do
      allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
    end

    it "SEED-09: refuses to run in production and leaves the data untouched" do
      existing = create(:employee)

      expect { seed }.to raise_error(EmployeeSeeder::ProductionRefused)
      expect(Employee.ids).to eq([ existing.id ])
    end

    it "SEED-09: runs in production when forced" do
      seed(force: true)

      expect(Employee.count).to eq(200)
    end
  end
end

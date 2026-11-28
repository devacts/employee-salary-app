require "rails_helper"

RSpec.describe "Employee", type: :model do
  subject(:employee) { build(:employee) }

  def errors_on(record, attribute)
    record.valid?
    record.errors[attribute]
  end

  describe "a valid employee" do
    it "EMP-CREATE-02: saves with every required field" do
      expect(employee.save).to be(true)
    end

    it "EMP-CREATE-02: is active when created" do
      expect(create(:employee).status).to eq("active")
    end
  end

  describe "required fields" do
    it("EMP-CREATE-02: requires a first name") { is_expected.to validate_presence_of(:first_name) }
    it("EMP-CREATE-02: requires a last name") { is_expected.to validate_presence_of(:last_name) }
    it("EMP-CREATE-02: requires an email") { is_expected.to validate_presence_of(:email) }
    it("EMP-CREATE-02: requires a job title") { is_expected.to validate_presence_of(:job_title) }
    it("EMP-CREATE-02: requires a country") { is_expected.to validate_presence_of(:country_code) }
    it("EMP-CREATE-02: requires an employment type") { is_expected.to validate_presence_of(:employment_type) }
    it("EMP-CREATE-02: requires a hire date") { is_expected.to validate_presence_of(:hire_date) }

    # A plain example: the shoulda matcher needs a `salary` reader, which the model doesn't have.
    it "EMP-CREATE-02: requires a salary" do
      expect(errors_on(build(:employee, salary: nil), :salary)).to eq([ "can't be blank" ])
    end
  end

  describe "first_name, last_name" do
    %i[first_name last_name].each do |attribute|
      it "EMP-CREATE-02: treats a whitespace-only #{attribute} as missing" do
        expect(errors_on(build(:employee, attribute => "   "), attribute)).to include("can't be blank")
      end

      it "EMP-CREATE-02: strips surrounding whitespace from #{attribute}" do
        expect(build(:employee, attribute => "  Asha \n").public_send(attribute)).to eq("Asha")
      end
    end
  end

  describe "email" do
    it "EMP-CREATE-02: treats a whitespace-only email as missing" do
      expect(errors_on(build(:employee, email: "   "), :email)).to include("can't be blank")
    end

    it "EMP-CREATE-04: strips and lowercases the stored email" do
      employee = create(:employee, email: "  ASHA@X.com ")

      expect(employee.reload.email).to eq("asha@x.com")
    end

    [ "asha", "asha@", "@x.com", "a sha@x.com", "asha@@x.com" ].each do |email|
      it "EMP-CREATE-04: rejects the invalid format #{email.inspect}" do
        expect(errors_on(build(:employee, email: email), :email)).to be_present
      end
    end

    it "EMP-CREATE-04: rejects an email already taken in a different case" do
      create(:employee, email: "asha@x.com")

      expect(errors_on(build(:employee, email: "ASHA@x.com"), :email)).to eq([ "has already been taken" ])
    end

    it "EMP-CREATE-04: keeps a terminated employee's email taken" do
      create(:employee, :terminated, email: "asha@x.com")

      expect(errors_on(build(:employee, email: "asha@x.com"), :email)).to eq([ "has already been taken" ])
    end
  end

  describe "department" do
    it "EMP-CREATE-02: is set from the job title, overriding a supplied value" do
      employee = create(:employee, job_title: "Product Designer", department: "Sales")

      expect(employee.department).to eq("Design")
    end

    it "EMP-CREATE-02: follows a change of job title" do
      employee = create(:employee, job_title: "Software Engineer")

      employee.update!(job_title: "Financial Analyst")

      expect(employee.reload.department).to eq("Finance")
    end
  end

  describe "employment_type" do
    %w[full_time part_time contract].each do |type|
      it "EMP-CREATE-02: accepts #{type}" do
        expect(errors_on(build(:employee, employment_type: type), :employment_type)).to be_empty
      end
    end

    it "EMP-CREATE-02: rejects an unknown employment type with a validation error" do
      expect(errors_on(build(:employee, employment_type: "intern"), :employment_type)).to be_present
    end
  end

  describe "job_title" do
    [
      "Software Engineer", "Senior Software Engineer", "Staff Software Engineer", "Engineering Manager",
      "QA Engineer", "Product Manager", "Senior Product Manager", "Product Designer",
      "Account Executive", "Sales Manager", "HR Business Partner", "Financial Analyst"
    ].each do |title|
      it "EMP-CREATE-05: accepts #{title}" do
        expect(errors_on(build(:employee, job_title: title), :job_title)).to be_empty
      end
    end

    it "EMP-CREATE-05: rejects a title outside the allowed list" do
      expect(errors_on(build(:employee, job_title: "SDE"), :job_title)).to be_present
    end
  end

  describe "country_code" do
    it "EMP-CREATE-05: accepts a supported country" do
      expect(errors_on(build(:employee, country_code: "JP", salary: "5000000"), :country_code)).to be_empty
    end

    it "EMP-CREATE-05: rejects an unsupported country" do
      expect(errors_on(build(:employee, country_code: "ZZ"), :country_code)).to be_present
    end

    it "EMP-CREATE-05: strips and upcases the stored code" do
      employee = create(:employee, country_code: " in ")

      expect(employee.reload.country_code).to eq("IN")
    end
  end

  describe "salary" do
    it "EMP-CREATE-03: stores the amount as integer minor units" do
      employee = create(:employee, country_code: "IN", salary: "2400000.50")

      expect(employee.reload.salary_minor).to eq(240_000_050)
    end

    it "EMP-CREATE-03: uses the country's exponent when salary is assigned before country" do
      employee = build(:employee, country_code: nil, salary: nil)
      employee.salary = "1500000"
      employee.country_code = "JP"

      employee.valid?

      expect(employee.salary_minor).to eq(1_500_000)
    end

    it "EMP-CREATE-03: uses the country's exponent when country is assigned before salary" do
      employee = build(:employee, country_code: nil, salary: nil)
      employee.country_code = "JP"
      employee.salary = "1500000"

      employee.valid?

      expect(employee.salary_minor).to eq(1_500_000)
    end

    it "EMP-CREATE-03: strips surrounding whitespace" do
      employee = create(:employee, salary: " 2400000.50\n")

      expect(employee.salary_minor).to eq(240_000_050)
    end

    it "EMP-CREATE-03: rejects zero" do
      expect(errors_on(build(:employee, salary: "0"), :salary)).to eq([ "must be greater than 0" ])
    end

    [ "-5", "abc", 2_400_000, 2_400_000.5 ].each do |input|
      it "EMP-CREATE-03: rejects #{input.inspect}" do
        expect(errors_on(build(:employee, salary: input), :salary)).to be_present
      end
    end

    [
      [ "IN", "2400000.505", "must have at most 2 decimal places" ],
      [ "JP", "1500000.5", "must have at most 0 decimal places" ]
    ].each do |country_code, input, message|
      it "EMP-CREATE-03: rejects #{input.inspect} for #{country_code} as too many decimals" do
        employee = build(:employee, country_code: country_code, salary: input)

        expect(errors_on(employee, :salary)).to eq([ message ])
      end
    end

    [ nil, "ZZ" ].each do |country_code|
      it "EMP-CREATE-03: reports no format error when the country is #{country_code.inspect}" do
        employee = build(:employee, country_code: country_code, salary: "2400000.505")

        expect(errors_on(employee, :salary)).to be_empty
        expect(employee.errors[:country_code]).to be_present
      end
    end

    it "EMP-CREATE-03: caps salary_minor at 10**14" do
      expect(Employee::MAX_SALARY_MINOR).to eq(10**14)
    end

    it "EMP-CREATE-03: accepts exactly the maximum" do
      expect(errors_on(build(:employee, salary: "1000000000000.00"), :salary)).to be_empty
    end

    it "EMP-CREATE-03: rejects one minor unit above the maximum" do
      expect(errors_on(build(:employee, salary: "1000000000000.01"), :salary)).to be_present
    end

    it "EMP-CREATE-03: rejects an amount beyond 64 bits as a validation error" do
      employee = build(:employee, salary: "92233720368547758.08")

      expect(errors_on(employee, :salary)).to be_present
    end

    [ 0, -1, 10**14 + 1, 2**63 ].each do |minor|
      it "EMP-CREATE-03: rejects a directly assigned salary_minor of #{minor}" do
        employee = create(:employee)

        employee.salary_minor = minor

        expect(errors_on(employee, :salary)).to be_present
      end
    end

    it "EMP-CREATE-03: leaves the stored amount unchanged after an invalid update" do
      employee = create(:employee, salary: "2400000.00")

      expect(employee.update(salary: "abc")).to be(false)
      expect(employee.reload.salary_minor).to eq(240_000_000)
    end
  end

  describe "changing country" do
    let(:employee) { Employee.find(create(:employee, country_code: "IN", salary: "1000.00").id) }

    it "EMP-UPDATE-05: requires a salary" do
      expect(employee.update(country_code: "US")).to be(false)
      expect(employee.errors[:salary]).to eq([ "must be provided when country changes" ])
    end

    it "EMP-UPDATE-05: persists nothing when the salary is missing" do
      employee.update(country_code: "US")

      expect(employee.reload).to have_attributes(country_code: "IN", salary_minor: 100_000)
    end

    it "EMP-UPDATE-05: parses the new salary with the new country's exponent" do
      expect(employee.update(country_code: "JP", salary: "5000000")).to be(true)
      expect(employee.reload).to have_attributes(country_code: "JP", salary_minor: 5_000_000)
    end

    it "EMP-UPDATE-05: counts the same salary text sent with a new country as provided" do
      expect(employee.update(country_code: "US", salary: "1000.00")).to be(true)
    end

    it "EMP-UPDATE-05: needs no salary to update other fields" do
      expect(employee.update(first_name: "Anika")).to be(true)
    end

    [ "IN", " in " ].each do |country_code|
      it "EMP-UPDATE-05: needs no salary when the same country is re-sent as #{country_code.inspect}" do
        expect(employee.update(country_code: country_code)).to be(true)
      end
    end

    it "EMP-UPDATE-05: doesn't count a salary saved earlier on the same object" do
      employee = create(:employee, country_code: "IN")

      expect(employee.update(country_code: "US")).to be(false)
      expect(employee.errors[:salary]).to eq([ "must be provided when country changes" ])
    end
  end

  describe "hire_date" do
    around { |example| travel_to(Time.zone.local(2026, 6, 15, 12)) { example.run } }

    it "EMP-CREATE-06: accepts today" do
      expect(errors_on(build(:employee, hire_date: Date.new(2026, 6, 15)), :hire_date)).to be_empty
    end

    it "EMP-CREATE-06: rejects tomorrow" do
      employee = build(:employee, hire_date: Date.new(2026, 6, 16))

      expect(errors_on(employee, :hire_date)).to eq([ "can't be in the future" ])
    end
  end

  describe "terminated_on" do
    def terminated_on_errors(terminated_on)
      employee = build(:employee, :terminated, hire_date: Date.new(2021, 4, 12), terminated_on: terminated_on)
      errors_on(employee, :terminated_on)
    end

    it "EMP-TERM-05: rejects a date before the hire date" do
      expect(terminated_on_errors(Date.new(2021, 4, 11))).to be_present
    end

    it "EMP-TERM-05: accepts the hire date itself" do
      expect(terminated_on_errors(Date.new(2021, 4, 12))).to be_empty
    end

    it "EMP-TERM-05: accepts a date after the hire date" do
      expect(terminated_on_errors(Date.new(2021, 4, 13))).to be_empty
    end

    it "ADR-0004: is required when terminated" do
      expect(terminated_on_errors(nil)).to be_present
    end

    it "ADR-0004: must be blank when active" do
      employee = build(:employee, status: "active", terminated_on: Date.new(2024, 1, 31))

      expect(errors_on(employee, :terminated_on)).to be_present
    end
  end

  describe "#terminate!" do
    around { |example| travel_to(Time.utc(2026, 11, 28, 23, 59, 30)) { example.run } }

    it "EMP-TERM-02: terminates the employee as of today and keeps the record" do
      employee = create(:employee)

      employee.terminate!

      expect(Employee.find(employee.id)).to have_attributes(status: "terminated", terminated_on: Date.new(2026, 11, 28))
    end

    it "EMP-TERM-03: raises for a terminated employee and keeps the original date" do
      employee = create(:employee, :terminated, terminated_on: Date.new(2024, 1, 31))

      expect { employee.terminate! }.to raise_error(Employee::AlreadyTerminatedError)
      expect(employee.reload.terminated_on).to eq(Date.new(2024, 1, 31))
    end

    it "EMP-TERM-05: raises a validation error when today is before the hire date" do
      employee = create(:employee)
      employee.update_columns(hire_date: Date.new(2026, 12, 1)) # bad data, bypassing validations

      expect { employee.terminate! }.to raise_error(ActiveRecord::RecordInvalid)
      expect(employee.reload).to have_attributes(status: "active", terminated_on: nil)
    end
  end

  describe "status" do
    it "ADR-0004: rejects an unknown status with a validation error" do
      expect(errors_on(build(:employee, status: "on_leave"), :status)).to be_present
    end
  end

  describe ".active" do
    let!(:active) { create(:employee) }
    let!(:terminated) { create(:employee, :terminated) }

    it "ADR-0004: excludes terminated employees" do
      expect(Employee.active).to contain_exactly(active)
    end

    it "ADR-0004: is not applied by default" do
      expect(Employee.all).to contain_exactly(active, terminated)
    end
  end
end

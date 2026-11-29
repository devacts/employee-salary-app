# The API representation of an employee (docs/spec/api.md §2.1).
class EmployeeSerializer
  def initialize(employee)
    @employee = employee
  end

  def as_json(*)
    {
      id: employee.id,
      first_name: employee.first_name,
      last_name: employee.last_name,
      full_name: employee.full_name,
      email: employee.email,
      job_title: employee.job_title,
      department: employee.department,
      country_code: employee.country_code,
      salary: salary,
      employment_type: employee.employment_type,
      hire_date: employee.hire_date.iso8601,
      status: employee.status,
      terminated_on: employee.terminated_on&.iso8601,
      created_at: employee.created_at.utc.iso8601,
      updated_at: employee.updated_at.utc.iso8601
    }
  end

  private

  attr_reader :employee

  def salary
    currency = Country.find(employee.country_code).currency
    money = Money.new(minor: employee.salary_minor, currency: currency)

    { amount: money.amount, currency: money.currency }
  end
end

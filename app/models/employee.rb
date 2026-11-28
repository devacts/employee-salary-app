class Employee < ApplicationRecord
  # Terminated records are read-only, and can't be terminated twice (ADR 0004).
  class TerminatedError < StandardError; end
  class AlreadyTerminatedError < StandardError; end

  # In minor units. Low enough that SQLite can SUM 10,000 salaries at the cap
  # without overflowing a 64-bit integer. Also enforced by a CHECK constraint.
  MAX_SALARY_MINOR = 10**14
  EMPLOYMENT_TYPES = %w[full_time part_time contract].freeze

  enum :status, { active: "active", terminated: "terminated" }, validate: true

  normalizes :first_name, :last_name, with: ->(name) { name.strip }
  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :country_code, with: ->(code) { code.strip.upcase }

  before_validation :derive_department
  after_save :forget_salary_input

  validates :first_name, :last_name, :email, :job_title, :country_code, :employment_type, :hire_date,
            presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, allow_blank: true
  validates :job_title, inclusion: { in: ->(_) { JobTitle.all.map(&:title) } }, allow_blank: true
  validates :country_code, inclusion: { in: ->(_) { Country.all.map(&:code) } }, allow_blank: true
  validates :employment_type, inclusion: { in: EMPLOYMENT_TYPES }, allow_blank: true
  validates :hire_date,
            comparison: { less_than_or_equal_to: ->(_) { Date.current }, message: "can't be in the future" },
            allow_blank: true
  validates :terminated_on, presence: true, if: :terminated?
  validates :terminated_on, absence: true, if: :active?
  validates :terminated_on,
            comparison: { greater_than_or_equal_to: :hire_date, message: "can't be before hire date" },
            allow_blank: true, if: :hire_date
  validate :validate_salary

  # Takes the amount as a decimal string in the country's currency. It is converted
  # during validation, so it can be assigned before or after country_code.
  def salary=(input)
    @salary_input = input.is_a?(String) ? input.strip : input
    @salary_given = true
  end

  def full_name
    "#{first_name} #{last_name}"
  end

  def update_active!(attributes)
    raise TerminatedError, "A terminated employee can't be updated" if terminated?

    update!(attributes)
  end

  # Soft delete: the record is kept (ADR 0004).
  def terminate!
    raise AlreadyTerminatedError, "Employee is already terminated" if terminated?

    update!(status: :terminated, terminated_on: Date.current)
  end

  private

  def derive_department
    self.department = JobTitle.find(job_title)&.department
  end

  # Errors are plain strings because there is no `salary` reader for Rails to
  # interpolate into a symbolic message.
  def validate_salary
    if persisted? && country_code_changed? && !@salary_given
      errors.add(:salary, "must be provided when country changes")
    elsif @salary_given
      convert_salary_input
    else
      validate_salary_range
    end
  end

  def convert_salary_input
    return errors.add(:salary, "can't be blank") if @salary_input.blank?

    # Without a supported country the currency is unknown; country_code reports that.
    country = Country.find(country_code)
    return unless country

    self.salary_minor = Money.parse(@salary_input, currency: country.currency).minor
    validate_salary_range
  rescue Money::InvalidAmount => e
    errors.add(:salary, e.message)
  end

  def validate_salary_range
    if salary_minor.nil?
      errors.add(:salary, "can't be blank")
    elsif salary_minor <= 0
      errors.add(:salary, "must be greater than 0")
    elsif salary_minor > MAX_SALARY_MINOR
      errors.add(:salary, "is too large")
    end
  end

  def forget_salary_input
    @salary_input = @salary_given = nil
  end
end

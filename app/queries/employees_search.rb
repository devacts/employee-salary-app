# Filters, sorts and paginates the employee list (docs/spec/api.md §3.1).
class EmployeesSearch
  # `details` maps each invalid parameter to its messages.
  class InvalidParams < StandardError
    attr_reader :details

    def initialize(details)
      @details = details
      super("Invalid query parameters")
    end
  end

  Result = Data.define(:employees, :page, :per_page, :total_count, :total_pages)

  DEFAULT_PER_PAGE = 25
  MAX_PER_PAGE = 100
  DEFAULT_SORT = "last_name,first_name".freeze
  STATUSES = %w[active terminated all].freeze

  def self.ignoring_case(column)
    Arel::Nodes::InfixOperation.new("COLLATE", Employee.arel_table[column], Arel.sql("NOCASE"))
  end
  private_class_method :ignoring_case

  # The allow-list: only these expressions can reach ORDER BY.
  SORT_COLUMNS = {
    "last_name" => ignoring_case(:last_name),
    "first_name" => ignoring_case(:first_name),
    "hire_date" => Employee.arel_table[:hire_date],
    "job_title" => Employee.arel_table[:job_title],
    "country_code" => Employee.arel_table[:country_code],
    "salary" => Employee.arel_table[:salary_minor]
  }.freeze

  # The full name contains the first and last names, so it covers matches in either.
  # SQLite's LIKE has no escape character unless one is named.
  MATCHES_QUERY = <<~'SQL'.squish.freeze
    (first_name || ' ' || last_name) LIKE :pattern ESCAPE '\' OR email LIKE :pattern ESCAPE '\'
  SQL

  def initialize(params)
    @params = params
    @errors = {}
  end

  # Raises InvalidParams naming every invalid parameter.
  def call
    filters = { q: value("q")&.strip, country_code: parse_country_code, job_title: parse_job_title,
                status: parse_status }
    page = parse_positive_integer("page", default: 1)
    per_page = parse_positive_integer("per_page", default: DEFAULT_PER_PAGE)
    order = parse_sort
    raise InvalidParams.new(@errors) if @errors.any?

    paginate(filter(**filters), order: order, page: page, per_page: [ per_page, MAX_PER_PAGE ].min)
  end

  private

  # A parameter's string value, or nil when it is absent, blank or not a string.
  def value(name)
    input = @params[name]
    return input.presence if input.nil? || input.is_a?(String)

    invalid(name, "must be a single value")
  end

  # Records the error and returns nil.
  def invalid(name, message)
    (@errors[name] ||= []) << message
    nil
  end

  def parse_country_code
    code = value("country_code")&.upcase
    return code if code.nil? || Country.find(code)

    invalid("country_code", "is not a supported country")
  end

  def parse_job_title
    title = value("job_title")
    return title if title.nil? || JobTitle.find(title)

    invalid("job_title", "is not a known job title")
  end

  def parse_status
    status = value("status") || "active"
    return status if STATUSES.include?(status)

    invalid("status", "must be one of #{STATUSES.join(", ")}")
  end

  def parse_positive_integer(name, default:)
    input = value(name)
    return default unless input
    return input.to_i if input.match?(/\A\d+\z/) && input.to_i.positive?

    invalid(name, "must be a positive integer")
  end

  def parse_sort
    fields = (value("sort") || DEFAULT_SORT).split(",", -1)
    names = fields.map { |field| field.delete_prefix("-") }

    unless names.all? { |name| SORT_COLUMNS.key?(name) }
      return invalid("sort", "must be a list of: #{SORT_COLUMNS.keys.join(", ")}")
    end
    # A country that was supplied but is invalid is reported on country_code alone.
    if names.include?("salary") && @params["country_code"].blank?
      return invalid("sort", "by salary requires country_code")
    end

    fields.zip(names).map do |field, name|
      field.start_with?("-") ? SORT_COLUMNS[name].desc : SORT_COLUMNS[name].asc
    end
  end

  def filter(q:, country_code:, job_title:, status:)
    scope = status == "all" ? Employee.all : Employee.where(status: status)
    scope = scope.where(country_code: country_code) if country_code
    scope = scope.where(job_title: job_title) if job_title
    scope = scope.where(MATCHES_QUERY, pattern: "%#{Employee.sanitize_sql_like(q)}%") if q.present?
    scope
  end

  def paginate(scope, order:, page:, per_page:)
    total_count = scope.count
    offset = (page - 1) * per_page
    # Not querying past the end also keeps huge offsets away from the database.
    employees = offset < total_count ? scope.order(*order, :id).offset(offset).limit(per_page) : scope.none
    total_pages = (total_count + per_page - 1) / per_page

    Result.new(employees:, page:, per_page:, total_count:, total_pages:)
  end
end

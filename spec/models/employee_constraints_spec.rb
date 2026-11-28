require "rails_helper"

# Database constraints only: raw SQL, so model validations and type casting can't intervene.
RSpec.describe "employees table constraints" do
  let(:connection) { ActiveRecord::Base.connection }

  let(:valid_row) do
    {
      first_name: "Asha",
      last_name: "Rao",
      email: "asha.rao@example.com",
      job_title: "Software Engineer",
      department: "Engineering",
      country_code: "IN",
      salary_minor: 240_000_000,
      employment_type: "full_time",
      hire_date: "2021-04-12",
      status: "active",
      terminated_on: nil,
      created_at: "2026-06-15 12:00:00",
      updated_at: "2026-06-15 12:00:00"
    }
  end

  def insert_row(row)
    values = row.values.map { |value| connection.quote(value) }
    connection.execute("INSERT INTO employees (#{row.keys.join(', ')}) VALUES (#{values.join(', ')})")
  end

  # `literal` goes into the SQL as written, so SQLite itself decides how to store it.
  def insert_with_salary_literal(literal)
    row = valid_row.except(:salary_minor)
    values = row.values.map { |value| connection.quote(value) }
    connection.execute(
      "INSERT INTO employees (#{row.keys.join(', ')}, salary_minor) VALUES (#{values.join(', ')}, #{literal})"
    )
  end

  def violate_check
    raise_error(ActiveRecord::StatementInvalid, /CHECK constraint failed/)
  end

  it "ADR-0005: accepts a valid row" do
    expect { insert_row(valid_row) }.not_to raise_error
  end

  describe "NOT NULL" do
    %i[
      first_name last_name email job_title department country_code salary_minor
      employment_type hire_date status created_at updated_at
    ].each do |column|
      it "ADR-0005: requires #{column}" do
        expect { insert_row(valid_row.merge(column => nil)) }
          .to raise_error(ActiveRecord::NotNullViolation, /employees\.#{column}/)
      end
    end
  end

  describe "email" do
    it "ADR-0005: is unique" do
      insert_row(valid_row)

      expect { insert_row(valid_row) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "salary_minor" do
    [
      [ "zero", "0" ],
      [ "a negative amount", "-1" ],
      [ "one above the maximum", "100000000000001" ],
      [ "2^63, which SQLite would store as REAL", "9223372036854775808" ],
      [ "a fraction", "1.5" ]
    ].each do |description, literal|
      it "ADR-0005: rejects #{description}" do
        expect { insert_with_salary_literal(literal) }.to violate_check
      end
    end

    it "ADR-0005: stores the maximum exactly, as an integer" do
      insert_with_salary_literal("100000000000000")

      row = connection.select_rows("SELECT salary_minor, typeof(salary_minor) FROM employees").first

      expect(row).to eq([ 100_000_000_000_000, "integer" ])
    end
  end

  describe "employment_type" do
    it "ADR-0005: rejects an unknown value" do
      expect { insert_row(valid_row.merge(employment_type: "intern")) }.to violate_check
    end
  end

  describe "status and terminated_on" do
    it "ADR-0005: defaults status to active" do
      insert_row(valid_row.except(:status))

      expect(connection.select_value("SELECT status FROM employees")).to eq("active")
    end

    it "ADR-0005: rejects an unknown status" do
      expect { insert_row(valid_row.merge(status: "on_leave")) }.to violate_check
    end

    it "ADR-0004: rejects an active employee with terminated_on" do
      expect { insert_row(valid_row.merge(terminated_on: "2024-01-31")) }.to violate_check
    end

    it "ADR-0004: rejects a terminated employee without terminated_on" do
      expect { insert_row(valid_row.merge(status: "terminated")) }.to violate_check
    end

    it "EMP-TERM-05: rejects terminated_on before hire_date" do
      row = valid_row.merge(status: "terminated", terminated_on: "2021-04-11")

      expect { insert_row(row) }.to violate_check
    end

    it "EMP-TERM-05: accepts terminated_on equal to hire_date" do
      row = valid_row.merge(status: "terminated", terminated_on: "2021-04-12")

      expect { insert_row(row) }.not_to raise_error
    end
  end
end

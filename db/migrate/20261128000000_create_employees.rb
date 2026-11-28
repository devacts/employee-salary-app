# Employee table with its integrity rules in the database, so they also hold for
# bulk inserts that skip model validations (ADR 0004, 0005).
class CreateEmployees < ActiveRecord::Migration[8.1]
  def change
    create_table :employees do |t|
      t.string :first_name, null: false
      t.string :last_name, null: false
      t.string :email, null: false
      t.string :job_title, null: false
      t.string :department, null: false
      t.string :country_code, limit: 2, null: false
      t.integer :salary_minor, limit: 8, null: false
      t.string :employment_type, null: false
      t.date :hire_date, null: false
      t.string :status, null: false, default: "active"
      t.date :terminated_on
      t.timestamps

      # The upper bound matches Employee::MAX_SALARY_MINOR. SQLite stores integers
      # beyond 64 bits, and fractions, as REAL; neither may reach this column.
      t.check_constraint "typeof(salary_minor) = 'integer' AND salary_minor > 0 " \
                         "AND salary_minor <= 100000000000000",
                         name: "employees_salary_minor_range"
      t.check_constraint "employment_type IN ('full_time', 'part_time', 'contract')",
                         name: "employees_employment_type_allowed"
      t.check_constraint "status IN ('active', 'terminated')", name: "employees_status_allowed"
      t.check_constraint "(status = 'active' AND terminated_on IS NULL) OR " \
                         "(status = 'terminated' AND terminated_on IS NOT NULL)",
                         name: "employees_terminated_on_matches_status"
      t.check_constraint "terminated_on IS NULL OR terminated_on >= hire_date",
                         name: "employees_terminated_on_after_hire_date"

      t.index :email, unique: true
      t.index [ :country_code, :job_title ]
      t.index [ :country_code, :salary_minor ]
      t.index :status
      t.index [ :last_name, :first_name ]
    end
  end
end

# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_28_000000) do
  create_table "employees", force: :cascade do |t|
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "email", null: false
    t.string "job_title", null: false
    t.string "department", null: false
    t.string "country_code", limit: 2, null: false
    t.integer "salary_minor", limit: 8, null: false
    t.string "employment_type", null: false
    t.date "hire_date", null: false
    t.string "status", default: "active", null: false
    t.date "terminated_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["country_code", "job_title"], name: "index_employees_on_country_code_and_job_title"
    t.index ["country_code", "salary_minor"], name: "index_employees_on_country_code_and_salary_minor"
    t.index ["email"], name: "index_employees_on_email", unique: true
    t.index ["last_name", "first_name"], name: "index_employees_on_last_name_and_first_name"
    t.index ["status"], name: "index_employees_on_status"
    t.check_constraint "(status = 'active' AND terminated_on IS NULL) OR (status = 'terminated' AND terminated_on IS NOT NULL)", name: "employees_terminated_on_matches_status"
    t.check_constraint "employment_type IN ('full_time', 'part_time', 'contract')", name: "employees_employment_type_allowed"
    t.check_constraint "status IN ('active', 'terminated')", name: "employees_status_allowed"
    t.check_constraint "terminated_on IS NULL OR terminated_on >= hire_date", name: "employees_terminated_on_after_hire_date"
    t.check_constraint "typeof(salary_minor) = 'integer' AND salary_minor > 0 AND salary_minor <= 100000000000000", name: "employees_salary_minor_range"
  end
end

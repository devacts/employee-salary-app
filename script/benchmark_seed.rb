# SEED-08: compares a create! loop with insert_all! for 10,000 employees (ADR 0009).
#
#   bin/rails runner script/benchmark_seed.rb
#
# Runs against a throwaway SQLite file in tmp/, never the app's database.
require "etc"

abort "Refusing to benchmark in production" if Rails.env.production?

database = Rails.root.join("tmp/benchmark_seed.sqlite3").to_s
remove_database = -> { Dir.glob("#{database}*").each { |file| File.delete(file) } }

# Wall-clock seconds taken by the block.
def seconds_taken
  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  yield
  Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
end

remove_database.call
ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: database)
abort "Not connected to the throwaway database" unless ActiveRecord::Base.connection_db_config.database == database

# SQL logging would dominate the timings in development.
ActiveRecord::Base.logger = nil
ActiveRecord::Schema.verbose = false
load Rails.root.join("db/schema.rb")

begin
  seeder = EmployeeSeeder.new(random: Random.new(42), reference_date: Date.current)
  seeder_seconds = seconds_taken { seeder.call }

  # Both methods below write these same rows, generated beforehand.
  rows = Employee.order(:id).map { |employee| employee.attributes.except("id") }

  Employee.delete_all
  create_seconds = seconds_taken do
    rows.each { |row| Employee.create!(row) }
  end
  abort "create! loop wrote #{Employee.count} rows" unless Employee.count == rows.size

  Employee.delete_all
  insert_seconds = seconds_taken do
    Employee.transaction do
      rows.each_slice(EmployeeSeeder::BATCH_SIZE) { |batch| Employee.insert_all!(batch) }
    end
  end
  abort "insert_all! wrote #{Employee.count} rows" unless Employee.count == rows.size

  cpu = IO.popen([ "sysctl", "-n", "machdep.cpu.brand_string" ], &:read).strip if RUBY_PLATFORM.include?("darwin")

  puts "Machine: #{cpu || RUBY_PLATFORM}, #{Etc.nprocessors} cores; Ruby #{RUBY_VERSION}, " \
       "Rails #{Rails.version}, SQLite #{ActiveRecord::Base.connection.database_version}; #{Rails.env}, SQL log off"
  puts "Rows: #{rows.size}"
  puts format("create! loop (one transaction per row)  %7.2f s", create_seconds)
  puts format("insert_all! (slices, one transaction)   %7.2f s", insert_seconds)
  puts format("insert_all! is %.0fx faster", create_seconds / insert_seconds)
  puts format("EmployeeSeeder end to end               %7.2f s (generate, delete, insert)", seeder_seconds)
ensure
  ActiveRecord::Base.connection_pool.disconnect!
  remove_database.call
end

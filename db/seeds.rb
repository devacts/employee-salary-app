EmployeeSeeder.new(random: Random.new(42), reference_date: Date.current, force: ENV["FORCE_SEED"] == "1").call

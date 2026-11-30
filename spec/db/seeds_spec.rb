require "rails_helper"

RSpec.describe "db/seeds.rb" do
  before { travel_to Time.utc(2026, 6, 15, 12) }

  # Replaces the seeder and records the arguments db/seeds.rb builds it with.
  def seeder_arguments
    arguments = nil
    allow(EmployeeSeeder).to receive(:new) do |**given|
      arguments = given
      instance_double(EmployeeSeeder, call: nil)
    end

    Rails.application.load_seed
    arguments
  end

  def with_force_seed(value)
    original = ENV["FORCE_SEED"]
    ENV["FORCE_SEED"] = value
    yield
  ensure
    ENV["FORCE_SEED"] = original
  end

  it "SEED-01: creates exactly 10,000 employees with default settings" do
    expect { Rails.application.load_seed }.to change(Employee, :count).from(0).to(10_000)
  end

  it "SEED-03: passes a fixed random seed and today as the reference date" do
    arguments = seeder_arguments

    expect(arguments[:random]).to be_a(Random).and have_attributes(seed: 42)
    expect(arguments[:reference_date]).to eq(Date.new(2026, 6, 15))
  end

  it "SEED-09: does not force the seeder by default" do
    with_force_seed(nil) do
      expect(seeder_arguments[:force]).to be(false)
    end
  end

  it "SEED-09: does not force the seeder for FORCE_SEED=0" do
    with_force_seed("0") do
      expect(seeder_arguments[:force]).to be(false)
    end
  end

  it "SEED-09: forces the seeder when FORCE_SEED=1" do
    with_force_seed("1") do
      expect(seeder_arguments[:force]).to be(true)
    end
  end

  it "SEED-09: never seeds automatically when the production database is prepared" do
    primary = ActiveRecord::Base.configurations.configs_for(env_name: "production", name: "primary")

    expect(primary.seeds?).to be(false)
  end
end

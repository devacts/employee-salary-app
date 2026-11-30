require "rails_helper"

RSpec.describe "JobTitle" do
  describe ".all" do
    it "ADR-0006: lists exactly the v1 job titles with their departments" do
      rows = JobTitle.all.map { |job_title| [ job_title.title, job_title.department ] }

      expect(rows).to contain_exactly(
        [ "Software Engineer", "Engineering" ],
        [ "Senior Software Engineer", "Engineering" ],
        [ "Staff Software Engineer", "Engineering" ],
        [ "Engineering Manager", "Engineering" ],
        [ "QA Engineer", "Engineering" ],
        [ "Product Manager", "Product" ],
        [ "Senior Product Manager", "Product" ],
        [ "Product Designer", "Design" ],
        [ "Account Executive", "Sales" ],
        [ "Sales Manager", "Sales" ],
        [ "HR Business Partner", "HR" ],
        [ "Financial Analyst", "Finance" ]
      )
    end
  end

  describe "seed settings" do
    it "ADR-0009: has a positive integer headcount weight for every title" do
      expect(JobTitle.all.map(&:headcount_weight)).to all(be_an(Integer).and(be_positive))
    end

    it "ADR-0009: has an integer salary band with the minimum below the maximum for every title" do
      bands = JobTitle.all.map { |job_title| [ job_title.salary_min, job_title.salary_max ] }

      expect(bands).to all(satisfy do |low, high|
        low.is_a?(Integer) && high.is_a?(Integer) && low.positive? && low < high
      end)
    end
  end

  describe ".find" do
    it "ADR-0006: finds a job title by its title" do
      expect(JobTitle.find("Product Designer")).to have_attributes(title: "Product Designer", department: "Design")
    end

    it "ADR-0006: returns nil for an unknown title" do
      expect(JobTitle.find("SDE")).to be_nil
    end

    it "ADR-0006: returns nil for nil" do
      expect(JobTitle.find(nil)).to be_nil
    end
  end
end

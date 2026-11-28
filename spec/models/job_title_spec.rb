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

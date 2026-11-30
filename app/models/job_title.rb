# Registry of allowed job titles, backed by config/job_titles.yml (ADR 0006).
class JobTitle < Data.define(:title, :department, :headcount_weight, :salary_min, :salary_max)
  PATH = Rails.root.join("config/job_titles.yml")

  def self.all
    @all ||= YAML.load_file(PATH, symbolize_names: true).map { |attributes| new(**attributes) }.freeze
  end

  def self.find(title)
    all.find { |job_title| job_title.title == title }
  end
end

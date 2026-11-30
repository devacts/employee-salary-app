# One country's pay summary and job title breakdown (api.md §4.2).
class CountrySummarySerializer
  def initialize(country, summary:, job_titles:)
    @country = country
    @summary = summary
    @job_titles = job_titles
  end

  def as_json(*)
    {
      country_code: country.code,
      country_name: country.name,
      currency: country.currency,
      headcount: summary.headcount,
      salary: salary_figures(summary, :min, :max, :average, :median),
      job_titles: job_titles.map { |row| job_title(row) }
    }
  end

  private

  attr_reader :country, :summary, :job_titles

  def job_title(row)
    {
      job_title: row.job_title,
      department: JobTitle.find(row.job_title).department,
      headcount: row.headcount,
      salary: salary_figures(row, :min, :max, :average)
    }
  end

  def salary_figures(source, *names)
    names.index_with { |name| MoneySerializer.new(source.public_send(name), currency: country.currency).as_json }
  end
end

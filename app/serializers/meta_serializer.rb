# The supported countries, job titles and enumerated values (api.md §5). Seed settings
# in the registries are not exposed.
class MetaSerializer
  def as_json(*)
    {
      countries: Country.all.map { |country| country.to_h.slice(:code, :name, :currency, :exponent) },
      job_titles: JobTitle.all.map { |job_title| job_title.to_h.slice(:title, :department) },
      departments: JobTitle.all.map(&:department).uniq.sort,
      employment_types: Employee::EMPLOYMENT_TYPES,
      statuses: Employee.statuses.keys
    }
  end
end

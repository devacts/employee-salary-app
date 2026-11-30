# Registry of supported countries, backed by config/countries.yml (ADR 0003, 0009).
class Country < Data.define(:code, :name, :currency, :exponent, :headcount_weight, :salary_multiplier)
  PATH = Rails.root.join("config/countries.yml")

  def self.all
    @all ||= YAML.load_file(PATH, symbolize_names: true).map do |attributes|
      # BigDecimal keeps the multiplier exact, and raises if it was loaded as a Float.
      new(**attributes, salary_multiplier: BigDecimal(attributes.fetch(:salary_multiplier)))
    end.freeze
  end

  def self.find(code)
    all.find { |country| country.code == code }
  end

  # Raises KeyError for an unsupported currency: guessing an exponent would corrupt amounts.
  def self.exponent_for(currency)
    country = all.find { |candidate| candidate.currency == currency }
    raise KeyError, "unsupported currency: #{currency.inspect}" unless country

    country.exponent
  end
end

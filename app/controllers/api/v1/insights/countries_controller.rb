module Api
  module V1
    module Insights
      # Salary insights per country, over active employees only (api.md §4).
      class CountriesController < BaseController
        def index
          rows = SalaryInsights::HeadcountByCountry.new.call

          render json: HeadcountOverviewSerializer.new(rows).as_json
        end

        def show
          # ASCII only, so that no other character can upcase into a supported code.
          country = Country.find(params[:country_code].upcase(:ascii))
          return render_country_not_supported unless country

          serializer = CountrySummarySerializer.new(
            country,
            summary: SalaryInsights::CountrySummary.new(country.code).call,
            job_titles: SalaryInsights::JobTitlesInCountry.new(country.code).call
          )

          render json: { data: serializer.as_json }
        end

        private

        def render_country_not_supported
          render_error(status: :not_found, code: "country_not_supported", message: "Country is not supported")
        end
      end
    end
  end
end

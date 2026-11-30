module Api
  module V1
    # Reference data for the UI's forms and filters (api.md §5).
    class MetaController < BaseController
      def show
        render json: { data: MetaSerializer.new.as_json }
      end
    end
  end
end

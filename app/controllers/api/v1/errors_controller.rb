module Api
  module V1
    class ErrorsController < BaseController
      # Target of the catch-all route for unknown API paths.
      def not_found
        render_not_found
      end
    end
  end
end

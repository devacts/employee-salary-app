module Api
  module V1
    # Every API error uses the one envelope in docs/spec/api.md §1.
    class BaseController < ApplicationController
      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

      private

      def render_not_found
        render_error(status: :not_found, code: "not_found", message: "Resource not found")
      end

      def render_error(status:, code:, message:)
        render json: { error: { code: code, message: message } }, status: status
      end
    end
  end
end

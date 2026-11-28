module Api
  module V1
    # Every API error uses the one envelope in docs/spec/api.md §1.
    class BaseController < ApplicationController
      # Rails would otherwise wrap a JSON body lacking its root key, hiding the mistake.
      wrap_parameters false

      rescue_from ActionDispatch::Http::Parameters::ParseError do
        render_bad_request("Request body is not valid JSON")
      end
      rescue_from ActionController::ParameterMissing do |error|
        render_bad_request("Missing or invalid parameter: #{error.param}")
      end
      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
      rescue_from ActiveRecord::RecordInvalid do |error|
        render_validation_failed(error.record.class, error.record.errors.messages)
      end

      private

      def render_bad_request(message)
        render_error(status: :bad_request, code: "bad_request", message: message)
      end

      def render_not_found
        render_error(status: :not_found, code: "not_found", message: "Resource not found")
      end

      def render_validation_failed(model, details)
        render_error(
          status: :unprocessable_content,
          code: "validation_failed",
          message: "#{model.model_name.human} could not be saved",
          details: details
        )
      end

      # `details` is only present for field-level errors.
      def render_error(status:, code:, message:, details: nil)
        render json: { error: { code: code, message: message, details: details }.compact }, status: status
      end
    end
  end
end

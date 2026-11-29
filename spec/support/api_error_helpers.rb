# Assertions for the one error envelope (api.md §1).
module ApiErrorHelpers
  # `details` is expected only when given: it is present only for field-level errors.
  def expect_error_envelope(status, code, message: a_string_matching(/\S/), details: nil)
    expect(response).to have_http_status(status)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to match(
      "error" => { "code" => code, "message" => message, "details" => details }.compact
    )
  end

  def expect_employee_validation_failed(details)
    expect_error_envelope(
      :unprocessable_content, "validation_failed", message: "Employee could not be saved", details: details
    )
  end
end

RSpec.configure do |config|
  config.include ApiErrorHelpers, type: :request
end

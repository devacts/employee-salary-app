# Serves the frontend app for "/" and page URLs; React handles routing in the browser (ADR 0001).
class HomeController < ApplicationController
  NOT_BUILT_MESSAGE = "Frontend not built: public/app.html is missing. " \
                      "Run npm run dev in frontend/ and open http://localhost:5173, or run bin/build-frontend."

  def index
    page = Rails.public_path.join("app.html")
    return frontend_not_built unless page.exist?

    send_file page, type: "text/html", disposition: "inline"
    # A cached copy would keep pointing at the previous deploy's asset files.
    expires_now
  end

  private

  def frontend_not_built
    Rails.logger.error(NOT_BUILT_MESSAGE)
    render plain: NOT_BUILT_MESSAGE, status: :service_unavailable
  end
end

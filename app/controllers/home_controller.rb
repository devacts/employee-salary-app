# Serves the frontend app for "/" and page URLs; React handles routing in the browser (ADR 0001).
class HomeController < ApplicationController
  def index
    send_file Rails.public_path.join("app.html"), type: "text/html", disposition: "inline"
    # A cached copy would keep pointing at the previous deploy's asset files.
    expires_now
  end
end

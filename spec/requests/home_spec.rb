require "rails_helper"

# In production the Vite build sits in public/ and React handles the client-side routes (ADR 0001).
RSpec.describe "Home", type: :request do
  let(:app_html) { "<!doctype html><div id=\"root\"></div>" }
  let(:browser_accept) { "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" }
  let(:browser_headers) { { "Accept" => browser_accept } }

  # The frontend is not built for tests, so a stand-in app.html lives in a temporary public/.
  around do |example|
    Dir.mktmpdir do |dir|
      @public_dir = Pathname(dir)
      example.run
    end
  end

  before do
    @public_dir.join("app.html").write(app_html)
    allow(Rails).to receive(:public_path).and_return(@public_dir)
  end

  it "ADR 0001: / returns the app with Cache-Control: no-cache" do
    get "/", headers: browser_headers

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/html")
    expect(response.body).to eq(app_html)
    expect(response.headers["Cache-Control"]).to eq("no-cache")
  end

  it "ADR 0001: serves the app's HTML on a client-side route" do
    get "/employees/42", headers: browser_headers

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/html")
    expect(response.body).to eq(app_html)
  end

  # A cached app.html would keep pointing at the previous deploy's asset files.
  it "ADR 0001: tells browsers to revalidate the app's HTML" do
    get "/employees/42", headers: browser_headers

    expect(response.headers["Cache-Control"]).to eq("no-cache")
  end

  it "ADR 0001: keeps the JSON not_found for an unknown API path, even when HTML is accepted" do
    get "/api/v1/nope", headers: browser_headers

    expect_error_envelope(:not_found, "not_found")
  end

  it "ADR 0001: does not serve the app under /api outside v1" do
    get "/api/v2/employees", headers: browser_headers

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(app_html)
  end

  # A missing script or image must stay a 404 rather than come back as a page.
  it "ADR 0001: does not serve the app to a request that does not want HTML" do
    get "/assets/missing.js", headers: { "Accept" => "*/*" }

    expect(response).to have_http_status(:not_found)
  end

  it "ADR 0001: does not serve the app to a non-GET request" do
    post "/employees/42", headers: browser_headers

    expect(response).to have_http_status(:not_found)
  end

  it "ADR 0001: leaves the /up health check alone" do
    get "/up", headers: browser_headers

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(app_html)
  end

  context "when the frontend is not built" do
    before { @public_dir.join("app.html").delete }

    def expect_not_built_message
      expect(response).to have_http_status(:service_unavailable)
      expect(response.media_type).to eq("text/plain")
      expect(response.body).to include("Frontend not built", "app.html", "bin/build-frontend", "npm run dev", ":5173")
    end

    it "ADR 0001: / explains that the frontend isn't built and how to fix it" do
      get "/", headers: browser_headers

      expect_not_built_message
    end

    it "ADR 0001: a client-side route gives the same explanation" do
      get "/employees/1", headers: browser_headers

      expect_not_built_message
    end

    it "ADR 0001: logs an error naming the missing file" do
      expect(Rails.logger).to receive(:error).with(/app\.html/)

      get "/", headers: browser_headers
    end
  end
end

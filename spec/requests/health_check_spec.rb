require "rails_helper"

# Pipeline check: proves the app boots and request specs run.
RSpec.describe "Health check", type: :request do
  it "responds 200 on /up" do
    get "/up"

    expect(response).to have_http_status(:ok)
  end
end

require "rails_helper"

RSpec.describe "GET /users (Opini F6)" do
  it "redirects browsers to the sign-up form" do
    get "/users", headers: { "Accept" => "text/html,application/xhtml+xml" }

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/enter?state=new-user")
  end

  it "keeps serving the internal JSON API to non-browser clients" do
    get "/users", headers: { "Accept" => "application/json" }

    expect(response).not_to be_redirect
    expect(response.media_type).to eq("application/json")
  end
end

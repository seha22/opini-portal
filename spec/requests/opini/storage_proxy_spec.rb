require "rails_helper"

RSpec.describe "Opini storage proxy" do
  let(:bucket) { "opini-test-bucket" }
  let(:credentials) do
    { provider: "AWS", aws_access_key_id: "x", aws_secret_access_key: "y", region: "us-east-1" }
  end

  before do
    Fog.mock!
    Fog::Mock.reset
    allow(CarrierWave::Uploader::Base).to receive(:fog_credentials).and_return(credentials)
    allow(ApplicationConfig).to receive(:[]).and_call_original
    allow(ApplicationConfig).to receive(:[]).with("AWS_ID").and_return("x")
    allow(ApplicationConfig).to receive(:[]).with("AWS_BUCKET_NAME").and_return(bucket)
    storage = Fog::Storage.new(credentials)
    dir = storage.directories.create(key: bucket)
    dir.files.create(key: "uploads/articles/abc.png", body: "PNGDATA", content_type: "image/png")
  end

  after { Fog.unmock! }

  context "when enabled" do
    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("OPINI_STORAGE_PROXY").and_return("true")
    end

    it "streams an existing upload with long cache headers" do
      get "/storage/uploads/articles/abc.png"
      expect(response).to have_http_status(:ok)
      expect(response.body).to eq("PNGDATA")
      expect(response.media_type).to eq("image/png")
      expect(response.headers["Cache-Control"]).to include("max-age=31536000")
    end

    it "returns 404 for a missing key" do
      get "/storage/uploads/articles/missing.png"
      expect(response).to have_http_status(:not_found)
    end

    it "refuses keys outside uploads/" do
      get "/storage/secret/thing.txt"
      expect(response).to have_http_status(:not_found)
    end
  end

  context "when disabled" do
    it "returns 404" do
      get "/storage/uploads/articles/abc.png"
      expect(response).to have_http_status(:not_found)
    end
  end
end

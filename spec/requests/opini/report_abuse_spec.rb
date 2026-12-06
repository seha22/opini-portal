require "rails_helper"

RSpec.describe "Opini report abuse page (F5)" do
  it "renders the Indonesian template when the locale is id" do
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    get "/report-abuse"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Terima kasih telah melaporkan")
    expect(response.body).not_to include("Thank you for reporting")
  end

  it "keeps the English template for English" do
    get "/report-abuse"
    expect(response.body).to include("Thank you for reporting any abuse")
  end

  {
    "fr" => ["Merci de signaler", "Envoyer le signalement"],
    "pt" => ["Obrigado por denunciar", "Enviar denúncia"]
  }.each do |locale, (message, submit)|
    it "renders the introduction and report form in #{locale}" do
      allow(Settings::UserExperience).to receive(:default_locale).and_return(locale)
      get "/report-abuse"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(message)
      expect(response.body).to include('name="feedback_message[category]"')
      expect(response.body).to include(submit)
    end
  end

  it "displays all five selectable report reasons in Indonesian" do
    allow(Settings::UserExperience).to receive(:default_locale).and_return("id")
    get "/report-abuse"
    expect(response).to have_http_status(:ok)
    form = Nokogiri::HTML(response.body)
    reasons = form.css('input[name="feedback_message[category]"]').to_h do |option|
      [option["value"], form.at_css("label[for='#{option['id']}']").text.strip]
    end
    expect(reasons).to eq(
      "rude or vulgar" => "Kasar atau vulgar",
      "harassment" => "Pelecehan atau ujaran kebencian",
      "spam" => "Spam atau pelanggaran hak cipta",
      "listings" => "Iklan atau listing yang melanggar",
      "other" => "Lainnya",
    )
  end
end

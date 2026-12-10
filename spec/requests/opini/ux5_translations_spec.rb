require "rails_helper"

# Fork Opini Portal (UX5): sisa terjemahan alur daftar/konfirmasi/lupa sandi dan label "Joined" di JS.
RSpec.describe "Opini UX5 terjemahan" do
  before { allow(Settings::UserExperience).to receive(:default_locale).and_return("id") }

  # Permintaan dengan locale id menetapkan I18n.locale secara global; kembalikan agar spec lain tidak terpengaruh.
  around { |example| I18n.with_locale(I18n.locale) { example.run } }

  describe "GET /confirm-email" do
    it "renders every label in Indonesian and escapes the email" do
      get "/confirm-email", params: { email: "<b>x</b>@example.com" }
      expect(response).to have_http_status(:ok)
      body = response.body
      expect(body).to include("Konfirmasi alamat email Anda")
      expect(body).to include("Klik di sini")
      expect(body).to include("Kirim ulang")
      expect(body).to include("Tutup")
      expect(body).not_to include("Great! Now confirm", "Click here", "Resend", "<b>x</b>@example.com")
    end
  end

  describe "GET /users/password/edit" do
    it "renders the change password form in Indonesian" do
      user = create(:user)
      sign_in user
      get edit_user_password_path(reset_password_token: user.send_reset_password_instructions)
      expect(response.body).to include("Ubah kata sandi Anda")
      expect(response.body).to include("Kata sandi baru")
      expect(response.body).to include("Ubah kata sandi saya")
      expect(response.body).not_to include("Change your password")
    end
  end

  describe "devise mailers" do
    let(:user) { create(:user) }

    around { |example| I18n.with_locale(:id, &example) }

    it "reset password instructions are in Indonesian" do
      body = DeviseMailer.reset_password_instructions(user, "token").body.to_s
      expect(body).to include("Seseorang meminta tautan untuk mengubah kata sandi Anda")
      expect(body).not_to include("Someone has requested")
    end

    it "confirmation instructions are in Indonesian" do
      body = DeviseMailer.confirmation_instructions(user, "token").body.to_s
      expect(body).to include("Konfirmasi akun saya")
      expect(body).not_to include("Confirm my account")
    end
  end

  describe "label Joined untuk JS (core.joined)" do
    it "is available in every supported locale" do
      expected = { id: "Bergabung", en: "Joined", fr: "Inscrit le", pt: "Entrou em" }
      expected.each do |locale, text|
        expect(I18n.t("core.joined", locale: locale)).to eq(text)
      end
    end
  end
end

require "rails_helper"

# Fork Opini Portal (UX2): bahasa Indonesia untuk tanggal, /faq, halaman masuk/daftar, istilah baku, username.
RSpec.describe "Opini UX2 bahasa dan identitas" do
  before { allow(Settings::UserExperience).to receive(:default_locale).and_return("id") }

  # Permintaan dengan locale id menetapkan I18n.locale secara global; kembalikan agar spec lain tidak terpengaruh.
  around { |example| I18n.with_locale(I18n.locale) { example.run } }

  describe "tanggal dan waktu (UX-05a)" do
    it "formats dates with Indonesian month names" do
      I18n.with_locale(:id) do
        expect(I18n.l(Date.new(2026, 12, 6), format: "%-d %b %Y")).to eq("6 Des 2026")
        expect(I18n.l(Date.new(2026, 5, 1), format: "%-d %B %Y")).to eq("1 Mei 2026")
        expect(I18n.l(Date.new(2026, 12, 6), format: "%A")).to eq("Minggu")
      end
    end

    it "formats the existing time formats in Indonesian" do
      I18n.with_locale(:id) do
        time = Time.utc(2026, 12, 9, 10)
        expect(I18n.l(time, format: :short)).to eq("9 Des")
        expect(I18n.l(time, format: :short_with_year)).to eq("9 Des 2026")
      end
    end

    it "uses distance_in_words without the word lalu for time_ago_in_words" do
      I18n.with_locale(:id) do
        expect(ApplicationController.helpers.time_ago_in_words(2.hours.ago)).to eq("sekitar 2 jam")
        expect(ApplicationController.helpers.time_ago_in_words(5.minutes.ago)).to eq("5 menit")
        expect(ApplicationController.helpers.time_ago_in_words(20.seconds.ago)).to eq("kurang dari semenit")
      end
    end

    it "keeps distance_in_words_ago unchanged" do
      expect(I18n.t("datetime.distance_in_words_ago.about_x_hours", count: 2, locale: :id)).to eq("sekitar 2 jam lalu")
    end

    it "has the same keys in distance_in_words as in distance_in_words_ago" do
      ago = I18n.t("datetime.distance_in_words_ago", locale: :id).keys
      expect(I18n.t("datetime.distance_in_words", locale: :id).keys).to match_array(ago)
    end

    it "renders the local_date header helper in Indonesian" do
      I18n.with_locale(:id) do
        html = ApplicationController.helpers.local_date(Time.utc(2026, 12, 9, 10), show_year: false)
        expect(html).to include(">9 Des<")
      end
    end
  end

  describe "label dukung (boost)" do
    it "reads Dukung tulisan ini instead of Dorong" do
      expect(I18n.t("views.articles.boost.label", locale: :id)).to eq("Dukung tulisan ini")
      expect(I18n.t("views.articles.boost.aria_label", locale: :id)).to eq("Dukung tulisan ini")
    end
  end

  describe "GET /faq (UX-06b)" do
    it "renders the Indonesian navigation page without placeholder text" do
      get "/faq"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Pertanyaan Umum")
      expect(response.body).not_to include("just a placeholder")
      expect(response.body).not_to include("The production")
      {
        "/about" => "Tentang Portal", "/code-of-conduct" => "Pedoman Komunitas", "/contact" => "Kontak Pengaduan",
        "/terms" => "Ketentuan Penggunaan", "/privacy" => "Kebijakan Privasi", "/report-abuse" => "Laporkan Pelanggaran"
      }.each do |path, label|
        expect(response.body).to include(%(<a href="#{path}">#{label}</a>))
      end
    end

    it "keeps the English placeholder for English" do
      allow(Settings::UserExperience).to receive(:default_locale).and_return("en")
      get "/faq"
      expect(response.body).to include("placeholder")
    end
  end

  describe "halaman masuk dan daftar (UX-06c)" do
    it "renders /enter without English hardcoded labels" do
      get "/enter"
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Welcome!")
      expect(response.body).not_to include(">Password<")
      expect(response.body).not_to include("Remember me")
    end

    it "renders the sign-in form labels in Indonesian" do
      get "/enter", params: { state: "new-user" }
      get "/users/sign_in"
      expect(response.body).to include("Kata sandi")
      expect(response.body).to include("Ingat saya")
      expect(response.body).not_to include("Remember me")
    end

    it "renders the email sign-up page without English labels" do
      allow(Settings::Authentication).to receive(:allow_email_password_registration).and_return(true)
      get "/users/sign_up", params: { state: "email_signup" }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Selamat datang!")
      expect(response.body).not_to include("Welcome!")
      expect(response.body).not_to include(">Password<")
    end

    it "translates the title keys in Indonesian" do
      expect(I18n.t("views.auth.page_title.confirm_email", locale: :id)).to eq("Konfirmasi email Anda")
      expect(I18n.t("views.auth.page_title.set_password", locale: :id)).to eq("Atur kata sandi untuk bergabung")
    end
  end

  describe "istilah Pedoman Komunitas (UX-06e)" do
    it "no longer uses Kode Etik in the Indonesian user-facing locale" do
      files = Rails.root.glob("config/locales/**/*id.yml")
      expect(files).not_to be_empty
      offenders = files.select { |file| file.read.match?(/kode etik/i) }
      expect(offenders).to be_empty
    end

    it "sidebar channel labels use hr with a space (UX-06d)" do
      expect(I18n.t("views.opini.home.sidebar.channels.week_short", locale: :id, default: "7 hr")).to eq("7 hr")
    end
  end

  describe "pesan error username (T-09)" do
    it "explains the allowed characters in Indonesian for a username with a space" do
      user = build(:user, username: "elon m")
      I18n.with_locale(:id) do
        expect(user).not_to be_valid
        expect(user.errors.full_messages).to include(
          "Nama pengguna hanya boleh berisi huruf kecil, angka, tanda hubung (-), dan garis bawah (_), tanpa spasi",
        )
      end
    end

    it "keeps the generic message for non-user slugs (organization)" do
      org = build(:organization, slug: "org baru")
      I18n.with_locale(:id) do
        expect(org).not_to be_valid
        expect(org.errors[:slug]).to include("tidak valid")
      end
    end

    it "keeps English for English" do
      user = build(:user, username: "elon m")
      I18n.with_locale(:en) do
        expect(user).not_to be_valid
        expect(user.errors[:username].join).to include("may only contain")
      end
    end
  end
end

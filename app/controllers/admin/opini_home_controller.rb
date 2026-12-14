# Fork Opini Portal (OD-19): halaman admin native untuk pengaturan beranda editorial (Settings::Opini).
# Semua nilai divalidasi dulu; hanya bila semuanya valid disimpan lewat Opini::Config.set (purge edge ikut).
module Admin
  class OpiniHomeController < Admin::ApplicationController
    layout "admin"

    TAG_KEYS = %w[story_tags liputan_tags topic_tags].freeze
    KEYS = (%w[primary_channels ranking_widgets_min_articles] + TAG_KEYS + %w[video_urls]).freeze

    def show
      @values = current_values
      @errors = {}
      @missing_tags = missing_tags(@values)
    end

    def update
      @values = submitted_values
      @errors = validate(@values)
      if @errors.empty?
        @values.each { |key, input| Opini::Config.set(key, input) }
        flash[:success] = I18n.t("admin.opini_home_controller.saved")
        redirect_to admin_opini_home_path
      else
        @missing_tags = missing_tags(@values)
        flash.now[:danger] = I18n.t("admin.opini_home_controller.invalid")
        render :show, status: :unprocessable_entity
      end
    end

    private

    def authorization_resource
      ::Settings::Opini
    end

    def current_values
      KEYS.index_with do |key|
        Array(::Settings::Opini.public_send(key)).join(key.in?(TAG_KEYS + %w[video_urls]) ? "\n" : ", ")
      end
    end

    def submitted_values
      permitted = params.fetch(:opini_home, {}).permit(*KEYS)
      KEYS.index_with { |key| permitted[key].to_s }
    end

    def validate(values)
      values.each_with_object({}) do |(key, input), errors|
        Opini::Config.parse(key, input)
      rescue ArgumentError => e
        errors[key] = e.message
      end
    end

    # Slug yang belum ada sebagai Tag: hanya peringatan (di-skip saat render).
    def missing_tags(values)
      slugs = TAG_KEYS.flat_map do |key|
        Opini::Config.parse(key, values[key])
      rescue ArgumentError
        []
      end.uniq
      slugs - Tag.where(name: slugs).pluck(:name)
    end
  end
end

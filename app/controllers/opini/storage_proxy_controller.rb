module Opini
  # Proxy baca-saja untuk berkas unggahan di object storage privat (Cloudflare R2).
  #
  # Dipakai selama bucket R2 belum punya URL publik (r2.dev / domain kustom):
  # set CARRIERWAVE_ASSET_HOST="<APP_PROTOCOL><APP_DOMAIN>/storage" dan
  # OPINI_STORAGE_PROXY="true". Setelah bucket punya URL publik, cukup ganti
  # CARRIERWAVE_ASSET_HOST ke URL itu dan matikan OPINI_STORAGE_PROXY.
  #
  # Sengaja turunan ActionController::Base (bukan ApplicationController) supaya
  # tidak memuat sesi/autentikasi Forem untuk permintaan gambar.
  class StorageProxyController < ActionController::Base # rubocop:disable Rails/ApplicationController
    ALLOWED_PREFIX = "uploads/".freeze
    MAX_BYTES = 30.megabytes

    def show
      return head(:not_found) unless enabled?

      key = params[:key].to_s
      key = "#{key}.#{params[:format]}" if params[:format].present?
      return head(:not_found) unless valid_key?(key)

      file = directory.files.get(key)
      return head(:not_found) if file.nil?
      return head(:payload_too_large) if file.content_length.to_i > MAX_BYTES

      response.headers["Cache-Control"] = "public, max-age=31536000, immutable"
      response.headers["X-Content-Type-Options"] = "nosniff"
      send_data file.body,
                type: file.content_type.presence || "application/octet-stream",
                disposition: "inline"
    rescue Excon::Error::NotFound
      head :not_found
    end

    private

    def enabled?
      ENV["OPINI_STORAGE_PROXY"] == "true" && ApplicationConfig["AWS_ID"].present?
    end

    def valid_key?(key)
      key.start_with?(ALLOWED_PREFIX) && key.exclude?("..") && key.exclude?("//")
    end

    def directory
      storage = Fog::Storage.new(CarrierWave::Uploader::Base.fog_credentials)
      storage.directories.new(key: ApplicationConfig["AWS_BUCKET_NAME"])
    end
  end
end

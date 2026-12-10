class ProfileImageUploader < BaseUploader
  MAX_FILE_SIZE = 8.megabytes
  # Fork Opini Portal (UX6): unggahan baru dikecilkan ke sisi terpanjang 1600 px (tanpa upscale) karena instalasi
  # ini tidak memakai imgproxy/Cloudinary, jadi avatar dilayani dari berkas asli (kasus 1,98 MB sebagai avatar 40 px).
  # Hanya berlaku untuk unggahan baru; berkas lama tidak disentuh. GIF/WebP beranimasi dilewati karena
  # resize_to_limit hanya menyimpan satu frame (animasi akan rusak).
  MAX_DIMENSION = 1600

  process resize_to_limit: [MAX_DIMENSION, MAX_DIMENSION], if: :single_frame?

  def filename
    "#{secure_token}.#{file.extension}" if file.present?
  end

  def size_range
    1..MAX_FILE_SIZE
  end

  protected

  def single_frame?(new_file)
    frame_count(new_file) <= 1
  rescue ArgumentError
    false
  end

  def secure_token
    var = :"@#{mounted_as}_secure_token"
    model.instance_variable_get(var) || model.instance_variable_set(var, SecureRandom.uuid)
  end
end

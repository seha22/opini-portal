module Opini
  # Memberi/mencabut peran tag_moderator untuk SATU pengguna pada SATU kanal resmi (F5), lewat layanan bawaan
  # Forem (TagModerators::Add / Remove). Tidak membuat pengguna atau peran otomatis; dipanggil manual oleh
  # dev/ops: `bin/rails "opini:moderators[username,kanal]"` atau `"opini:moderators[username,kanal,hapus]"`.
  # Idempoten. Mengembalikan true bila keadaan akhir sesuai permintaan, false bila ditolak karena galat.
  class Moderators
    REMOVE_WORDS = %w[hapus remove].freeze

    def self.call(username:, channel:, action: nil, io: $stdout)
      new(username: username, channel: channel, action: action, io: io).call
    end

    def initialize(username:, channel:, action: nil, io: $stdout)
      @username = username.to_s.strip.delete_prefix("@")
      @channel = channel.to_s.strip.downcase
      @action = action.to_s.strip.downcase
      @io = io
    end

    def call
      return fail_with("pemakaian: opini:moderators[username,kanal] atau [username,kanal,hapus]") if blank_args?
      return fail_with("aksi tidak dikenal '#{@action}' (gunakan 'hapus' atau kosongkan)") unless valid_action?
      return fail_with("kanal '#{@channel}' bukan kanal resmi (#{Opini::Channels.slugs.join(', ')})") unless channel?

      user = User.find_by(username: @username)
      return fail_with("pengguna '#{@username}' tidak ditemukan") unless user

      tag = Tag.find_by(name: @channel)
      return fail_with("tag kanal '#{@channel}' belum ada; jalankan bin/rails opini:setup") unless tag

      change_role(user, tag)
    end

    private

    attr_reader :io

    def say(message)
      io.puts("[opini:moderators] #{message}")
    end

    def fail_with(message)
      say "GAGAL: #{message}"
      false
    end

    def blank_args?
      @username.blank? || @channel.blank?
    end

    def valid_action?
      @action.blank? || REMOVE_WORDS.include?(@action)
    end

    def remove?
      REMOVE_WORDS.include?(@action)
    end

    def channel?
      Opini::Channels.slugs.include?(@channel)
    end

    def moderator?(user, tag)
      user.roles.exists?(name: "tag_moderator", resource_type: "Tag", resource_id: tag.id)
    end

    def change_role(user, tag)
      user.with_lock(requires_new: true) { remove? ? revoke(user, tag) : grant(user, tag) }
    ensure
      # Callback Forem dapat mengisi cache sebelum transaksi selesai.
      keys = %w[has_trusted_role role_names moderator_for_tags]
      Rails.cache.delete_multi(keys.map { |key| "user-#{user.id}/#{key}" })
    end

    def grant(user, tag)
      if moderator?(user, tag) && trusted_or_ineligible?(user)
        say "#{user.username} sudah tag moderator kanal #{tag.name}; tidak ada perubahan"
        return true
      end

      result = TagModerators::Add.call(user.id, tag.id)
      return fail_with("gagal memberi peran: #{result.errors}") unless result.success?

      say "#{user.username} sekarang tag moderator kanal #{tag.name}"
      true
    rescue Net::SMTPError => e
      raise unless moderator?(user, tag) && trusted_or_ineligible?(user)

      say "#{user.username} sekarang tag moderator kanal #{tag.name}, tetapi email konfirmasi gagal (#{e.class})"
      true
    end

    def trusted_or_ineligible?(user)
      user.spam_or_suspended? || user.roles.exists?(name: "trusted", resource_type: nil, resource_id: nil)
    end

    def revoke(user, tag)
      unless moderator?(user, tag)
        say "#{user.username} bukan tag moderator kanal #{tag.name}; tidak ada perubahan"
        return true
      end

      TagModerators::Remove.call(user, tag)
      say "peran tag moderator kanal #{tag.name} dicabut dari #{user.username} " \
          "(peran trusted tidak dicabut; ubah di Admin > Users)"
      true
    end
  end
end

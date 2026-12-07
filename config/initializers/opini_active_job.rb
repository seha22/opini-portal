# Fork Opini Portal (F6): pastikan ActiveJob (deliver_later) memakai Sidekiq di production.
# Lihat juga config/environments/production.rb.
if Rails.env.production? && defined?(ActiveJob::Base)
  ActiveJob::Base.queue_adapter = :sidekiq
end

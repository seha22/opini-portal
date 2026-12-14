namespace :opini do
  namespace :config do
    desc "Tampilkan pengaturan kanal utama dan ambang widget peringkat"
    task status: :environment do
      Settings::Opini.to_h.each do |key, value|
        puts "[opini:config] #{key} = #{Array(value).join(', ')}"
      end
    end

    desc "Ubah pengaturan opini. Pisahkan slug kanal dengan spasi atau koma."
    task :set, %i[key value] => :environment do |_task, args|
      input = Opini::Config.join_rake_args(args[:key], [args[:value], *args.extras].compact)
      if Opini::Config.set(args[:key], input)
        value = Settings::Opini.public_send(args[:key])
        puts "[opini:config] #{args[:key]} disimpan: #{Array(value).join(', ')}"
      else
        puts "[opini:config] #{args[:key]}: tidak ada perubahan"
      end
    rescue ArgumentError => e
      abort "[opini:config] #{e.message}"
    end
  end
end

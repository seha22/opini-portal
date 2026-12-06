require "rails_helper"
require "rake"

RSpec.describe Opini::Moderators do
  let(:io) { StringIO.new }
  let(:user) { create(:user) }
  let!(:tag) { create(:tag, name: "opini", supported: true) }

  def call(**args)
    described_class.call(username: user.username, channel: "opini", io: io, **args)
  end

  def role_count
    user.roles.where(name: "tag_moderator", resource_id: tag.id).count
  end

  before do
    ActionMailer::Base.deliveries.clear
  end

  it "grants the tag_moderator role on one channel, plus the trusted role Forem requires" do
    expect(call).to be(true)
    expect(role_count).to eq(1)
    expect(user.reload.trusted?).to be(true)
    expect(user.moderator_for_tags_not_cached).to eq(["opini"])
    expect(io.string).to include("sekarang tag moderator kanal opini")
  end

  it "is idempotent" do
    call
    expect { call }.not_to(change { [role_count, ActionMailer::Base.deliveries.size] })
    expect(call).to be(true)
    expect(io.string).to include("sudah tag moderator")
  end

  it "does not touch other channels" do
    other = create(:tag, name: "nasional", supported: true)
    call
    expect(user.roles.exists?(name: "tag_moderator", resource_id: other.id)).to be(false)
  end

  it "accepts a leading @ and mixed case" do
    expect(described_class.call(username: "@#{user.username}", channel: "OPINI", io: io)).to be(true)
    expect(role_count).to eq(1)
  end

  it "removes the role with the 'hapus' action, idempotently, and leaves other roles alone" do
    call
    expect(call(action: "hapus")).to be(true)
    expect(role_count).to eq(0)
    expect(user.reload.trusted?).to be(true)
    expect(call(action: "hapus")).to be(true)
    expect(io.string).to include("bukan tag moderator")
  end

  it "refuses an unknown user without creating anything" do
    expect do
      expect(described_class.call(username: "tidak_ada", channel: "opini", io: io)).to be(false)
    end.not_to(change { [User.count, Role.count] })
    expect(io.string).to include("tidak ditemukan")
  end

  it "refuses a tag that is not an official channel" do
    create(:tag, name: "random", supported: true)
    expect(described_class.call(username: user.username, channel: "random", io: io)).to be(false)
    expect(io.string).to include("bukan kanal resmi")
    expect(user.roles.where(name: "tag_moderator")).to be_empty
  end

  it "refuses a channel whose tag has not been created yet" do
    tag.destroy
    expect(call).to be(false)
    expect(io.string).to include("opini:setup")
  end

  it "refuses missing arguments and unknown actions" do
    expect(described_class.call(username: "", channel: "opini", io: io)).to be(false)
    expect(call(action: "ubah")).to be(false)
    expect(role_count).to eq(0)
  end

  it "still reports success when only the confirmation email fails" do
    allow(NotifyMailer).to receive(:with).and_raise(Net::SMTPFatalError.new("boom"))
    expect(call).to be(true)
    expect(role_count).to eq(1)
    expect(io.string).to include("email konfirmasi gagal")
  end

  it "rolls back a grant that fails before Forem can give the trusted role" do
    allow(TagModerators::AddTrustedRole).to receive(:call).and_raise("gagal sebelum memberi trusted")

    expect { call }.to raise_error("gagal sebelum memberi trusted")
    expect(role_count).to eq(0)
    expect(user.reload).not_to be_trusted
  end

  it "invalidates cached trust after a failed grant rolls back" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    allow(TagModerators::Add).to receive(:call).and_wrap_original do |add, *args|
      add.call(*args)
      raise "gagal setelah memberi trusted"
    end

    expect { call }.to raise_error("gagal setelah memberi trusted")
    expect(User.find(user.id)).not_to be_trusted
  end

  describe "rake task opini:moderators" do
    before do
      Rails.application.load_tasks unless Rake::Task.task_defined?("opini:moderators")
      Rake::Task["opini:moderators"].reenable
    end

    it "calls the service with the task arguments" do
      expect { Rake::Task["opini:moderators"].invoke(user.username, "opini") }
        .to output(/tag moderator kanal opini/).to_stdout
      expect(role_count).to eq(1)
    end

    it "aborts with a non-zero exit when the request cannot be applied" do
      expect do
        expect { Rake::Task["opini:moderators"].invoke("tidak_ada", "opini") }.to output(/GAGAL/).to_stdout
      end.to raise_error(SystemExit)
    end
  end
end

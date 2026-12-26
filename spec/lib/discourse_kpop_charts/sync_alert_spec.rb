# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::SyncAlert do
  it "sends a throttled admin message with the error" do
    allow(GroupMessage).to receive(:create)

    described_class.notify!("iChart HTTP 503")

    expect(GroupMessage).to have_received(:create) do |group, type, options|
      expect(group).to eq(Group[:admins].name)
      expect(type).to eq("kpop_charts_sync_failed")
      expect(options[:message_params][:error]).to eq("iChart HTTP 503")
    end
  end
end

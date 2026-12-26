# frozen_string_literal: true

require "rails_helper"

RSpec.describe Jobs::KpopChartsSyncIchart do
  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "sends an admin alert when the importer raises" do
    allow(DiscourseKpopCharts::IchartImporter).to receive(:sync!).and_raise("iChart down")
    allow(DiscourseKpopCharts::SyncAlert).to receive(:notify!)

    described_class.new.execute({})

    expect(DiscourseKpopCharts::SyncAlert).to have_received(:notify!).with("ichart.live: iChart down")
  end
end

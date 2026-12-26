# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::SyncCoordinator do
  before do
    SiteSetting.kpop_charts_realtime_sync_minutes = 30
    SiteSetting.kpop_charts_daily_sync_hours = 24
  end

  after do
    %w[ichart.live hanteo.detail.album].each do |source_key|
      %w[lock failures next].each do |kind|
        Discourse.redis.del("kpop-charts:sync:#{kind}:#{source_key}")
      end
    end
  end

  it "uses exponential backoff capped at 24 hours" do
    coordinator = described_class.new

    expect(coordinator.send(:backoff_delay, "ichart.live", 1)).to eq(30.minutes)
    expect(coordinator.send(:backoff_delay, "ichart.live", 2)).to eq(60.minutes)
    expect(coordinator.send(:backoff_delay, "ichart.live", 10)).to eq(24.hours)
  end

  it "skips disabled sources" do
    KpopChartSource.create!(
      key: "ichart.live",
      kind: "track",
      label: "iChart",
      cadence: "hourly",
      enabled: false,
    )
    allow(DiscourseKpopCharts::IchartImporter).to receive(:sync!)

    result = described_class.run_due!(only: ["ichart.live"])

    expect(result).to eq({})
    expect(DiscourseKpopCharts::IchartImporter).not_to have_received(:sync!)
  end

  it "runs only selected sources and passes batch limits to unbounded syncs" do
    allow(DiscourseKpopCharts::HanteoDetailSync).to receive(:sync!).with(limit: 25).and_return(
      { sources: 1, rows: 1, skipped: 0, errors: [] },
    )

    result = described_class.run_due!(only: ["hanteo.detail.album"])

    expect(DiscourseKpopCharts::HanteoDetailSync).to have_received(:sync!).with(limit: 25)
    expect(result.keys).to eq(["hanteo.detail.album"])
  end

  it "records failures and backs off on the next run" do
    allow(DiscourseKpopCharts::IchartImporter).to receive(:sync!).and_raise("boom")
    allow(DiscourseKpopCharts::SyncAlert).to receive(:notify!)

    described_class.run_due!(only: ["ichart.live"])

    coordinator = described_class.new
    expect(DiscourseKpopCharts::SyncAlert).to have_received(:notify!).with(/ichart.live: boom/)
    expect(coordinator.send(:backoff_active?, "ichart.live")).to eq(true)
  end
end

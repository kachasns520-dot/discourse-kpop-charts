# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::Retention do
  let(:source) do
    KpopChartSource.create!(
      key: "retention.test",
      kind: "track",
      label: "Retention Test",
      cadence: "daily",
    )
  end

  let!(:old_snapshot) do
    KpopChartSnapshot.create!(
      source: source,
      captured_at: 200.days.ago,
      rank: 1,
      title: "Old song",
      artist_raw: "Old artist",
      latest: false,
    )
  end

  let!(:latest_snapshot) do
    KpopChartSnapshot.create!(
      source: source,
      captured_at: Time.zone.now,
      rank: 1,
      title: "New song",
      artist_raw: "New artist",
      latest: true,
    )
  end

  before { SiteSetting.kpop_charts_retention_days = 180 }
  after { SiteSetting.kpop_charts_retention_days = 180 }

  it "removes old non-latest snapshots and keeps the latest row" do
    expect { described_class.prune! }.to change { KpopChartSnapshot.count }.by(-1)

    expect(KpopChartSnapshot.exists?(old_snapshot.id)).to eq(false)
    expect(KpopChartSnapshot.exists?(latest_snapshot.id)).to eq(true)
  end

  it "preserves old snapshots referenced by a match decision" do
    KpopMatchDecision.create!(
      source_key: source.key,
      identity_key: "decision-for-old-snapshot",
      status: "accepted",
      snapshot_id: old_snapshot.id,
    )

    expect { described_class.prune! }.not_to change { KpopChartSnapshot.count }
    expect(KpopChartSnapshot.exists?(old_snapshot.id)).to eq(true)
  end
end

# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::HanteoDetailSync do
  let!(:album) do
    KpopAlbum.create!(
      key: "illit--break-even--2026",
      artist_key: "illit",
      title: "BREAK EVEN",
      normalized_title: "break even",
      album_type: "mini",
      hanteo_album_id: "12345",
    )
  end

  it "creates one snapshot per album per day and updates it idempotently" do
    sync = described_class.new
    allow(sync).to receive(:fetch).and_return({ "data" => { "sumValue" => 1200 } })

    expect { sync.sync! }.to change { KpopChartSnapshot.count }.by(1)
    snapshot = KpopChartSnapshot.find_by(album_key: album.key)
    expect(snapshot.sales_volume).to eq(1200)

    second_sync = described_class.new
    allow(second_sync).to receive(:fetch).and_return(
      { "data" => { "sumValue" => 1500 } },
    )
    expect { second_sync.sync! }.not_to change { KpopChartSnapshot.count }
    expect(snapshot.reload.sales_volume).to eq(1500)
  end

  it "does not mark the source as successful when an album fails" do
    sync = described_class.new
    allow(sync).to receive(:fetch).and_raise("hanteo down")

    result = sync.sync!

    expect(result[:errors]).not_to be_empty
    source = KpopChartSource.find_by(key: described_class::SOURCE_KEY)
    expect(source.last_success_at).to be_nil
    expect(source.last_error).to be_present
  end
end

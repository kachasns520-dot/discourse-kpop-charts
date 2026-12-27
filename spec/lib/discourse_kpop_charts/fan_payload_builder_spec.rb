# frozen_string_literal: true

require "rails_helper"
require_relative "../../support/kpop_chart_test_data"

RSpec.describe DiscourseKpopCharts::FanPayloadBuilder do
  include KpopChartTestData

  let!(:data) { create_kpop_chart_data }

  it "builds fan-first chart sections for an album" do
    payload = described_class.new(artist_keys: ["illit"], album_key: data[:album].key).build

    expect(payload["schema"]).to eq("kpop.chart.inline/1")
    expect(payload.dig("context", "kind")).to eq("album")
    expect(payload.dig("album", "title")).to eq("BREAK EVEN")
    expect(payload.dig("ichart", "rank")).to eq(3)
    expect(payload.dig("ichart", "peak")).to eq(3)
    expect(payload.dig("ichart", "source")).to eq(
      I18n.t("kpop_charts.sources.ichart_live"),
    )
    expect(payload.dig("ichart", "song_id")).to eq("12345")
    expect(payload.dig("ichart", "score")).to eq(132)
    expect(payload.dig("ichart", "pak_count")).to eq(0)
    expect(payload.dig("ichart", "ak_count")).to eq(0)
    expect(payload.dig("sales", "rows").first).to include(
      "label" => I18n.t("kpop_charts.sources.hanteo_weekly_album"),
      "rank" => 10,
      "score" => 4415,
      "sales_volume" => 3569,
    )
    expect(payload.dig("stage", "count")).to eq(3)
    expect(payload.dig("stage", "wins")).to eq(1)
    expect(payload.dig("stage", "shows").map { |row| row["show"] }).to include("M Countdown")
    expect(payload["platforms"].first["label"]).to eq("Melon TOP100")
    expect(payload["empty"]).to eq(false)
  end

  it "exposes PAK and AK counts from iChart" do
    data[:ichart].snapshots.latest.find_by(title: "체포하겠어").update!(pak_count: 246, ak_count: 3)
    DiscourseKpopCharts::DatasetCache.bump!

    payload = described_class.new(artist_keys: ["illit"], album_key: data[:album].key).build

    expect(payload.dig("ichart", "pak_count")).to eq(246)
    expect(payload.dig("ichart", "ak_count")).to eq(3)
  end

  it "does not label another platform as iChart" do
    data[:ichart].destroy!
    DiscourseKpopCharts::DatasetCache.bump!

    payload = described_class.new(artist_keys: ["illit"], album_key: data[:album].key).build

    expect(payload["ichart"]).to be_nil
    expect(payload["platforms"].map { |row| row["label"] }).to include("Melon TOP100")
  end

  it "limits sections to the requested allowlist" do
    payload = described_class.new(
      artist_keys: ["illit"],
      album_key: data[:album].key,
      sections: ["sales"],
    ).build

    expect(payload["sales"]).to be_present
    expect(payload["ichart"]).to be_nil
    expect(payload["stage"]).to be_nil
  end

  it "fills artist keys from the album" do
    payload = described_class.new(album_key: data[:album].key).build

    expect(payload.dig("context", "artist_keys")).to eq(["illit"])
    expect(payload.dig("ichart", "rank")).to eq(3)
  end

  it "returns an empty payload for unknown data" do
    payload = described_class.new(album_key: "missing--album").build

    expect(payload["empty"]).to eq(true)
    expect(payload["album"]).to be_nil
    expect(payload["ichart"]).to be_nil
    expect(payload["platforms"]).to eq([])
  end

  it "marks artist-level fallback when an album has no own snapshots" do
    empty_album = KpopAlbum.create!(
      key: "illit--pop--2026",
      artist_key: "illit",
      title: "Pop (Holiday Ver.)",
      normalized_title: "pop holiday ver",
      release_date: Date.new(2026, 12, 18),
      album_type: "single",
    )

    payload = described_class.new(album_key: empty_album.key).build

    expect(payload["empty"]).to eq(false)
    expect(payload.dig("album", "title")).to eq("Pop (Holiday Ver.)")
    expect(payload.dig("context", "fallback")).to eq("artist")
    expect(payload.dig("ichart", "rank")).to eq(3)
    expect(payload["sales"]).to be_nil
    expect(payload.dig("stage", "count")).to eq(3)
    expect(payload["platforms"]).to be_present
  end

  it "does not fall back when an album has no album rows or artist rows" do
    payload = described_class.new(artist_keys: ["nobody"], album_key: "nobody--empty--2026").build

    expect(payload["empty"]).to eq(true)
    expect(payload["ichart"]).to be_nil
    expect(payload["stage"]).to be_nil
    expect(payload["sales"]).to be_nil
  end

  it "returns an empty payload without artist or album" do
    payload = described_class.new.build

    expect(payload["empty"]).to eq(true)
    expect(payload.dig("context", "kind")).to eq("none")
  end
end




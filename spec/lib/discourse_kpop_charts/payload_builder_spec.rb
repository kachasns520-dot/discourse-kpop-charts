# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::PayloadBuilder do
  let(:topic) { Fabricate(:topic) }
  let!(:artist) do
    KpopArtist.create!(
      key: "illit",
      display_name: "ILLIT",
      tag_name: "illit",
      kind: "group",
      names: {},
    )
  end
  let!(:album) do
    KpopAlbum.create!(
      key: "illit--break-even--2026",
      artist_key: "illit",
      title: "BREAK EVEN",
      normalized_title: "break even",
      release_date: Date.new(2026, 10, 26),
      album_type: "mini",
    )
  end
  let!(:track_source) do
    KpopChartSource.create!(
      key: "melon.top100",
      kind: "track",
      label: "Melon TOP100",
      cadence: "hourly",
    )
  end
  let!(:album_source) do
    KpopChartSource.create!(
      key: "hanteo.weekly.album",
      kind: "album",
      label: "Hanteo 周间专辑榜",
      cadence: "weekly",
    )
  end

  before do
    KpopTopicEntity.create!(
      topic_id: topic.id,
      entity_type: "artist",
      entity_key: "illit",
      confidence: 0.95,
      source: "tag",
    )
    KpopTopicEntity.create!(
      topic_id: topic.id,
      entity_type: "album",
      entity_key: album.key,
      confidence: 0.95,
      source: "structured",
    )

    now = Time.zone.parse("2026-12-16T00:00:00Z")
    KpopChartSnapshot.create!(
      source: track_source,
      captured_at: now,
      rank: 3,
      title: "체포하겠어",
      artist_raw: "아일릿(ILLIT)",
      artist_key: "illit",
      album_key: album.key,
      song_key: "illit:체포하겠어",
      change: 1,
      peak: 3,
      latest: true,
    )
    KpopChartSnapshot.create!(
      source: track_source,
      captured_at: now,
      rank: 28,
      title: "It's Me",
      artist_raw: "아일릿(ILLIT)",
      artist_key: "illit",
      song_key: "illit:it s me",
      change: 0,
      peak: 28,
      latest: true,
    )
    KpopChartSnapshot.create!(
      source: album_source,
      captured_at: now,
      rank: 10,
      title: "BREAK EVEN",
      artist_raw: "아일릿",
      artist_key: "illit",
      album_key: album.key,
      song_key: "illit:break even",
      change: 0,
      peak: 10,
      latest: true,
    )
    DiscourseKpopCharts::DatasetCache.bump!
  end

  it "builds album, track, and artist-other sections" do
    payload = described_class.new(topic).build

    expect(payload.dig("context", "kind")).to eq("album")
    expect(payload.dig("album", "title")).to eq("BREAK EVEN")
    expect(payload.dig("album", "album_charts").first["label"]).to eq(
      I18n.t("kpop_charts.sources.hanteo_weekly_album"),
    )
    expect(payload.dig("album", "track_charts").first["label"]).to eq("Melon TOP100")
    expect(payload["artist_other"].first["label"]).to eq("Melon TOP100")
    expect(payload["empty"]).to eq(false)
  end

  it "returns an empty context when the topic has no entities" do
    other_topic = Fabricate(:topic)
    payload = described_class.new(other_topic).build

    expect(payload.dig("context", "kind")).to eq("none")
    expect(payload["empty"]).to eq(true)
  end
end

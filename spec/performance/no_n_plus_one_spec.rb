# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::PayloadBuilder do
  let(:topic) { Fabricate(:topic) }

  before do
    KpopArtist.create!(key: "illit", display_name: "ILLIT", tag_name: "illit")
    album =
      KpopAlbum.create!(
        key: "illit--break-even--2026",
        artist_key: "illit",
        title: "BREAK EVEN",
        normalized_title: "break even",
        album_type: "mini",
      )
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
    source =
      KpopChartSource.create!(
        key: "melon.top100",
        kind: "track",
        label: "Melon TOP100",
        cadence: "hourly",
      )
    KpopChartSnapshot.create!(
      source: source,
      captured_at: Time.zone.parse("2026-12-16T00:00:00Z"),
      rank: 3,
      title: "체포하겠어",
      artist_raw: "아일릿(ILLIT)",
      artist_key: "illit",
      album_key: album.key,
      song_key: "illit:체포하겠어",
      latest: true,
    )
    DiscourseKpopCharts::DatasetCache.bump!
    DiscourseKpopCharts::DatasetCache.fetch
  end

  it "stays within a constant query budget" do
    queries =
      track_sql_queries do
        DiscourseKpopCharts::PayloadBuilder.new(topic).build
      end

    expect(queries.size).to be <= 6
  end
end


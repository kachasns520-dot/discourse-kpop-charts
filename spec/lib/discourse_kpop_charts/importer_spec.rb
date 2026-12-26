# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::Importer do
  let!(:artist) do
    KpopArtist.create!(
      key: "illit",
      display_name: "ILLIT",
      tag_name: "illit",
      kind: "group",
      names: { "ko" => ["아일릿"] },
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

  before do
    KpopArtistAlias.create!(
      artist: artist,
      alias_text: "ILLIT",
      normalized: "illit",
      match_policy: "token",
      min_length: 3,
    )
    KpopArtistAlias.create!(
      artist: artist,
      alias_text: "아일릿",
      normalized: "아일릿",
      match_policy: "token",
      min_length: 3,
    )
    KpopAlbumTrack.create!(
      album: album,
      title: "체포하겠어",
      normalized_title: "체포하겠어",
      track_number: 1,
      title_track: true,
    )
  end

  let(:payload) do
    {
      "sources" => [
        {
          "key" => "melon.top100",
          "kind" => "track",
          "label" => "Melon TOP100",
          "cadence" => "hourly",
          "captured_at" => "2026-12-16T00:00:00Z",
          "rows" => [
            {
              "rank" => 3,
              "title" => "체포하겠어",
              "artist" => "아일릿(ILLIT) 아일릿(ILLIT)",
              "album" => "BREAK EVEN",
              "change" => 0,
              "is_new" => false,
              "url" => "https://www.melon.com/song/detail.htm?songId=1",
            },
            {
              "rank" => 28,
              "title" => "It's Me",
              "artist" => "아일릿(ILLIT)",
              "album" => "MAMIHLAPINATAPAI",
              "change" => 0,
              "is_new" => false,
              "url" => "https://www.melon.com/song/detail.htm?songId=2",
            },
          ],
        },
      ],
    }
  end

  it "imports rows and matches the exact album only" do
    summary = described_class.new.import(payload)

    expect(summary[:errors]).to be_empty
    expect(summary[:rows]).to eq(2)

    exact = KpopChartSnapshot.find_by(title: "체포하겠어")
    other = KpopChartSnapshot.find_by(title: "It's Me")

    expect(exact.artist_key).to eq("illit")
    expect(exact.album_key).to eq("illit--break-even--2026")
    expect(exact.artist_raw).to eq("아일릿(ILLIT)")
    expect(other.album_key).to be_nil
  end

  it "imports PAK and AK counts from iChart rows" do
    ichart_payload = payload.deep_dup
    ichart_payload["sources"][0]["key"] = "ichart.live"
    ichart_payload["sources"][0]["label"] = "iChart 实时"
    ichart_payload["sources"][0]["rows"][0]["pak_count"] = 246
    ichart_payload["sources"][0]["rows"][0]["ak_count"] = 3

    described_class.new.import(ichart_payload)

    snapshot = KpopChartSnapshot.find_by(source: KpopChartSource.find_by(key: "ichart.live"), title: "체포하겠어")
    expect(snapshot.pak_count).to eq(246)
    expect(snapshot.ak_count).to eq(3)
  end

  it "creates an album for an iChart row when it is missing" do
    ichart_payload = payload.deep_dup
    ichart_payload["sources"][0]["key"] = "ichart.live"
    ichart_payload["sources"][0]["label"] = "iChart 实时"
    ichart_payload["sources"][0]["rows"] = [
      {
        "rank" => 4,
        "title" => "NEON",
        "artist" => "아일릿(ILLIT)",
        "album" => "NEON",
        "album_release_date" => "20261013",
        "create_album" => true,
      },
    ]

    described_class.new.import(ichart_payload)

    album = KpopAlbum.find_by(artist_key: "illit", title: "NEON")
    expect(album).to be_present
    expect(album.release_date).to eq(Date.new(2026, 10, 13))
    expect(KpopChartSnapshot.find_by(title: "NEON").album_key).to eq(album.key)
  end

  it "is idempotent for the same source, timestamp, and rank" do
    described_class.new.import(payload)
    described_class.new.import(payload)

    expect(KpopChartSnapshot.where(source: KpopChartSource.find_by(key: "melon.top100")).count).to eq(2)
    expect(KpopChartSource.find_by(key: "melon.top100").row_count).to eq(2)
  end

  it "does not flip latest when the source returns no valid rows" do
    source =
      KpopChartSource.create!(
        key: "melon.top100",
        kind: "track",
        label: "Melon TOP100",
        cadence: "hourly",
      )
    existing =
      KpopChartSnapshot.create!(
        source: source,
        captured_at: 2.days.ago,
        rank: 1,
        title: "Existing",
        artist_raw: "Artist",
        latest: true,
      )
    invalid_payload = payload.deep_dup
    invalid_payload["sources"][0]["rows"] = [
      { "rank" => 0, "title" => "", "artist" => "", "album" => "" },
    ]

    summary = described_class.new.import(invalid_payload)

    expect(summary[:errors]).to be_present
    expect(existing.reload.latest).to eq(true)
  end

  it "rejects duplicate ranks without writing snapshots" do
    duplicate_payload = payload.deep_dup
    duplicate_payload["sources"][0]["rows"].each { |row| row["rank"] = 7 }

    expect do
      summary = described_class.new.import(duplicate_payload)
      expect(summary[:errors]).to be_present
    end.not_to change { KpopChartSnapshot.count }
  end

  it "drops unsafe source URLs" do
    unsafe_payload = payload.deep_dup
    unsafe_payload["sources"][0]["rows"][0]["url"] = "javascript:alert(1)"

    described_class.new.import(unsafe_payload)

    snapshot = KpopChartSnapshot.find_by(title: "체포하겠어")
    expect(snapshot.source_url).to be_nil
  end
end

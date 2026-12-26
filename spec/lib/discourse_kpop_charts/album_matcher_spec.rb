# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::AlbumMatcher do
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
    KpopAlbumAlias.create!(
      album: album,
      alias_text: "BREAK EVEN - EP",
      normalized: "break even",
    )
    KpopAlbumTrack.create!(
      album: album,
      title: "체포하겠어",
      normalized_title: "체포하겠어",
      track_number: 1,
      title_track: true,
    )
  end

  it "matches the normalized album title" do
    expect(described_class.new.match("illit", "BREAK EVEN")).to eq(album)
    expect(described_class.new.match("illit", "BREAK EVEN - EP")).to eq(album)
  end

  it "does not match another artist's album" do
    expect(described_class.new.match("aespa", "BREAK EVEN")).to be_nil
  end

  it "matches by a unique track title" do
    expect(described_class.new.match_by_track("illit", "체포하겠어")).to eq(album)
  end

  it "returns nil and all candidates when multiple albums share an alias" do
    other =
      KpopAlbum.create!(
        key: "illit--other-alias--2026",
        artist_key: "illit",
        title: "OTHER ALIAS",
        normalized_title: "other alias",
        album_type: "mini",
      )
    [album, other].each do |record|
      KpopAlbumAlias.create!(
        album: record,
        alias_text: "Shared Album",
        normalized: "shared album",
      )
    end

    matcher = described_class.new
    expect(matcher.match("illit", "Shared Album")).to be_nil
    expect(matcher.match_all("illit", "Shared Album").map(&:key)).to contain_exactly(
      album.key,
      other.key,
    )
    expect do
      matcher.find_or_create_from_topic!(artist_key: "illit", title: "Shared Album")
    end.not_to change { KpopAlbum.count }
  end

  it "does not pick an arbitrary album when a prefix matches multiple" do
    KpopAlbum.create!(
      key: "illit--break-even-special--2026",
      artist_key: "illit",
      title: "BREAK EVEN SPECIAL",
      normalized_title: "break even special",
      album_type: "mini",
    )

    matcher = described_class.new
    expect(matcher.match("illit", "BREAK EVEN SPECIAL EXTRA")).to be_nil
  end

  it "returns nil when the track appears on more than one album" do
    other = KpopAlbum.create!(
      key: "illit--other--2026",
      artist_key: "illit",
      title: "OTHER",
      normalized_title: "other",
      album_type: "mini",
    )
    KpopAlbumTrack.create!(
      album: other,
      title: "체포하겠어",
      normalized_title: "체포하겠어",
      track_number: 1,
      title_track: false,
    )

    expect(described_class.new.match_by_track("illit", "체포하겠어")).to be_nil
  end
end

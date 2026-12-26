# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::MatchDecisionApplier do
  let!(:source) do
    KpopChartSource.create!(
      key: "melon.top100",
      kind: "track",
      label: "Melon TOP100",
      cadence: "hourly",
    )
  end
  let!(:artist) do
    KpopArtist.create!(
      key: "illit",
      display_name: "ILLIT",
      tag_name: "illit",
      kind: "group",
    )
  end
  let!(:other_artist) do
    KpopArtist.create!(
      key: "other",
      display_name: "OTHER",
      tag_name: "other",
      kind: "group",
    )
  end
  let!(:album) do
    KpopAlbum.create!(
      key: "illit--break-even--2026",
      artist_key: "illit",
      title: "BREAK EVEN",
      normalized_title: "break even",
      album_type: "mini",
    )
  end
  let!(:other_album) do
    KpopAlbum.create!(
      key: "other--other--2026",
      artist_key: "other",
      title: "OTHER",
      normalized_title: "other",
      album_type: "mini",
    )
  end
  let!(:snapshot) do
    KpopChartSnapshot.create!(
      source: source,
      captured_at: Time.zone.parse("2026-12-16T00:00:00Z"),
      rank: 1,
      title: "Song",
      artist_raw: "ILLIT",
      artist_key: "illit",
      album_raw: "BREAK EVEN",
      latest: true,
    )
  end

  it "accepts an album owned by the same artist and records the reviewer" do
    result =
      described_class.new.apply(
        snapshot,
        status: "accepted",
        album_key: album.key,
        confidence: 0.95,
        reason: "confirmed",
        reviewed_by_id: 42,
      )

    expect(result).to include(ok: true, album_key: album.key)
    snapshot.reload
    expect(snapshot.album_key).to eq(album.key)
    expect(snapshot.match_status).to eq("ai")

    decision = KpopMatchDecision.find_by(source_key: source.key)
    expect(decision.reviewed_by_id).to eq(42)
    expect(decision.reviewed_at).to be_present
  end

  it "rejects an album belonging to another artist" do
    result =
      described_class.new.apply(
        snapshot,
        status: "accepted",
        album_key: other_album.key,
        confidence: 0.99,
      )

    expect(result).to include(ok: false, error: "album artist mismatch")
    expect(snapshot.reload.album_key).to be_nil
  end

  it "clears album_key when a match is rejected" do
    snapshot.update!(album_key: album.key)

    described_class.new.apply(snapshot, status: "rejected", confidence: 0.2)

    expect(snapshot.reload.album_key).to be_nil
    expect(snapshot.match_status).to eq("rejected")
  end

  it "updates matching snapshots of the same identity" do
    other_snapshot =
      KpopChartSnapshot.create!(
        source: source,
        captured_at: Time.zone.parse("2026-12-15T00:00:00Z"),
        rank: 2,
        title: "Song",
        artist_raw: "ILLIT",
        artist_key: "illit",
        album_raw: "BREAK EVEN",
        latest: false,
      )

    described_class.new.apply(
      snapshot,
      status: "accepted",
      album_key: album.key,
      confidence: 1.0,
    )

    expect(other_snapshot.reload.album_key).to eq(album.key)
    expect(other_snapshot.match_status).to eq("ai")
  end

  it "does not create a conflicting alias on another album" do
    conflict_album =
      KpopAlbum.create!(
        key: "illit--conflict--2026",
        artist_key: "illit",
        title: "CONFLICT",
        normalized_title: "conflict",
        album_type: "single",
      )
    KpopAlbumAlias.create!(
      album: conflict_album,
      alias_text: "BREAK EVEN",
      normalized: "break even",
    )

    described_class.new.apply(
      snapshot,
      status: "accepted",
      album_key: album.key,
      confidence: 1.0,
    )

    expect(
      KpopAlbumAlias.where(album: album, normalized: "break even"),
    ).to be_empty
    expect(
      KpopAlbumAlias.where(album: conflict_album, normalized: "break even").count,
    ).to eq(1)
  end

  it "moves unlocked topic album entities to the accepted album" do
    old_album =
      KpopAlbum.create!(
        key: "illit--old--2026",
        artist_key: "illit",
        title: "OLD",
        normalized_title: "old",
        album_type: "single",
      )
    topic = Fabricate(:topic)
    KpopTopicEntity.create!(
      topic_id: topic.id,
      entity_type: "album",
      entity_key: old_album.key,
      confidence: 0.5,
      source: "auto",
    )
    snapshot.update!(album_key: old_album.key)

    described_class.new.apply(
      snapshot,
      status: "accepted",
      album_key: album.key,
      confidence: 1.0,
    )

    expect(
      KpopTopicEntity.find_by(topic_id: topic.id, entity_type: "album")&.entity_key,
    ).to eq(album.key)
    expect(topic.reload.custom_fields["kpop_album_key"]).to eq(album.key)
  end
end

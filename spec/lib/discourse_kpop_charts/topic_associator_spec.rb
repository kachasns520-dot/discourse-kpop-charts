# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::TopicAssociator do
  let(:user) { Fabricate(:admin) }
  let(:category) { Fabricate(:category) }
  let(:raw) do
    <<~RAW
      **艺人**：ILLIT

      **专辑**：BREAK EVEN

      **发行**：2026-10-26

      **主打**：체포하겠어

      ### 曲目列表

      1. 체포하겠어
      2. It's Me
    RAW
  end

  before do
    artist =
      KpopArtist.create!(
        key: "illit",
        display_name: "ILLIT",
        tag_name: "illit",
        kind: "group",
        names: { "ko" => ["아일릿"] },
      )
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
    Fabricate(:tag, name: "illit")
  end

  let(:topic) do
    PostCreator.new(
      user,
      title: "ILLIT《BREAK EVEN》 2026.10.26 迷你专辑",
      raw: raw,
      category: category.id,
      tags: ["illit"],
    ).create.topic
  end

  it "associates the album and artist from the title and first post" do
    described_class.new(topic).associate!

    album = KpopAlbum.find_by(key: "illit--break-even--2026")
    expect(album).to be_present
    expect(album.title).to eq("BREAK EVEN")
    expect(album.release_date).to eq(Date.new(2026, 10, 26))
    expect(album.album_type).to eq("mini")

    expect(KpopTopicEntity.where(topic_id: topic.id).pluck(:entity_type, :entity_key)).to contain_exactly(
      ["artist", "illit"],
      ["album", "illit--break-even--2026"],
    )

    expect(album.tracks.order(:track_number).pluck(:title)).to eq(["체포하겠어", "It's Me"])

    topic.reload
    expect(topic.custom_fields["kpop_artist_keys"]).to eq(["illit"])
    expect(topic.custom_fields["kpop_album_key"]).to eq("illit--break-even--2026")
  end

  it "is idempotent" do
    2.times { described_class.new(topic).associate! }

    expect(KpopTopicEntity.where(topic_id: topic.id).count).to eq(2)
    expect(KpopAlbum.where(key: "illit--break-even--2026").count).to eq(1)
  end

  it "skips auto-association when two artists share the same alias" do
    other =
      KpopArtist.create!(
        key: "illit-two",
        display_name: "ILLIT TWO",
        tag_name: "illit-two",
        kind: "group",
      )
    KpopArtistAlias.create!(
      artist: other,
      alias_text: "ILLIT",
      normalized: "illit",
      match_policy: "token",
      min_length: 3,
    )

    ambiguous_topic =
      PostCreator.new(
        user,
        title: "ILLIT《BREAK EVEN》 2026.10.26 迷你专辑",
        raw: raw,
        category: category.id,
        tags: [],
      ).create.topic

    expect(KpopTopicEntity.where(topic_id: ambiguous_topic.id)).to be_empty
    expect(KpopAlbum.where(key: "illit--break-even--2026")).to be_empty
  end

  it "skips auto-association when multiple albums match the topic album title" do
    album_one =
      KpopAlbum.create!(
        key: "illit--shared-one--2026",
        artist_key: "illit",
        title: "SHARED ONE",
        normalized_title: "shared one",
        album_type: "mini",
      )
    album_two =
      KpopAlbum.create!(
        key: "illit--shared-two--2026",
        artist_key: "illit",
        title: "SHARED TWO",
        normalized_title: "shared two",
        album_type: "mini",
      )
    [album_one, album_two].each do |record|
      KpopAlbumAlias.create!(
        album: record,
        alias_text: "Shared Album",
        normalized: "shared album",
      )
    end

    ambiguous_topic =
      PostCreator.new(
        user,
        title: "ILLIT《Shared Album》 2026.10.26 迷你专辑",
        raw: "**艺人**：ILLIT\n\n**专辑**：Shared Album",
        category: category.id,
        tags: [],
      ).create.topic

    expect(KpopTopicEntity.where(topic_id: ambiguous_topic.id)).to be_empty
  end
end

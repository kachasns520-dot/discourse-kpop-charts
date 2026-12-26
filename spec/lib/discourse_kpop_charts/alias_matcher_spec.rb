# frozen_string_literal: true

require "rails_helper"

RSpec.describe DiscourseKpopCharts::AliasMatcher do
  let!(:illit) do
    KpopArtist.create!(
      key: "illit",
      display_name: "ILLIT",
      tag_name: "illit",
      kind: "group",
      names: { "ko" => ["아일릿"] },
    )
  end
  let!(:idle) do
    KpopArtist.create!(
      key: "idle",
      display_name: "i-dle",
      tag_name: "idle",
      kind: "group",
      names: { "ko" => ["여자아이들"] },
    )
  end

  before do
    KpopArtistAlias.create!(
      artist: illit,
      alias_text: "ILLIT",
      normalized: "illit",
      match_policy: "token",
      min_length: 3,
    )
    KpopArtistAlias.create!(
      artist: illit,
      alias_text: "아일릿",
      normalized: "아일릿",
      match_policy: "token",
      min_length: 3,
    )
    KpopArtistAlias.create!(
      artist: idle,
      alias_text: "(G)I-DLE",
      normalized: "gidle",
      match_policy: "token",
      min_length: 3,
    )
    KpopArtistAlias.create!(
      artist: idle,
      alias_text: "i-dle",
      normalized: "idle",
      match_policy: "token",
      min_length: 3,
    )
    KpopArtistAlias.create!(
      artist: idle,
      alias_text: "여자아이들",
      normalized: "여자아이들",
      match_policy: "token",
      min_length: 3,
    )
  end

  it "matches Korean and English forms to the same artist" do
    matcher = described_class.new

    expect(matcher.match_one("아일릿(ILLIT)")&.key).to eq("illit")
    expect(matcher.match_one("ILLIT")&.key).to eq("illit")
    expect(matcher.match_one("(G)I-DLE")&.key).to eq("idle")
    expect(matcher.match_one("i-dle")&.key).to eq("idle")
    expect(matcher.match_one("여자아이들")&.key).to eq("idle")
  end

  it "does not match a short token alias" do
    wayv = KpopArtist.create!(key: "wayv", display_name: "WAYV", tag_name: "wayv")
    KpopArtistAlias.create!(
      artist: wayv,
      alias_text: "v",
      normalized: "v",
      match_policy: "token",
      min_length: 3,
    )

    matcher = described_class.new
    expect(matcher.match_one("V")).to be_nil
    expect(matcher.match_one("PLAVE")).to be_nil
  end

  it "allows an exact short alias only when the whole field matches" do
    wayv = KpopArtist.create!(key: "wayv", display_name: "WAYV", tag_name: "wayv")
    KpopArtistAlias.create!(
      artist: wayv,
      alias_text: "v",
      normalized: "v",
      match_policy: "exact_field",
      min_length: 1,
    )

    matcher = described_class.new
    expect(matcher.match_one("V")&.key).to eq("wayv")
    expect(matcher.match_one("PLAVE")).to be_nil
  end

  it "returns nil when two artists have the same exact alias" do
    first = KpopArtist.create!(key: "first", display_name: "First", tag_name: "first")
    second = KpopArtist.create!(key: "second", display_name: "Second", tag_name: "second")
    KpopArtistAlias.create!(
      artist: first,
      alias_text: "same",
      normalized: "same",
      match_policy: "token",
      min_length: 3,
    )
    KpopArtistAlias.create!(
      artist: second,
      alias_text: "same",
      normalized: "same",
      match_policy: "token",
      min_length: 3,
    )

    matcher = described_class.new
    expect(matcher.match_one("same")).to be_nil
    expect(matcher.match_all("same").map(&:key)).to contain_exactly("first", "second")
  end
end

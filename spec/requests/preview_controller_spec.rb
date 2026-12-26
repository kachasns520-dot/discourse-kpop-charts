# frozen_string_literal: true

require "rails_helper"
require_relative "../support/kpop_chart_test_data"

RSpec.describe "Kpop chart preview", type: :request do
  include KpopChartTestData

  let(:user) { Fabricate(:user) }
  let!(:data) { create_kpop_chart_data }

  before do
    SiteSetting.kpop_charts_enabled = true
    sign_in(user) unless RSpec.current_example.metadata[:signed_out]
  end

  after { SiteSetting.kpop_charts_enabled = false }

  it "matches a new draft from title, tags and raw" do
    post "/kpop-charts/preview.json",
         params: {
           title: "ILLIT《BREAK EVEN》 2026.10.26 迷你专辑",
           raw: "**艺人**：ILLIT\n\n**专辑**：BREAK EVEN\n\n**发行**：2026-10-26",
           tags: ["illit"],
         }

    expect(response.status).to eq(200)
    body = JSON.parse(response.body)
    expect(body["locked"]).to eq(false)
    expect(body["artists"].map { |artist| artist["key"] }).to eq(["illit"])
    expect(body.dig("album", "key")).to eq(data[:album].key)
    expect(body["confidence"]).to be >= 0.9
    expect(body["source"]).to eq("tag")
  end

  it "honors locked topic entities when editing an old post" do
    topic = Fabricate(:topic)
    KpopTopicEntity.create!(
      topic_id: topic.id,
      entity_type: "artist",
      entity_key: "illit",
      confidence: 0.99,
      source: "manual",
      locked: true,
    )
    KpopTopicEntity.create!(
      topic_id: topic.id,
      entity_type: "album",
      entity_key: data[:album].key,
      confidence: 0.99,
      source: "manual",
      locked: true,
    )

    post "/kpop-charts/preview.json", params: { topic_id: topic.id, title: "随便", raw: "随便" }

    body = JSON.parse(response.body)
    expect(body["locked"]).to eq(true)
    expect(body.dig("album", "key")).to eq(data[:album].key)
  end

  it "searches Korean, Chinese and English aliases" do
    get "/kpop-charts/search.json", params: { q: "아일릿" }
    expect(JSON.parse(response.body)["artists"].map { |artist| artist["key"] }).to include("illit")

    get "/kpop-charts/search.json", params: { q: "艾力特" }
    expect(JSON.parse(response.body)["artists"].map { |artist| artist["key"] }).to include("illit")

    get "/kpop-charts/search.json", params: { q: "break even", type: "album" }
    body = JSON.parse(response.body)
    expect(body["artists"]).to eq([])
    expect(body["albums"].map { |album| album["key"] }).to include(data[:album].key)
  end

  it "returns an empty result for an unknown query" do
    get "/kpop-charts/search.json", params: { q: "없는검색어" }

    body = JSON.parse(response.body)
    expect(body["artists"]).to eq([])
    expect(body["albums"]).to eq([])
  end

  it "keeps search queries constant when many artists have aliases" do
    12.times do |index|
      artist =
        KpopArtist.create!(
          key: "search-artist-#{index}",
          display_name: "Search Artist #{index}",
          tag_name: "search-artist-#{index}",
          kind: "group",
        )
      3.times do |alias_index|
        KpopArtistAlias.create!(
          artist: artist,
          alias_text: "Search Artist #{index} #{alias_index}",
          normalized: "search artist #{index} #{alias_index}",
        )
      end
    end

    queries = track_sql_queries { get "/kpop-charts/search.json", params: { q: "Search Artist" } }

    expect(queries.size).to be <= 30
  end

  it "requires login", :signed_out do
    post "/kpop-charts/preview.json", params: { title: "ILLIT", raw: "" }

    expect(response.status).to eq(403)
  end
end



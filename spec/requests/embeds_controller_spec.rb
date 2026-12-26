# frozen_string_literal: true

require "rails_helper"
require_relative "../support/kpop_chart_test_data"

RSpec.describe "Kpop chart embed", type: :request do
  include KpopChartTestData

  let!(:data) { create_kpop_chart_data }

  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "returns the chart payload for an album key" do
    get "/kpop-charts/embed.json", params: { album: data[:album].key }

    expect(response.status).to eq(200)
    body = JSON.parse(response.body)
    expect(body.dig("album", "title")).to eq("BREAK EVEN")
    expect(body.dig("ichart", "rank")).to eq(3)
    expect(body.dig("ichart", "score")).to eq(132)
    expect(body.dig("ichart", "pak_count")).to eq(0)
    expect(body.dig("ichart", "ak_count")).to eq(0)
    expect(body.dig("sales", "rows").first["label"]).to eq(
      I18n.t("kpop_charts.sources.hanteo_weekly_album"),
    )
    expect(body.dig("stage", "count")).to eq(3)
  end

  it "uses topic entities when no artist or album is given" do
    topic = Fabricate(:topic)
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
      entity_key: data[:album].key,
      confidence: 0.95,
      source: "structured",
    )

    get "/kpop-charts/embed.json", params: { topic_id: topic.id }

    body = JSON.parse(response.body)
    expect(body.dig("album", "key")).to eq(data[:album].key)
    expect(body.dig("ichart", "rank")).to eq(3)
  end

  it "filters sections" do
    get "/kpop-charts/embed.json", params: { album: data[:album].key, sections: "sales" }

    body = JSON.parse(response.body)
    expect(body["sales"]).to be_present
    expect(body["ichart"]).to be_nil
    expect(body["stage"]).to be_nil
  end

  it "returns an empty payload for an unknown album" do
    get "/kpop-charts/embed.json", params: { album: "missing--album" }

    body = JSON.parse(response.body)
    expect(body["empty"]).to eq(true)
    expect(body["album"]).to be_nil
    expect(body["ichart"]).to be_nil
  end

  it "returns 404 for a private message topic to an anonymous user" do
    private_topic = Fabricate(:private_message_topic)

    get "/kpop-charts/embed.json", params: { topic_id: private_topic.id }

    expect(response.status).to eq(404)
  end

  it "is not available when the plugin is disabled" do
    SiteSetting.kpop_charts_enabled = false

    get "/kpop-charts/embed.json", params: { album: data[:album].key }

    expect(response.status).to eq(404)
  end
end

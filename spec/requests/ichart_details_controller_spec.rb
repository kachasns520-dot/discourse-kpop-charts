# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Kpop iChart detail", type: :request do
  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "returns the mapped detail rows" do
    allow(DiscourseKpopCharts::IchartDetail).to receive(:fetch).with("53128").and_return(
      {
        "song_id" => "53128",
        "rows" => [
          {
            "platform" => "Melon",
            "chart" => "日榜",
            "rank" => 3,
            "score" => 25,
            "advantage" => 5,
          },
        ],
      },
    )

    get "/kpop-charts/ichart-detail.json", params: { song_id: "53128" }

    expect(response.status).to eq(200)
    body = JSON.parse(response.body)
    expect(body.dig("rows", 0, "platform")).to eq("Melon")
    expect(body.dig("rows", 0, "chart")).to eq("日榜")
    expect(body.dig("rows", 0, "rank")).to eq(3)
  end

  it "rejects a non-numeric song id" do
    get "/kpop-charts/ichart-detail.json", params: { song_id: "abc" }

    expect(response.status).to eq(404)
  end

  it "is not available when the plugin is disabled" do
    SiteSetting.kpop_charts_enabled = false

    get "/kpop-charts/ichart-detail.json", params: { song_id: "53128" }

    expect(response.status).to eq(404)
  end
end

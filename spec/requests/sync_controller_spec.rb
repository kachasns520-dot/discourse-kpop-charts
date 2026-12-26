# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Kpop chart sync", type: :request do
  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "lets an admin trigger the chart syncs" do
    sign_in(Fabricate(:admin))
    allow(DiscourseKpopCharts::IchartImporter).to receive(:sync!).and_return(
      { sources: 1, rows: 57, skipped: 0, errors: [] },
    )

    allow(DiscourseKpopCharts::HanteoSync).to receive(:sync!).and_return(
      { sources: 4, rows: 400, skipped: 0, errors: [] },
    )

    allow(DiscourseKpopCharts::HanteoDetailSync).to receive(:sync!).and_return(
      { sources: 1, rows: 95, skipped: 0, errors: [] },
    )

    allow(DiscourseKpopCharts::StageSync).to receive(:sync!).and_return(
      { sources: 1, rows: 21, skipped: 0, errors: [] },
    )

    allow(DiscourseKpopCharts::CircleSync).to receive(:sync!).and_return(
      { sources: 1, rows: 100, skipped: 0, errors: [] },
    )

    post "/kpop-charts/sync"

    expect(response.status).to eq(200)
    body = JSON.parse(response.body)
    expect(body.dig("ichart", "rows")).to eq(57)
    expect(body.dig("hanteo", "rows")).to eq(400)
    expect(body.dig("hanteo_detail", "rows")).to eq(95)
    expect(body.dig("stage", "rows")).to eq(21)
    expect(body.dig("circle", "rows")).to eq(100)
  end

  it "rejects a non-admin user" do
    sign_in(Fabricate(:user))

    post "/kpop-charts/sync"

    expect(response.status).to eq(403)
  end
end

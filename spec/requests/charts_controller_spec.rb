# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Kpop charts topic payload", type: :request do
  let(:topic) { Fabricate(:topic) }

  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "returns the payload for a topic" do
    get "/kpop-charts/topic/#{topic.id}.json"

    expect(response.status).to eq(200)
    body = JSON.parse(response.body)
    expect(body["schema"]).to eq("kpop.chart.payload/1")
    expect(body["context"]).to be_present
  end

  it "returns 404 for a private message topic to an anonymous user" do
    private_topic = Fabricate(:private_message_topic)

    get "/kpop-charts/topic/#{private_topic.id}.json"

    expect(response.status).to eq(404)
  end

  it "returns 404 when the plugin is disabled" do
    SiteSetting.kpop_charts_enabled = false

    get "/kpop-charts/topic/#{topic.id}.json"

    expect(response.status).to eq(404)
  end
end

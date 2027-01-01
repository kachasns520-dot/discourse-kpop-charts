# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Kpop chart sync", type: :request do
  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "queues the chart sync job for an admin" do
    sign_in(Fabricate(:admin))

    allow(Jobs).to receive(:enqueue).with(:kpop_charts_sync_all).and_return("job-123")

    post "/kpop-charts/sync"

    expect(Jobs).to have_received(:enqueue).with(:kpop_charts_sync_all)
    expect(response.status).to eq(202)
    body = JSON.parse(response.body)
    expect(body["queued"]).to eq(true)
    expect(body["job_id"]).to eq("job-123")
  end

  it "rejects a non-admin user" do
    sign_in(Fabricate(:user))

    post "/kpop-charts/sync"

    expect(response.status).to eq(403)
  end
end

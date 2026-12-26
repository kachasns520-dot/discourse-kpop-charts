# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Kpop chart matching", type: :request do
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
      captured_at: Time.zone.now,
      rank: 1,
      title: "Song",
      artist_raw: "ILLIT",
      artist_key: "illit",
      album_raw: "BREAK EVEN",
      latest: true,
    )
  end

  before { SiteSetting.kpop_charts_enabled = true }
  after { SiteSetting.kpop_charts_enabled = false }

  it "rejects non-admins" do
    sign_in(Fabricate(:user))

    get "/kpop-charts/matching/pending.json"

    expect(response.status).to eq(403)
  end

  it "lists pending snapshots for admins" do
    sign_in(Fabricate(:admin))

    get "/kpop-charts/matching/pending.json"

    expect(response.status).to eq(200)
    items = JSON.parse(response.body)["items"]
    expect(items.map { |item| item["snapshot_id"] }).to include(snapshot.id)
  end

  it "rejects an album from another artist" do
    sign_in(Fabricate(:admin))

    post "/kpop-charts/matching/decisions.json",
         params: {
           items: [
             {
               snapshot_id: snapshot.id,
               status: "accepted",
               album_key: other_album.key,
             },
           ],
         }

    expect(response.status).to eq(200)
    result = JSON.parse(response.body)["results"].first
    expect(result["ok"]).to eq(false)
    expect(snapshot.reload.album_key).to be_nil
  end

  it "accepts a matching album and records the reviewer" do
    admin = Fabricate(:admin)
    sign_in(admin)

    post "/kpop-charts/matching/decisions.json",
         params: {
           items: [
             {
               snapshot_id: snapshot.id,
               status: "accepted",
               album_key: album.key,
               confidence: 0.9,
             },
           ],
         }

    expect(response.status).to eq(200)
    expect(snapshot.reload.album_key).to eq(album.key)
    decision = KpopMatchDecision.find_by(source_key: source.key)
    expect(decision.reviewed_by_id).to eq(admin.id)
    expect(decision.reviewed_at).to be_present
  end
end

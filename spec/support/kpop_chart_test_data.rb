# frozen_string_literal: true

module KpopChartTestData
  def create_kpop_chart_data
    artist = KpopArtist.create!(
      key: "illit",
      display_name: "ILLIT",
      tag_name: "illit",
      kind: "group",
      names: { "ko" => ["아일릿"], "zh" => ["艾力特"] },
    )

    [
      ["ILLIT", "illit"],
      ["아일릿", "아일릿"],
      ["艾力特", "艾力特"],
    ].each do |text, normalized|
      KpopArtistAlias.create!(artist: artist, alias_text: text, normalized: normalized)
    end

    album = KpopAlbum.create!(
      key: "illit--break-even--2026",
      artist_key: artist.key,
      title: "BREAK EVEN",
      normalized_title: "break even",
      release_date: Date.new(2026, 10, 26),
      album_type: "mini",
    )

    [
      ["BREAK EVEN", "break even"],
      ["브레이크 이븐", "브레이크 이븐"],
    ].each do |text, normalized|
      KpopAlbumAlias.create!(album: album, alias_text: text, normalized: normalized)
    end

    track_source = KpopChartSource.create!(
      key: "melon.top100",
      kind: "track",
      label: "Melon TOP100",
      cadence: "hourly",
    )
    album_source = KpopChartSource.create!(
      key: "hanteo.weekly.album",
      kind: "album",
      label: "Hanteo 周间专辑榜",
      cadence: "weekly",
    )
    ichart_source = KpopChartSource.create!(
      key: "ichart.live",
      kind: "track",
      label: "iChart 实时",
      cadence: "hourly",
    )

    now = Time.zone.parse("2026-12-16T00:00:00Z")
    KpopChartSnapshot.create!(
      source: track_source,
      captured_at: now,
      rank: 3,
      title: "체포하겠어",
      artist_raw: "아일릿(ILLIT)",
      artist_key: artist.key,
      album_key: album.key,
      song_key: "illit:체포하겠어",
      change: 1,
      peak: 3,
      latest: true,
    )
    KpopChartSnapshot.create!(
      source: track_source,
      captured_at: now,
      rank: 28,
      title: "It's Me",
      artist_raw: "아일릿(ILLIT)",
      artist_key: artist.key,
      album_key: album.key,
      song_key: "illit:it s me",
      change: 0,
      peak: 28,
      latest: true,
    )
    KpopChartSnapshot.create!(
      source: album_source,
      captured_at: now,
      rank: 10,
      score: 4415,
      sales_volume: 3569,
      title: "BREAK EVEN",
      artist_raw: "아일릿",
      artist_key: artist.key,
      album_key: album.key,
      song_key: "illit:break even",
      change: 0,
      peak: 10,
      latest: true,
    )
    KpopChartSnapshot.create!(
      source: ichart_source,
      captured_at: now,
      source_url: "https://ichart.kr/song/12345",
      rank: 3,
      score: 132,
      title: "체포하겠어",
      artist_raw: "아일릿(ILLIT)",
      artist_key: artist.key,
      album_key: album.key,
      song_key: "illit:체포하겠어",
      change: 0,
      peak: 3,
      pak_count: 0,
      ak_count: 0,
      latest: true,
    )

    [
      ["M Countdown", Date.new(2026, 11, 5), "win", "1位"],
      ["Music Bank", Date.new(2026, 11, 6), "candidate", "候补"],
      ["Inkigayo", Date.new(2026, 11, 8), "appearance", "出演"],
    ].each do |show, date, result, note|
      KpopStageRecord.create!(
        artist_key: artist.key,
        album_key: album.key,
        show_name: show,
        performed_on: date,
        result: result,
        note: note,
      )
    end

    DiscourseKpopCharts::DatasetCache.bump!

    {
      artist: artist,
      album: album,
      track_source: track_source,
      album_source: album_source,
      ichart: ichart_source,
    }
  end
end




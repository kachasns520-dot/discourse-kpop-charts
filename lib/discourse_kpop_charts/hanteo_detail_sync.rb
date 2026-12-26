# frozen_string_literal: true

module DiscourseKpopCharts
  class HanteoDetailSync
    ALBUM_PAGE = "https://hanteochart.com/ko/albums"
    GRAPH_URL = "https://hanteochart.com/api/chart-graph"
    SOURCE_KEY = "hanteo.detail.album"
    SOURCE_LABEL = "Hanteo 首周销量"

    def self.sync!(limit: nil)
      new.sync!(limit: limit)
    end

    def sync!(limit: nil)
      source = KpopChartSource.find_or_initialize_by(key: SOURCE_KEY)
      source.assign_attributes(
        kind: "album",
        label: SOURCE_LABEL,
        cadence: "release",
        enabled: true,
      )
      source.save!

      albums = KpopAlbum.where.not(hanteo_album_id: nil)
      albums = albums.limit(limit.to_i) if limit.present?
      rows = 0
      errors = []

      albums.find_each do |album|
        query = URI.encode_www_form(
            type: "album",
            term: "real",
            field: "initial_value",
            idx: album.hanteo_album_id,
          )
          data = fetch("#{GRAPH_URL}?#{query}")
          sales = data.dig("data", "sumValue").to_i
          next if sales <= 0

          source.snapshots.where(album_key: album.key).update_all(latest: false)
          source.snapshots.create!(
            captured_at: Time.zone.now,
            rank: 0,
            title: album.title,
            artist_raw: album.artist_key,
            album_raw: album.title,
            artist_key: album.artist_key,
            album_key: album.key,
            song_key: [album.artist_key, Normalizer.song_title(album.title)].compact.join(":"),
            change: 0,
            is_new: false,
            peak: 0,
            score: nil,
            sales_volume: sales,
            source_url: "#{ALBUM_PAGE}/#{album.hanteo_album_id}",
            latest: true,
            match_status: "auto",
            match_confidence: 1.0,
          )
          rows += 1
      rescue => e
        errors << { album: album.key, error: e.message }
      end

      DatasetCache.bump! if rows.positive?
      source.update!(
        last_captured_at: Time.zone.now,
        last_success_at: Time.zone.now,
        last_error: nil,
        row_count: rows,
      )
      { sources: 1, rows: rows, skipped: 0, errors: errors }
    end

    private

    def fetch(url)
      uri = URI(url)
      http = FinalDestination::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 10
      http.read_timeout = 20
      request = Net::HTTP::Get.new(uri)
      request["User-Agent"] = "curl/8.5.0"
      request["Referer"] = "https://hanteochart.com/"
      response = http.request(request)
      raise "Hanteo graph HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body.to_s)
    end
  end
end

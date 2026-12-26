# frozen_string_literal: true

module DiscourseKpopCharts
  class HanteoDetailSync
    ALBUM_PAGE = "https://hanteochart.com/ko/albums"
    GRAPH_URL = "https://hanteochart.com/api/chart-graph"
    SOURCE_KEY = "hanteo.detail.album"
    SOURCE_LABEL = "Hanteo first-week sales"
    CURSOR_KEY = "kpop-charts:cursor:hanteo_detail"
    MAX_RUN_SECONDS = 300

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

      albums = next_batch(limit)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + MAX_RUN_SECONDS
      rows = 0
      errors = []
      batch_captured_at = Time.zone.now.beginning_of_day

      albums.each do |album|
        if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline
          errors << { album: nil, error: "time budget exceeded" }
          break
        end

        query = URI.encode_www_form(
            type: "album",
            term: "real",
            field: "initial_value",
            idx: album.hanteo_album_id,
          )
          data = fetch("#{GRAPH_URL}?#{query}")
          sales = data.dig("data", "sumValue").to_i
          next if sales <= 0

          captured_at = batch_captured_at + album.id.seconds
          KpopChartSnapshot.transaction do
            source.snapshots.where(album_key: album.key).update_all(latest: false)
            source.snapshots.find_or_initialize_by(
              captured_at: captured_at,
              rank: 0,
            ).update!(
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
          end
          rows += 1
      rescue => e
        errors << { album: album.key, error: e.message }
      end

      DatasetCache.bump! if rows.positive?
      source.update!(
        last_captured_at: Time.zone.now,
        last_success_at: errors.empty? ? Time.zone.now : source.last_success_at,
        last_error: errors.presence&.to_json,
        row_count: rows,
      )
      { sources: 1, rows: rows, skipped: 0, errors: errors }
    end

    private

    def next_batch(limit)
      scope = KpopAlbum.where.not(hanteo_album_id: nil).order(:id)
      return scope.find_each if limit.blank?

      size = limit.to_i
      return scope.find_each if size <= 0

      total = scope.count
      return [] if total.zero?

      offset = Discourse.redis.get(CURSOR_KEY).to_i % total
      batch = scope.offset(offset).limit(size).to_a
      if batch.empty? && offset.positive?
        offset = 0
        batch = scope.limit(size).to_a
      end
      next_offset = offset + batch.size
      next_offset = 0 if next_offset >= total
      Discourse.redis.set(CURSOR_KEY, next_offset, ex: 1.week.to_i)
      batch
    end

    def fetch(url)
      uri = URI(url)
      http = HttpClient.build(uri, read_timeout: 20)
      request = Net::HTTP::Get.new(uri)
      request["User-Agent"] = "DiscourseKpopCharts/1.0.0"
      request["Referer"] = "https://hanteochart.com/"
      response = http.request(request)
      raise "Hanteo graph HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(HttpClient.body(response))
    end
  end
end

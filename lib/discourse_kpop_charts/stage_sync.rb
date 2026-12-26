# frozen_string_literal: true

module DiscourseKpopCharts
  class StageSync
    SOURCE_KEY = "youtube.stage"
    SEARCH_URL = "https://www.youtube.com/results"

    SHOW_PATTERNS = {
      "Music Bank" => /music\s*bank|뮤직뱅크/i,
      "Show! Music Core" => /music\s*core|음악중심/i,
      "Inkigayo" => /inkigayo|인기가요/i,
      "M Countdown" => /m\s*countdown|엠카운트다운/i,
      "Show Champion" => /show\s*champion|쇼챔피언/i,
      "The Show" => /the\s*show|더쇼/i,
    }.freeze

    STAGE_PATTERN = /stage|무대|encore|앵콜|fullcam|직캠|fancam|1위|1位|win/i
    WIN_PATTERN = /1위|1位|\bwin\b|trophy|우승/i

    def self.sync!(limit: nil)
      new.sync!(limit: limit)
    end

    def sync!(limit: nil)
      source = KpopChartSource.find_or_initialize_by(key: SOURCE_KEY)
      source.assign_attributes(
        kind: "stage",
        label: "YouTube 打歌舞台",
        cadence: "daily",
        enabled: true,
      )
      source.save!

      albums = KpopAlbum.where("release_date >= ?", 90.days.ago.to_date)
        .where.not(title: [nil, ""])
        .order(release_date: :desc)
      albums = albums.limit(limit.to_i) if limit.present?

      rows = 0
      errors = []
      albums.find_each do |album|
        rows += sync_album(album)
      rescue => e
        errors << { album: album.key, error: e.message }
      end

      source.update!(
        last_captured_at: Time.zone.now,
        last_success_at: Time.zone.now,
        last_error: errors.presence&.to_json,
        row_count: rows,
      )
      { sources: 1, rows: rows, skipped: 0, errors: errors }
    end

    private

    def sync_album(album)
      artist = KpopArtist.find_by(key: album.artist_key)
      artist_name = artist&.display_name.presence || album.artist_key
      queries = [
        "#{artist_name} #{album.title} encore",
        "#{artist_name} #{album.title} 1위",
      ]

      videos = queries.flat_map { |query| search(query) }.uniq { |video| video["videoId"] }
      rows = 0

      videos.each do |video|
        title = video_title(video)
        next if title.blank?
        next unless title.match?(STAGE_PATTERN)

        show_name = SHOW_PATTERNS.find { |_name, pattern| title.match?(pattern) }&.first
        next if show_name.blank?

        performed_on = date_from_title(title) || date_from_video(video["videoId"])
        next if performed_on.blank?
        next if performed_on < album.release_date - 30.days || performed_on > Date.current + 1.day

        result = title.match?(WIN_PATTERN) && !title.match?(/후보|candidate|nominee/i) ? "win" : "appearance"
        note = result == "win" ? "1位" : "打歌舞台"
        record = KpopStageRecord.find_or_initialize_by(
          artist_key: album.artist_key,
          album_key: album.key,
          show_name: show_name,
          performed_on: performed_on,
        )
        record.source_url ||= "https://www.youtube.com/watch?v=#{video["videoId"]}"
        record.assign_attributes(
          result: result,
          note: note,
          source_url: "https://www.youtube.com/watch?v=#{video["videoId"]}",
        )
        record.save!
        rows += 1
      end

      rows
    end

    def search(query)
      uri = URI(SEARCH_URL)
      uri.query = URI.encode_www_form(search_query: query)
      html = fetch(uri)
      match = html.match(/var ytInitialData = (\{.*?\});<\/script>/m)
      return [] if match.blank?

      data = JSON.parse(match[1])
      videos = []
      collect_videos(data, videos)
      videos.first(8)
    rescue => e
      Rails.logger.warn("[kpop-charts] YouTube stage search failed: #{e.message}")
      []
    end

    def collect_videos(node, videos)
      case node
      when Hash
        if node["videoRenderer"].present?
          videos << node["videoRenderer"]
        end
        node.each_value { |value| collect_videos(value, videos) }
      when Array
        node.each { |value| collect_videos(value, videos) }
      end
    end

    def video_title(video)
      Array(video.dig("title", "runs")).map { |run| run["text"] }.join
    end

    def date_from_title(title)
      match = title.match(/\b(20\d{2})(\d{2})(\d{2})\b/) || title.match(/\b(\d{2})(\d{2})(\d{2})\b/)
      return if match.blank?

      year = match[1].length == 4 ? match[1].to_i : 2000 + match[1].to_i
      Date.new(year, match[2].to_i, match[3].to_i)
    rescue ArgumentError
      nil
    end

    def date_from_video(video_id)
      return if video_id.blank?

      html = fetch(URI("https://www.youtube.com/watch?v=#{video_id}"))
      value = html[/"uploadDate":"(\d{4}-\d{2}-\d{2})/, 1] ||
        html[/itemprop="datePublished" content="(\d{4}-\d{2}-\d{2})/, 1]
      Date.parse(value) if value.present?
    rescue => e
      Rails.logger.warn("[kpop-charts] YouTube stage date failed for #{video_id}: #{e.message}")
      nil
    end

    def fetch(uri)
      http = FinalDestination::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 10
      http.read_timeout = 25
      request = Net::HTTP::Get.new(uri)
      request["User-Agent"] = "Mozilla/5.0"
      response = http.request(request)
      raise "YouTube HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      response.body.to_s.force_encoding(Encoding::UTF_8)
    end
  end
end

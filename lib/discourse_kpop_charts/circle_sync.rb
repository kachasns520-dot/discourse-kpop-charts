# frozen_string_literal: true

module DiscourseKpopCharts
  class CircleSync
    DATELIST_URL = "https://circlechart.kr/data/api/chart_func/onoff/datelist"
    ALBUM_URL = "https://circlechart.kr/data/api/chart/album"
    ALBUM_PAGE = "https://circlechart.kr/page_chart/album.circle"
    SOURCE_KEY = "circle.album.album_cnt"

    def self.sync!
      new.sync!
    end

    def sync!
      year, week = latest_week
      rows = album_rows(year, week)
      return { sources: 0, rows: 0, skipped: 0, errors: ["Circle returned no album rows"] } if rows.empty?

      Importer.new.import(
        "sources" => [
          {
            "key" => SOURCE_KEY,
            "kind" => "album",
            "label" => "Circle Chart 专辑出货量",
            "cadence" => "weekly",
            "captured_at" => Time.zone.now.iso8601,
            "rows" => rows,
          },
        ],
      )
    rescue => e
      Rails.logger.warn("[kpop-charts] Circle sync failed: #{e.message}")
      { sources: 0, rows: 0, skipped: 0, errors: [e.message] }
    end

    private

    def latest_week
      data = post(
        DATELIST_URL,
        "termGbn" => "week",
        "yearTime" => "3",
        "serviceGbn" => "ALBUM",
      )
      entry = (data["List"] || {}).values.max_by { |row| row["TimeKey"].to_i }
      raise "Circle datelist is empty" if entry.blank?

      key = entry["TimeKey"].to_s
      [key[0, 4], key[4, 2]]
    end

    def album_rows(year, week)
      data = post(
        ALBUM_URL,
        "nationGbn" => "T",
        "serviceGbn" => "ALBUM",
        "termGbn" => "week",
        "hitYear" => year,
        "targetTime" => week,
        "yearTime" => "3",
        "curUrl" => ALBUM_PAGE,
      )

      (data["List"] || {}).values.filter_map do |row|
        rank = row["SERVICE_RANKING"].to_i
        album = row["ALBUM_NAME"].to_s.strip
        artist = row["ARTIST_NAME"].to_s.strip
        next if rank <= 0 || album.blank? || artist.blank?

        {
          "rank" => rank,
          "title" => album,
          "artist" => artist,
          "album" => album,
          "create_album" => true,
          "sales_volume" => row["Album_CNT"].to_i,
          "change" => change_for(row),
          "url" => ALBUM_PAGE,
        }
      end
    end

    def change_for(row)
      return 0 if row["RankStatus"].to_s == "new"

      change = row["RankChange"].to_i
      row["RankStatus"].to_s == "down" ? -change : change
    end

    def post(url, form)
      uri = URI(url)
      http = FinalDestination::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 10
      http.read_timeout = 20

      request = Net::HTTP::Post.new(uri)
      request["Accept"] = "application/json"
      request["Content-Type"] = "application/x-www-form-urlencoded"
      request["Referer"] = ALBUM_PAGE
      request["User-Agent"] = "curl/8.5.0"
      request["X-Requested-With"] = "XMLHttpRequest"
      request.body = URI.encode_www_form(form)

      response = http.request(request)
      raise "Circle HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body.to_s)
    end
  end
end

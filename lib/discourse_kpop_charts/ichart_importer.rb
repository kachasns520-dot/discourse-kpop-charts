# frozen_string_literal: true

module DiscourseKpopCharts
  class IchartImporter
    ENDPOINT = "https://api.instiz.net/v2/ichart/score/real"
    REFERER = "https://ichart.kr/"
    SOURCE_KEY = "ichart.live"

    def self.sync!
      new.sync!
    end

    def sync!
      payload = fetch_payload
      if payload.nil?
        return { sources: 0, rows: 0, skipped: 0, errors: ["iChart returned no rows"] }
      end

      Importer.new.import(payload)
    end

    def fetch_payload
      uri = URI(ENDPOINT)
      http = FinalDestination::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 10
      http.read_timeout = 20

      request = Net::HTTP::Get.new(uri)
      request["Accept"] = "application/json"
      request["Referer"] = REFERER
      request["User-Agent"] = "DiscourseKpopCharts/0.2"

      response = http.request(request)
      raise "iChart HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      body = response.body.to_s.force_encoding(Encoding::UTF_8)
      rows = Array(JSON.parse(body)).filter_map { |row| normalize_row(row) }
      return nil if rows.empty?

      captured_at = rows.first.delete("reference_time") || Time.zone.now

      {
        "sources" => [
          {
            "key" => SOURCE_KEY,
            "kind" => "track",
            "label" => "iChart 实时",
            "cadence" => "hourly",
            "captured_at" => captured_at.iso8601,
            "rows" => rows,
          },
        ],
      }
    end

    private

    def normalize_row(row)
      song = row["song"] || {}
      artists = Array(song["artists"]).filter_map { |artist| artist["name"].presence }
      title = song["name"].to_s.strip
      return nil if title.blank? || artists.empty?

      reference_time = row["referenceTime"].to_i

      {
        "rank" => row["rank"].to_i,
        "title" => title,
        "artist" => artists.join(", "),
        "album" => song.dig("album", "name"),
        "album_release_date" => song.dig("album", "releaseDate"),
        "create_album" => true,
        "score" => row["score"],
        "change" => row["rankChange"],
        "pak_count" => song["pakCount"].to_i,
        "ak_count" => song["akCount"].to_i,
        "url" => "https://ichart.kr/song/#{song["id"]}",
        "reference_time" => (reference_time.positive? ? Time.zone.at(reference_time) : nil),
      }
    end
  end
end

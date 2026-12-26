# frozen_string_literal: true

module DiscourseKpopCharts
  class HanteoSync
    PAGE_BASE = "https://hanteochart.com/ko/charts/album"
    SALES_URL =
      "https://hanteochart.com/api/chart-sales?type=album&term=%s&genre=basic"
    TERMS = {
      "real" => {
        source_key: "hanteo.real.album",
        label: "Hanteo real-time album chart",
        cadence: "hourly",
      },
      "daily" => {
        source_key: "hanteo.daily.album",
        label: "Hanteo daily album chart",
        cadence: "daily",
      },
      "weekly" => {
        source_key: "hanteo.weekly.album",
        label: "Hanteo weekly album chart",
        cadence: "weekly",
      },
      "monthly" => {
        source_key: "hanteo.monthly.album",
        label: "Hanteo monthly album chart",
        cadence: "monthly",
      },
    }.freeze

    def self.sync!(terms: TERMS.keys)
      new.sync!(terms: terms)
    end

    def sync!(terms: TERMS.keys)
      selected_terms = Array(terms).map(&:to_s) & TERMS.keys
      if selected_terms.empty?
        return { sources: 0, rows: 0, skipped: 0, errors: ["No Hanteo terms selected"] }
      end

      source_payloads = []
      errors = []

      TERMS.slice(*selected_terms).each do |term, meta|
        page_url = "#{PAGE_BASE}/#{term}"
        html = fetch(page_url)
        sales = JSON.parse(fetch(format(SALES_URL, term))).fetch("sales", [])
        sales_by_target = sales.index_by { |row| row["targetIdx"].to_s }
        rows = parse_rows(html).filter_map do |row|
          sales_row = sales_by_target[row[:target_idx]]
          next if sales_row.nil?

          {
            "rank" => row[:rank],
            "title" => row[:name],
            "artist" => row[:artist],
            "album" => row[:name],
            "hanteo_artist_id" => row[:artist_idx],
            "hanteo_album_id" => row[:target_idx],
            "album_release_date" => row[:release_date],
            "create_album" => true,
            "score" => row[:index],
            "sales_volume" => sales_row["salesVolume"].to_i,
            "change" => row[:change],
            "url" => page_url,
          }
        end

        if rows.empty?
          errors << "#{meta[:source_key]} returned no matched rows"
          next
        end

        source_payloads << {
          "key" => meta[:source_key],
          "kind" => "album",
          "label" => meta[:label],
          "cadence" => meta[:cadence],
          "captured_at" => period_start(meta[:cadence]).iso8601,
          "rows" => rows,
        }
      end

      return { sources: 0, rows: 0, skipped: 0, errors: errors } if source_payloads.empty?

      result = Importer.new.import("sources" => source_payloads)
      {
        sources: result[:sources],
        rows: result[:rows],
        skipped: result[:skipped],
        errors: errors + result[:errors],
      }
    rescue => e
      Rails.logger.warn("[kpop-charts] Hanteo sync failed: #{e.message}")
      {
        sources: 0,
        rows: 0,
        skipped: 0,
        errors: errors + [e.message],
      }
    end

    private

    def fetch(url)
      uri = URI(url)
      http = HttpClient.build(uri, read_timeout: 20)

      request = Net::HTTP::Get.new(uri)
      request["Accept"] = "application/json,text/html"
      request["Referer"] = "https://hanteochart.com/"
      request["User-Agent"] = "DiscourseKpopCharts/1.0.0"

      response = http.request(request)
      raise "Hanteo HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      HttpClient.body(response)
    end

    def period_start(cadence)
      now = Time.zone.now
      case cadence
      when "hourly"
        now.beginning_of_hour
      when "daily"
        now.beginning_of_day
      when "weekly"
        now.beginning_of_week
      when "monthly"
        now.beginning_of_month
      else
        now.beginning_of_day
      end
    end

    def parse_rows(html)
      unescaped = html.gsub('\\"', '"')
      unescaped
        .scan(
          /"rank":(\d+),"rankDiff":(-?\d+),"targetIdx":"(\d+)","targetImg":"[^"]*","targetName":"([^"]*)","value":([\d.]+).*?"artistIdx":(\d+),"artistName":"([^"]*)".*?"saleDate":(\d+)/m,
        )
        .filter_map do |rank, change, target_idx, name, index, artist_idx, artist, sale_date|
          next if artist.blank?

          {
            rank: rank.to_i,
            change: change.to_i,
            target_idx: target_idx,
            name: name,
            index: index.to_f,
            artist: artist,
            artist_idx: artist_idx,
            release_date: Time.zone.at(sale_date.to_i / 1000).to_date.iso8601,
          }
        end
    end
  end
end

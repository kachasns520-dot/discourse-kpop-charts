# frozen_string_literal: true

module DiscourseKpopCharts
  class FanPayloadBuilder
    DEFAULT_SECTIONS = %w[ichart sales stage].freeze

    def initialize(artist_keys: [], album_key: nil, sections: nil, max_platforms: 12)
      @artist_keys = Array(artist_keys).map(&:to_s).reject(&:blank?).uniq
      @album_key = album_key.to_s.presence
      @sections = Array(sections).map(&:to_s).select { |s| DEFAULT_SECTIONS.include?(s) }
      @sections = DEFAULT_SECTIONS if @sections.empty?
      @max_platforms = max_platforms.to_i.clamp(1, 30)

      if @album_key.present?
        album = KpopAlbum.find_by(key: @album_key)
        if album.present? && @artist_keys.empty?
          @artist_keys = [album.artist_key]
        end
        @album = album
      end
    end

    def build
      return empty_payload if @artist_keys.empty? && @album_key.blank?

      dataset = DatasetCache.fetch
      rows = dataset["rows"] || []
      artists = KpopArtist.where(key: @artist_keys).index_by(&:key)

      @fallback_to_artist = false
      track_rows = rows.select do |row|
        row["source_kind"] == "track" && @artist_keys.include?(row["artist_key"])
      end
      if @album_key.present?
        album_track_rows = track_rows.select { |row| row["album_key"] == @album_key }
        if album_track_rows.any?
          track_rows = album_track_rows
        elsif track_rows.any?
          @fallback_to_artist = true
        end
      end

      album_rows =
        if @album_key.present?
          rows.select { |row| row["source_kind"] == "album" && row["album_key"] == @album_key }
        else
          []
        end

      ichart = @sections.include?("ichart") ? build_ichart(track_rows) : nil
      sales = @sections.include?("sales") ? build_sales(album_rows) : nil
      stage = @sections.include?("stage") ? build_stage : nil
      platforms = build_platforms(track_rows)

      updated_at = (track_rows + album_rows).map { |row| row["captured_at"] }.compact.max

      {
        "schema" => "kpop.chart.inline/1",
        "version" => dataset["version"],
        "context" => {
          "kind" => @album.present? ? "album" : (@artist_keys.any? ? "artist" : "none"),
          "album_key" => @album_key,
          "artist_keys" => @artist_keys,
          "fallback" => @fallback_to_artist ? "artist" : nil,
        },
        "album" => @album && {
          "key" => @album.key,
          "title" => @album.title,
          "artist_key" => @album.artist_key,
          "artist_name" => artists[@album.artist_key]&.display_name || @album.artist_key,
          "release_date" => @album.release_date&.iso8601,
          "type" => @album.album_type,
        },
        "artist_names" => @artist_keys.map { |key| artists[key]&.display_name || key },
        "ichart" => ichart,
        "sales" => sales,
        "stage" => stage,
        "platforms" => platforms,
        "updated_at" => updated_at,
        "empty" => ichart.nil? && sales.nil? && stage.nil? && platforms.empty?,
      }
    end

    private

    def build_ichart(track_rows)
      return nil if track_rows.empty?

      candidates = track_rows.select { |row| row["source_key"].to_s.start_with?("ichart.") }
      return nil if candidates.empty?

      best = candidates.min_by { |row| row["rank"].to_i }
      return nil if best.nil?

      source_count = candidates.map { |row| row["source_key"] }.reject(&:blank?).uniq.size
      capture_days = candidates.map { |row| row["captured_at"].to_s[0, 10] }.reject(&:blank?).uniq.size

      {
        "rank" => best["rank"],
        "peak" => best["peak"].presence || best["rank"],
        "title" => best["title"],
        "artist" => best["artist_raw"],
        "score" => best["score"],
        "pak_count" => best["pak_count"].to_i,
        "ak_count" => best["ak_count"].to_i,
        "source" =>
          SourceLabel.for(best["source_key"], fallback: best["source_label"].presence || "iChart"),
        "source_key" => best["source_key"],
        "song_id" => best["url"].to_s[/\/song\/(\d+)/, 1],
        "platform_count" => source_count,
        "days" => [capture_days, 1].max,
        "captured_at" => best["captured_at"],
      }
    end

    def build_sales(album_rows)
      return nil if album_rows.empty?

      rows = album_rows.group_by { |row| row["source_key"] }.map do |_source, items|
        best = items.min_by { |row| row["rank"].to_i }
        {
          "source" => best["source_key"],
          "label" => SourceLabel.for(best["source_key"], fallback: best["source_label"]),
          "rank" => best["rank"],
          "score" => best["score"],
          "sales_volume" => best["sales_volume"].to_i,
          "title" => best["title"],
          "captured_at" => best["captured_at"],
        }
      end.sort_by { |row| row["rank"].to_i }

      { "rows" => rows }
    end

    def build_stage
      scope = KpopStageRecord.for_artist(@artist_keys)
      records =
        if @album_key.present?
          album_records = scope.where(album_key: @album_key).order(performed_on: :desc, id: :desc).to_a
          if album_records.any?
            album_records
          else
            artist_records = scope.order(performed_on: :desc, id: :desc).to_a
            @fallback_to_artist = true if artist_records.any?
            artist_records
          end
        else
          scope.order(performed_on: :desc, id: :desc).to_a
        end
      return nil if records.empty?

      {
        "count" => records.size,
        "wins" => records.count { |record| record.result == "win" },
        "shows" => records.map do |record|
          {
            "show" => record.show_name,
            "date" => record.performed_on.iso8601,
            "result" => record.result,
            "note" =>
              I18n.t(
                "kpop_charts.stage.results.#{record.result}",
                default: record.note,
              ),
            "url" => SourceLabel.safe_href(record.source_url),
          }
        end,
      }
    end

    def build_platforms(track_rows)
      platform_rows = track_rows.reject { |row| row["source_key"].to_s.start_with?("ichart.") }
      platform_rows.group_by { |row| row["source_key"] }.map do |_source, items|
        best = items.min_by { |row| row["rank"].to_i }
        {
          "source" => best["source_key"],
          "label" => SourceLabel.for(best["source_key"], fallback: best["source_label"]),
          "cadence" => best["cadence"],
          "rank" => best["rank"],
          "peak" => best["peak"],
          "title" => best["title"],
          "change" => best["change"],
          "captured_at" => best["captured_at"],
        }
      end.sort_by { |row| row["rank"].to_i }.first(@max_platforms)
    end

    def empty_payload
      {
        "schema" => "kpop.chart.inline/1",
        "context" => { "kind" => "none", "artist_keys" => [], "album_key" => nil },
        "album" => nil,
        "artist_names" => [],
        "ichart" => nil,
        "sales" => nil,
        "stage" => nil,
        "platforms" => [],
        "updated_at" => nil,
        "empty" => true,
      }
    end
  end
end



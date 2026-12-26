# frozen_string_literal: true

module DiscourseKpopCharts
  class PayloadBuilder
    def initialize(topic, max_rows: nil)
      @topic = topic
      @max_rows = (max_rows || SiteSetting.kpop_charts_max_rows || 5).to_i.clamp(3, 10)
      @max_payload_rows = 50
    end

    def build
      entities = KpopTopicEntity.where(topic_id: @topic.id).to_a
      artist_keys = entities.select { |entity| entity.entity_type == "artist" }.map(&:entity_key).uniq
      album_key = entities.find { |entity| entity.entity_type == "album" }&.entity_key
      return empty_payload if artist_keys.empty? && album_key.blank?

      dataset = DatasetCache.fetch
      rows = dataset["rows"] || []
      album = album_key.present? ? KpopAlbum.find_by(key: album_key) : nil
      artists = KpopArtist.where(key: artist_keys).index_by(&:key)

      album_charts =
        if album_key.present?
          group_rows(rows.select { |row| row["source_kind"] == "album" && row["album_key"] == album_key })
        else
          []
        end
      track_charts =
        if album_key.present?
          group_rows(rows.select { |row| row["source_kind"] == "track" && row["album_key"] == album_key })
        else
          []
        end
      artist_other =
        group_rows(
          rows.select do |row|
            row["source_kind"] == "track" &&
              artist_keys.include?(row["artist_key"]) &&
              (album_key.blank? || row["album_key"] != album_key)
          end,
        )

      updated_at =
        (album_charts + track_charts + artist_other)
          .flat_map { |group| group["rows"] }
          .map { |row| row["captured_at"] }
          .compact
          .max

      {
        "schema" => "kpop.chart.payload/1",
        "version" => dataset["version"],
        "generated_at" => Time.zone.now.iso8601,
        "context" => {
          "kind" => album.present? ? "album" : "artist",
          "album_key" => album_key,
          "artist_keys" => artist_keys,
          "confidence" => entities.map(&:confidence).max,
          "source" => entities.map(&:source).uniq.join(","),
        },
        "album" => album && {
          "key" => album.key,
          "title" => album.title,
          "artist_key" => album.artist_key,
          "artist_name" => artists[album.artist_key]&.display_name || album.artist_key,
          "release_date" => album.release_date&.iso8601,
          "type" => album.album_type,
          "album_charts" => album_charts,
          "track_charts" => track_charts,
        },
        "artists" => artist_keys.map do |key|
          { "key" => key, "name" => artists[key]&.display_name || key, "tag" => artists[key]&.tag_name }
        end,
        "artist_other" => artist_other,
        "updated_at" => updated_at,
        "empty" => album_charts.empty? && track_charts.empty? && artist_other.empty?,
      }
    end

    private

    def empty_payload
      {
        "schema" => "kpop.chart.payload/1",
        "context" => { "kind" => "none" },
        "album" => nil,
        "artists" => [],
        "artist_other" => [],
        "empty" => true,
      }
    end

    def group_rows(rows)
      rows
        .group_by { |row| row["source_key"] }
        .map do |_source_key, items|
          items = items.sort_by { |row| row["rank"] }
          first = items.first
          {
            "source" => first["source_key"],
            "label" =>
              SourceLabel.for(first["source_key"], fallback: first["source_label"]),
            "cadence" => first["cadence"],
            "captured_at" => first["captured_at"],
            "total_count" => items.size,
            "more" => items.size > @max_rows,
            "rows" => items.first(@max_payload_rows).map { |row| row_payload(row) },
          }
        end
        .sort_by { |group| [group["label"].to_s, group["captured_at"].to_s] }
    end

    def row_payload(row)
      {
        "rank" => row["rank"],
        "change" => row["change"],
        "peak" => row["peak"],
        "title" => row["title"],
        "artist" => row["artist_raw"],
        "is_new" => row["is_new"],
        "url" => SourceLabel.safe_href(row["url"]),
        "captured_at" => row["captured_at"],
      }
    end
  end
end


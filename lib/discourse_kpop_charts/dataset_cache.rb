# frozen_string_literal: true

module DiscourseKpopCharts
  class DatasetCache
    CACHE_KEY = "kpop_charts:dataset"
    VERSION_KEY = "kpop_charts:version"

    def self.bump!
      Discourse.cache.delete(VERSION_KEY)
      Discourse.cache.delete(CACHE_KEY)
    end

    def self.version
      Discourse.cache.fetch(VERSION_KEY, expires_in: 1.minute) do
        KpopChartSnapshot.maximum(:updated_at).to_i
      end
    end

    def self.fetch
      Discourse.cache.fetch("#{CACHE_KEY}:#{version}", expires_in: 5.minutes) { new.build }
    end

    def build
      sources = KpopChartSource.where(enabled: true).index_by(&:id)
      rows =
        KpopChartSnapshot
          .latest
          .order(:source_id, :rank)
          .filter_map do |snapshot|
            source = sources[snapshot.source_id]
            next if source.nil?

            {
              "source_key" => source.key,
              "source_label" => source.label,
              "source_kind" => source.kind,
              "cadence" => source.cadence,
              "captured_at" => snapshot.captured_at.iso8601,
              "rank" => snapshot.rank,
              "title" => snapshot.title,
              "artist_raw" => snapshot.artist_raw,
              "album_raw" => snapshot.album_raw,
              "artist_key" => snapshot.artist_key,
              "album_key" => snapshot.album_key,
              "song_key" => snapshot.song_key,
              "change" => snapshot.change,
              "is_new" => snapshot.is_new,
              "peak" => snapshot.peak,
              "score" => snapshot.score,
              "sales_volume" => snapshot.sales_volume,
              "pak_count" => snapshot.pak_count,
              "ak_count" => snapshot.ak_count,
              "url" => snapshot.source_url,
            }
          end

      { "rows" => rows, "version" => self.class.version }
    end
  end
end

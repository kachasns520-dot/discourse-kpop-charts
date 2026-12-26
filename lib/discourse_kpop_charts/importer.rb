# frozen_string_literal: true

module DiscourseKpopCharts
  class Importer
    def self.import_file(path)
      new.import(JSON.parse(File.read(path)))
    end

    def import(payload)
      summary = { sources: 0, rows: 0, skipped: 0, errors: [] }
      Array(payload["sources"]).each do |source_payload|
        import_source(source_payload, summary)
      end
      DatasetCache.bump!
      summary
    end

    private

    def import_source(source_payload, summary)
      key = source_payload["key"].to_s
      return if key.blank?

      captured_at = parse_time(source_payload["captured_at"]) || Time.zone.now
      rows = Array(source_payload["rows"])
      source = KpopChartSource.find_or_initialize_by(key: key)
      source.assign_attributes(
        kind: source_payload["kind"].presence || "track",
        label: source_payload["label"].presence || key,
        cadence: source_payload["cadence"].presence || "daily",
        enabled: true,
      )
      source.save!
      summary[:sources] += 1
      return if rows.empty?

      raw_rows =
        rows.select do |row|
          row["rank"].to_i.positive? && row["title"].to_s.strip.present? &&
            row["artist"].to_s.strip.present?
        end
      summary[:skipped] += rows.size - raw_rows.size

      if raw_rows.empty?
        message = "source returned no valid rows"
        source.update_columns(last_error: message)
        summary[:errors] << { source: key, error: message }
        return
      end

      ranks = raw_rows.map { |row| row["rank"].to_i }
      if ranks.uniq.size != ranks.size
        message = "source returned duplicate ranks"
        source.update_columns(last_error: message)
        summary[:errors] << { source: key, error: message }
        return
      end

      matcher = AliasMatcher.new
      album_matcher = AlbumMatcher.new

      KpopChartSource.transaction do
        previous_by_song =
          source
            .snapshots
            .where("captured_at < ?", captured_at)
            .order(:captured_at)
            .to_a
            .group_by(&:song_key)
            .transform_values(&:last)
        peaks = source.snapshots.where.not(captured_at: captured_at).group(:song_key).minimum(:rank)

        source.snapshots.update_all(latest: false)

        raw_rows.each do |row|
          rank = row["rank"].to_i
          title = row["title"].to_s.strip
          artist_raw = row["artist"].to_s.strip

          artist = matcher.match_one(artist_raw)
          artist_key = artist&.key
          album = album_matcher.match(artist_key, row["album"])
          if album.nil? && row["create_album"] && artist_key.present? && row["album"].present?
            album = album_matcher.find_or_create_from_topic!(
              artist_key: artist_key,
              title: row["album"],
              release_date: parse_date(row["album_release_date"]),
            )
          end
          if album.nil? && row["album"].blank? && row["album_source_id"].blank? && artist_key.present?
            album = album_matcher.match_by_track(artist_key, title)
          end
          if album.present? && row["hanteo_album_id"].present?
            album.update_columns(
              hanteo_artist_id: row["hanteo_artist_id"],
              hanteo_album_id: row["hanteo_album_id"],
            )
          end
          song_key = [artist_key, Normalizer.song_title(title)].compact.join(":")
          previous = previous_by_song[song_key]
          change = previous ? previous.rank - rank : 0
          is_new = previous.nil?
          peak = [peaks[song_key], rank].compact.min

          snapshot =
            source.snapshots.find_or_initialize_by(captured_at: captured_at, rank: rank)
          snapshot.assign_attributes(
            title: title,
            artist_raw: Normalizer.display_artist(artist_raw),
            album_raw: row["album"].presence,
            artist_key: artist_key,
            album_key: album&.key,
            song_key: song_key.presence,
            change: change,
            is_new: is_new,
            peak: peak,
            score: row["score"],
            sales_volume: row["sales_volume"].to_i,
            pak_count: row["pak_count"].to_i,
            ak_count: row["ak_count"].to_i,
            source_url: safe_url(row["url"]),
            latest: true,
            match_status: album.present? ? "auto" : "unmatched",
            match_confidence: album.present? ? 1.0 : nil,
          )
          snapshot.save!
          summary[:rows] += 1
        end

        source.update!(
          last_captured_at: captured_at,
          last_success_at: Time.zone.now,
          last_error: nil,
          row_count: rows.size,
        )
      end
    rescue => e
      source&.update_columns(last_error: e.message.to_s[0, 1000])
      summary[:errors] << { source: key, error: e.message }
      Rails.logger.warn("[kpop-charts] import #{key} failed: #{e.message}")
    end

    def safe_url(value)
      return nil if value.blank?

      uri = URI.parse(value.to_s)
      return value.to_s if %w[http https].include?(uri.scheme) && uri.host.present?

      nil
    rescue URI::InvalidURIError
      nil
    end

    def parse_time(value)
      return nil if value.blank?
      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end

    def parse_date(value)
      return nil if value.blank?

      Date.strptime(value.to_s, "%Y%m%d")
    rescue ArgumentError
      begin
        Date.parse(value.to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end


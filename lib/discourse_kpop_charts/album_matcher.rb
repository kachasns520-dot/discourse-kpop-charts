# frozen_string_literal: true

module DiscourseKpopCharts
  class AlbumMatcher
    def match(artist_key, raw_album)
      return nil if artist_key.blank? || raw_album.blank?

      normalized = Normalizer.album_title(raw_album)
      return nil if normalized.blank?

      album =
        KpopAlbum.where(artist_key: artist_key, normalized_title: normalized).first
      return album if album

      album =
        KpopAlbumAlias
          .joins(:album)
          .where(kpop_albums: { artist_key: artist_key })
          .where(normalized: normalized)
          .first
          &.album
      return album if album

      prefix_match(artist_key, normalized)
    end

    def match_by_track(artist_key, raw_title)
      return nil if artist_key.blank? || raw_title.blank?

      normalized = Normalizer.song_title(raw_title)
      return nil if normalized.blank?

      albums =
        KpopAlbumTrack
          .joins(:album)
          .where(kpop_albums: { artist_key: artist_key })
          .where(normalized_title: normalized)
          .limit(2)
          .map(&:album)
          .uniq

      albums.one? ? albums.first : nil
    end

    def find_or_create_from_topic!(artist_key:, title:, release_date: nil, album_type: "unknown")
      return nil if artist_key.blank? || title.blank?

      existing = match(artist_key, title)
      return existing if existing

      normalized = Normalizer.album_title(title)
      return nil if normalized.blank?

      year = release_date&.year
      base_key = [artist_key, Normalizer.slug(title), year || "unknown"].join("--")
      key = base_key
      suffix = 2
      while KpopAlbum.exists?(key: key)
        key = "#{base_key}-#{suffix}"
        suffix += 1
      end

      album = KpopAlbum.create!(
        key: key,
        artist_key: artist_key,
        title: title,
        normalized_title: normalized,
        release_date: release_date,
        album_type: album_type.presence || "unknown",
      )

      [title, normalized].uniq.each do |value|
        next if value.blank?

        KpopAlbumAlias.find_or_create_by!(album: album, normalized: Normalizer.album_title(value)) do |record|
          record.alias_text = value
        end
      end

      album
    end

    private

    def prefix_match(artist_key, normalized)
      return nil if normalized.length < 5

      KpopAlbum
        .where(artist_key: artist_key)
        .where("? LIKE normalized_title || ' %'", normalized)
        .order(Arel.sql("LENGTH(normalized_title) DESC"))
        .first
    end
  end
end

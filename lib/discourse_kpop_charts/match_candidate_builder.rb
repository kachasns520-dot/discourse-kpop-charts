# frozen_string_literal: true

require "digest"

module DiscourseKpopCharts
  class MatchCandidateBuilder
    MAX_CANDIDATES = 5

    def self.identity_key(snapshot)
      Digest::SHA1.hexdigest(
        [
          snapshot.source&.key,
          snapshot.artist_key,
          Normalizer.song_title(snapshot.title),
          Normalizer.album_title(snapshot.album_raw.presence || snapshot.title),
        ].join("\u0000"),
      )
    end

    def initialize(snapshot, category_id: nil)
      @snapshot = snapshot
      @category_id = category_id.to_i if category_id.present?
    end

    def candidates
      return [] if @snapshot.artist_key.blank?

      albums = candidate_albums
      albums
        .map { |album| candidate_payload(album) }
        .compact
        .sort_by { |candidate| -candidate[:score] }
        .first(MAX_CANDIDATES)
    end

    private

    def candidate_albums
      albums = KpopAlbum.where(artist_key: @snapshot.artist_key).to_a
      return albums if albums.empty?

      by_title = albums.select { |album| title_score(album) >= 0.35 }
      return filter_by_category(by_title) if by_title.any?

      track_albums =
        KpopAlbumTrack
          .where(normalized_title: Normalizer.song_title(@snapshot.title))
          .includes(:album)
          .map(&:album)
          .select { |album| album&.artist_key == @snapshot.artist_key }
      filter_by_category(track_albums.uniq)
    end

    def filter_by_category(albums)
      return albums if @category_id.blank?

      allowed = category_album_keys
      return albums if allowed.empty?

      albums.select { |album| allowed.include?(album.key) }
    end

    def category_album_keys
      @category_album_keys ||=
        KpopTopicEntity
          .joins("INNER JOIN topics ON topics.id = kpop_topic_entities.topic_id")
          .where(entity_type: "album", topics: { category_id: @category_id })
          .pluck(:entity_key)
          .to_set
    end

    def candidate_payload(album)
      score = title_score(album)
      return nil if score < 0.35

      {
        key: album.key,
        title: album.title,
        release_date: album.release_date&.iso8601,
        score: score.round(3),
      }
    end

    def title_score(album)
      raw = Normalizer.album_title(@snapshot.album_raw.presence || @snapshot.title)
      target = Normalizer.album_title(album.title)
      return 0.0 if raw.blank? || target.blank?
      return 1.0 if raw == target
      return 0.85 if raw.include?(target) || target.include?(raw)

      raw_tokens = raw.split
      target_tokens = target.split
      common = (raw_tokens & target_tokens).size
      total = (raw_tokens | target_tokens).size
      total.zero? ? 0.0 : (common.to_f / total)
    end
  end
end

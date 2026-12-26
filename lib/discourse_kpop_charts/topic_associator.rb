# frozen_string_literal: true

module DiscourseKpopCharts
  class TopicAssociator
    def self.backfill_album_topics!
      category = Category.find_by(id: SiteSetting.kpop_charts_match_category_id.to_i)
      return 0 if category.nil?

      count = 0
      category.topics.find_each do |topic|
        next if topic.first_post.blank?

        new(topic).associate!
        count += 1
      rescue => e
        Rails.logger.warn("[kpop-charts] backfill topic #{topic&.id} failed: #{e.message}")
      end
      count
    end

    def initialize(topic)
      @topic = topic
    end

    def associate!
      return if @topic.blank? || @topic.first_post.blank?
      return if KpopTopicEntity.where(topic_id: @topic.id, locked: true).exists?

      matcher = TopicMatcher.new(title: @topic.title, raw: @topic.first_post.raw, tags: @topic.tags)
      artist_keys, artist_confidence, artist_source = matcher.artist_match
      artist_keys = Array(artist_keys).map(&:to_s).reject(&:blank?).uniq
      return if artist_keys.empty?

      if artist_keys.size > 1
        Rails.logger.warn(
          "[kpop-charts] topic #{@topic.id} ambiguous artist match #{artist_keys.inspect}; skipped",
        )
        return nil
      end

      artist_key = artist_keys.first
      album_title, album_date, album_type_hint = matcher.album_data
      album = nil
      if album_title.present?
        album_matcher = AlbumMatcher.new
        album_candidates = album_matcher.match_all(artist_key, album_title)
        if album_candidates.size > 1
          Rails.logger.warn(
            "[kpop-charts] topic #{@topic.id} ambiguous album match #{album_candidates.map(&:key).inspect}; skipped",
          )
          return nil
        end
        album =
          album_candidates.first ||
            album_matcher.find_or_create_from_topic!(
              artist_key: artist_key,
              title: album_title,
              release_date: album_date,
              album_type: album_type_hint,
            )
      end

      confidence = [artist_confidence, album.present? ? 0.95 : artist_confidence].max

      KpopTopicEntity.transaction do
        KpopTopicEntity.where(topic_id: @topic.id, locked: false).delete_all
        artist_keys.each do |key|
          KpopTopicEntity.create!(
            topic_id: @topic.id,
            entity_type: "artist",
            entity_key: key,
            confidence: artist_confidence,
            source: artist_source,
          )
        end
        if album.present?
          KpopTopicEntity.create!(
            topic_id: @topic.id,
            entity_type: "album",
            entity_key: album.key,
            confidence: 0.95,
            source: "structured",
          )
          sync_tracks!(album, matcher)
        end
      end

      @topic.custom_fields["kpop_artist_keys"] = artist_keys
      @topic.custom_fields["kpop_album_key"] = album&.key
      @topic.custom_fields["kpop_match_source"] = album.present? ? "structured" : artist_source
      @topic.custom_fields["kpop_match_confidence"] = confidence.to_s
      @topic.save_custom_fields(true)

      { artist_keys: artist_keys, album_key: album&.key, confidence: confidence }
    rescue => e
      Rails.logger.warn("[kpop-charts] associate topic #{@topic&.id} failed: #{e.message}")
      nil
    end

    private

    def sync_tracks!(album, matcher)
      tracks = matcher.tracks
      return if tracks.empty?

      lead_normalized = matcher.lead_normalized
      tracks.each do |track|
        normalized = Normalizer.song_title(track[:title])
        next if normalized.blank?

        record = album.tracks.find_or_initialize_by(normalized_title: normalized)
        record.title = track[:title]
        record.track_number = track[:number]
        record.title_track = lead_normalized.present? && normalized == lead_normalized
        record.save!
      end
    end
  end
end

# frozen_string_literal: true

module DiscourseKpopCharts
  class PreviewController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    before_action :ensure_enabled
    before_action :ensure_logged_in, only: %i[match search]

    def match
      topic = find_topic
      if topic.present?
        entities = KpopTopicEntity.where(topic_id: topic.id).to_a
        if entities.any? { |entity| entity.locked }
          render json: locked_payload(entities)
          return
        end
      end

      matcher = TopicMatcher.new(
        title: params[:title].to_s[0, 300],
        raw: params[:raw].to_s[0, 20_000],
        tags: parse_tags(params[:tags]),
      )

      artist_keys, confidence, source = matcher.artist_match
      artists = KpopArtist.where(key: artist_keys).includes(:aliases).to_a
      artists_by_key = artists.index_by(&:key)
      album_title, release_date, album_type = matcher.album_data
      album = nil
      if artist_keys.any? && album_title.present?
        album = AlbumMatcher.new.match(artist_keys.first, album_title)
      end

      render json: {
        locked: false,
        artists: artists.map { |artist| artist_payload(artist) },
        album: album && album_payload(album, artists_by_key),
        album_title: album_title,
        release_date: release_date&.iso8601,
        album_type: album_type,
        confidence: confidence,
        source: source,
      }
    end

    def search
      query = params[:q].to_s.strip[0, 100]
      type = params[:type].to_s
      if query.blank?
        render json: { artists: [], albums: [] }
        return
      end

      normalized = Normalizer.key(query)
      like = "%#{ActiveRecord::Base.sanitize_sql_like(normalized)}%"
      display_like = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"

      artists =
        if type == "album"
          []
        else
          artist_ids = KpopArtistAlias.where("normalized LIKE ?", like).distinct.pluck(:artist_id)
          ids = KpopArtist.where("display_name ILIKE ?", display_like).pluck(:id)
          KpopArtist
            .where(id: (artist_ids + ids).uniq)
            .includes(:aliases)
            .order(:display_name)
            .limit(20)
            .map { |artist| artist_payload(artist) }
        end

      albums =
        if type == "artist"
          []
        else
          album_ids = KpopAlbumAlias.where("normalized LIKE ?", like).distinct.pluck(:album_id)
          ids = KpopAlbum.where("title ILIKE ?", display_like).pluck(:id)
          album_records =
            KpopAlbum
              .where(id: (album_ids + ids).uniq)
              .includes(:aliases)
              .order(:release_date)
              .limit(20)
              .to_a
          album_artists =
            KpopArtist.where(key: album_records.map(&:artist_key).uniq).index_by(&:key)
          album_records.map { |album| album_payload(album, album_artists) }
        end

      render json: { artists: artists, albums: albums }
    end

    private

    def ensure_enabled
      raise Discourse::NotFound unless SiteSetting.kpop_charts_enabled
    end

    def find_topic
      return nil if params[:topic_id].blank?

      topic = Topic.find_by(id: params[:topic_id].to_i)
      return nil if topic.nil? || !Guardian.new(current_user).can_see?(topic)

      topic
    end

    def parse_tags(value)
      Array(value)
        .flat_map { |tag| tag.to_s.split(",") }
        .map(&:strip)
        .reject(&:blank?)
        .first(10)
    end

    def locked_payload(entities)
      artist_keys = entities.select { |entity| entity.entity_type == "artist" }.map(&:entity_key)
      album_key = entities.find { |entity| entity.entity_type == "album" }&.entity_key
      album = album_key.present? ? KpopAlbum.find_by(key: album_key) : nil
      artists = KpopArtist.where(key: artist_keys).includes(:aliases).to_a
      artists_by_key = artists.index_by(&:key)

      {
        locked: true,
        artists: artists.map { |artist| artist_payload(artist) },
        album: album && album_payload(album, artists_by_key),
        album_title: album&.title,
        release_date: album&.release_date&.iso8601,
        album_type: album&.album_type,
        confidence: entities.map(&:confidence).max,
        source: entities.map(&:source).uniq.join(","),
      }
    end

    def artist_payload(artist)
      {
        key: artist.key,
        name: artist.display_name,
        tag: artist.tag_name,
        aliases: artist.aliases.sort_by(&:id).first(8).map(&:alias_text),
      }
    end

    def album_payload(album, artists_by_key = nil)
      artist = artists_by_key && artists_by_key[album.artist_key]
      artist ||= KpopArtist.find_by(key: album.artist_key)
      {
        key: album.key,
        title: album.title,
        artist_key: album.artist_key,
        artist_name: artist&.display_name || album.artist_key,
        release_date: album.release_date&.iso8601,
        type: album.album_type,
        aliases: album.aliases.sort_by(&:id).first(8).map(&:alias_text),
      }
    end
  end
end


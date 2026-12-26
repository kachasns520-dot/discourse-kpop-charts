# frozen_string_literal: true

module DiscourseKpopCharts
  class EmbedsController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    skip_before_action :check_xhr, only: :show
    before_action :ensure_enabled

    def show
      RateLimiter.new(nil, "kpop-charts-embed-#{request.ip}", 600, 1.minute).performed!
      artist_keys = params[:artist].to_s.split(",").map(&:strip).reject(&:blank?).first(5)
      album_key = params[:album].to_s.strip.presence

      topic = nil
      if params[:topic_id].present?
        topic = Topic.find_by(id: params[:topic_id].to_i)
        raise Discourse::NotFound if topic.nil? || !Guardian.new(current_user).can_see?(topic)
      end
      if topic.present? && artist_keys.empty? && album_key.blank?
        entities = KpopTopicEntity.where(topic_id: topic.id).to_a
        artist_keys = entities.select { |entity| entity.entity_type == "artist" }.map(&:entity_key)
        album_key = entities.find { |entity| entity.entity_type == "album" }&.entity_key
      end

      artist_keys = KpopArtist.where(key: artist_keys).pluck(:key) if artist_keys.any?
      album_key = nil if album_key.present? && !KpopAlbum.exists?(key: album_key)

      sections = params[:sections].to_s.split(",").map(&:strip).select do |section|
        FanPayloadBuilder::DEFAULT_SECTIONS.include?(section)
      end
      sections = FanPayloadBuilder::DEFAULT_SECTIONS if sections.empty?

      render json: FanPayloadBuilder.new(
        artist_keys: artist_keys,
        album_key: album_key,
        sections: sections,
      ).build
    end

    private

    def ensure_enabled
      raise Discourse::NotFound unless SiteSetting.kpop_charts_enabled
    end
  end
end

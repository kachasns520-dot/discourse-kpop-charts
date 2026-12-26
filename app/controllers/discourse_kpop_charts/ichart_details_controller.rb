# frozen_string_literal: true

module DiscourseKpopCharts
  class IchartDetailsController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    skip_before_action :check_xhr, only: :show
    before_action :ensure_enabled

    def show
      RateLimiter.new(nil, "kpop-charts-ichart-detail-#{request.ip}", 300, 1.minute).performed!
      song_id = params[:song_id].to_s
      raise Discourse::NotFound unless song_id.match?(/\A\d+\z/)

      detail =
        Discourse.cache.fetch("kpop_charts:ichart_detail:#{song_id}", expires_in: 10.minutes) do
          IchartDetail.fetch(song_id)
        end

      render json: detail || { song_id: song_id, rows: [] }
    rescue Discourse::NotFound
      raise
    rescue => e
      Rails.logger.warn("[kpop-charts] iChart detail failed for #{song_id}: #{e.message}")
      render json: { song_id: song_id, rows: [], error: "unavailable" }
    end

    private

    def ensure_enabled
      raise Discourse::NotFound unless SiteSetting.kpop_charts_enabled
    end
  end
end


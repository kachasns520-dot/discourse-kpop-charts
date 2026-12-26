# frozen_string_literal: true

module DiscourseKpopCharts
  class ChartsController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME
    skip_before_action :check_xhr, only: :show
    before_action :ensure_enabled

    def show
      RateLimiter.new(nil, "kpop-charts-topic-#{request.ip}", 600, 1.minute).performed!
      topic = Topic.find_by(id: params[:topic_id])
      raise Discourse::NotFound if topic.nil? || !Guardian.new(current_user).can_see?(topic)

      render json: PayloadBuilder.new(topic).build
    end

    private

    def ensure_enabled
      raise Discourse::NotFound unless SiteSetting.kpop_charts_enabled
    end
  end
end

